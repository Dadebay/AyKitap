import 'dart:math' as math;
import 'dart:ui';

enum BuddyMood {
  idle,
  walk,
  hop,
  pick,
  read,
  show,
  sleep,
  cheer,

  /// In the reader's fingers.
  held,

  /// Thrown: falling and bouncing off the edges.
  fly,
  dizzy,

  /// Offended by being knocked about; petting it helps.
  sulk,
}

/// What happened to the buddy, for the words and the buzz that go with it.
enum BuddyEvent { hit, dizzy, sulk, petted, forgiven }

/// Decides where the buddy goes and what it does. No Flutter widgets in here,
/// so its rules can be tested without a clock.
///
/// While the screen is being touched it mostly strolls. Left alone, it fetches
/// a book from its shelf in the top left corner, reads, and goes to its bed in
/// the bottom left corner more and more often.
class BuddyBrain {
  BuddyBrain([math.Random? random]) : _random = random ?? math.Random();

  void Function(BuddyEvent event)? onEvent;

  /// Seconds without a touch before it settles down.
  static const settleAfter = 7.0;
  static const _margin = 40.0;

  /// Where its feet are in bed.
  static const bedX = 60.0;

  final math.Random _random;
  Size _area = Size.zero;
  Offset _shelfSpot = Offset.zero;

  /// Where the feet stand.
  Offset feet = Offset.zero;
  BuddyMood mood = BuddyMood.idle;
  bool facingRight = true;

  /// 0..1 through the current hop.
  double hop = 0;

  /// 0..1, how far the shelf has slid in from the screen edge.
  double shelf = 0;

  /// 0..1, how far the bed has slid in.
  double bed = 0;

  /// Has a closed book under its arm.
  bool carrying = false;

  /// From `BuddyCare`: 0 fine, 1 hungry, 2 sad, 3 dirty.
  int neglect = 0;

  /// How many of the [BuddyOutfit]s it wears.
  int outfits = 0;

  /// Seconds since the screen was last touched.
  double untouched = 0;

  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  BuddyMood _landing = BuddyMood.idle;
  double _hopSeconds = 0.75;
  double _speed = 42; // px per second
  double _left = 1.5; // seconds left in a mood that just waits
  double _sinceFetch = double.infinity;
  bool _fetching = false;
  bool _bedtime = false;

  /// Radians, while held or thrown.
  double tilt = 0;
  Offset _velocity = Offset.zero;
  Offset _finger = Offset.zero;
  bool _atWall = false;
  int _hits = 0;
  int _shakes = 0;
  int _pets = 0;
  double _swing = 0; // travel since the last change of direction

  static const _shakesToDizzy = 6;
  static const _headroom = 96.0;
  bool get isDizzy => mood == BuddyMood.dizzy || _shakes >= _shakesToDizzy;
  bool _forReader = false;

  double get _maxX => math.max(_margin, _area.width - _margin);
  bool get _onGround => (feet.dy - _area.height).abs() < 1;
  bool get _settled => untouched >= settleAfter;
  double _between(double a, double b) => a + (b - a) * _random.nextDouble();

  /// Free to be sent for a book.
  bool get canFetch =>
      _area != Size.zero &&
      _onGround &&
      !_fetching &&
      const {
        BuddyMood.idle,
        BuddyMood.walk,
        BuddyMood.read,
      }.contains(mood);

  /// [area] is the free space above the nav bar; its bottom is the ground.
  /// [shelfY] is the height of the shelf's board.
  void resize(Size area, {double shelfY = 150}) {
    if (area == _area) return;
    final first = _area == Size.zero;
    _area = area;
    _shelfSpot = Offset(math.min(118, _maxX), shelfY);
    feet = first
        ? Offset(_margin, area.height)
        : Offset(feet.dx.clamp(_margin, _maxX), area.height);
    _putAway();
    mood = BuddyMood.idle;
    _left = 1.5;
  }

  /// The screen was touched somewhere: stop reading or wake up shortly.
  void stir() {
    untouched = 0;
    if (mood == BuddyMood.read || mood == BuddyMood.sleep) {
      _left = math.min(_left, 1.2);
    }
  }

  void poke() {
    _putAway();
    _wait(BuddyMood.cheer, 1.2);
  }

  // ── In the reader's hands ────────────────────────────────────────────────

  void grab() {
    if (mood == BuddyMood.hop) feet = _to;
    _putAway();
    mood = BuddyMood.held;
    _finger = feet;
    _atWall = false;
    _hits = _shakes = 0;
    _swing = tilt = 0;
  }

  void drag(Offset delta) {
    if (mood != BuddyMood.held) return;
    _finger += delta;
    final wall = _finger.dx < _margin || _finger.dx > _maxX;
    if (wall && !_atWall && delta.dx.abs() > 4) _hit();
    _atWall = wall;
    feet = Offset(_finger.dx.clamp(_margin, _maxX),
        _finger.dy.clamp(_headroom, _area.height));
    tilt = (tilt * 0.8 + delta.dx * 0.02).clamp(-0.6, 0.6);

    final along = delta.dx.abs() > delta.dy.abs() ? delta.dx : delta.dy;
    if (along * _swing < 0) {
      if (_swing.abs() > 22 && ++_shakes == _shakesToDizzy) {
        onEvent?.call(BuddyEvent.dizzy);
      }
      _swing = 0;
    }
    _swing += along;
  }

  /// Let go, with the finger's speed in px per second.
  void release(Offset velocity) {
    if (mood != BuddyMood.held) return;
    final speed = velocity.distance;
    _velocity = speed > 2600 ? velocity * (2600 / speed) : velocity;
    mood = BuddyMood.fly;
  }

  void _hit() {
    _hits++;
    onEvent?.call(BuddyEvent.hit);
  }

  void _fly(double dt) {
    _velocity += Offset(0, 2600 * dt);
    var next = feet + _velocity * dt;
    if (next.dx < _margin || next.dx > _maxX) {
      if (_velocity.dx.abs() > 500) _hit();
      _velocity = Offset(-_velocity.dx * 0.6, _velocity.dy);
      next = Offset(next.dx.clamp(_margin, _maxX), next.dy);
    }
    if (next.dy < _headroom) {
      _velocity = Offset(_velocity.dx, _velocity.dy.abs() * 0.4);
      next = Offset(next.dx, _headroom);
    }
    tilt += _velocity.dx * dt * 0.006;
    if (next.dy >= _area.height) {
      next = Offset(next.dx, _area.height);
      tilt = 0;
      if (_velocity.dy < 420) {
        feet = next;
        return _afterToss();
      }
      _velocity = Offset(_velocity.dx * 0.6, -_velocity.dy * 0.4);
    }
    feet = next;
  }

  void _afterToss() {
    final upset = _hits > 0 || _shakes >= _shakesToDizzy;
    _shakes = _hits = 0;
    _wait(upset ? BuddyMood.dizzy : BuddyMood.idle, 1.8);
  }

  /// A tap while it is upset: the third one makes up.
  void pet() {
    if (mood != BuddyMood.sulk) return;
    if (++_pets < 3) {
      _left = math.max(_left, 6);
      return onEvent?.call(BuddyEvent.petted);
    }
    _wait(BuddyMood.cheer, 1.8);
    onEvent?.call(BuddyEvent.forgiven);
  }

  /// Holds out the book it recommends.
  void present() {
    _putAway();
    carrying = true;
    _wait(BuddyMood.show, showSeconds);
  }

  static const showSeconds = 14.0;

  /// Up to the shelf for a book, then back down to read it — or, with
  /// [forReader], to recommend it.
  void fetchBook({bool forReader = false}) {
    _fetching = true;
    _forReader = forReader;
    _sinceFetch = 0;
    _hopTo(_shelfSpot, BuddyMood.pick);
  }

  /// Done with the shelf and the bed.
  void _putAway() {
    _bedtime = false;
    _fetching = false;
    _forReader = false;
    carrying = false;
  }

  void tick(double dt) {
    if (_area == Size.zero) return;
    untouched += dt;
    _sinceFetch += dt;
    // Stays out until the buddy has left it with a book.
    final shelfOut = _fetching && !carrying ||
        carrying && mood == BuddyMood.hop && hop < 0.4;
    shelf = (shelf + (shelfOut ? dt : -dt) * 2.5).clamp(0.0, 1.0);
    bed = (bed + (_bedtime ? dt : -dt) * 2.5).clamp(0.0, 1.0);

    switch (mood) {
      case BuddyMood.walk:
        final step = _speed * dt;
        final dx = _to.dx - feet.dx;
        if (dx.abs() <= step) {
          feet = _to;
          _wait(BuddyMood.idle, _between(0.6, 3));
        } else {
          feet += Offset(dx.sign * step, 0);
        }
      case BuddyMood.hop:
        hop = math.min(1, hop + dt / _hopSeconds);
        final arc = math.sin(hop * math.pi) * 46;
        feet = Offset.lerp(_from, _to, hop)! - Offset(0, arc);
        if (hop >= 1) _land();
      case BuddyMood.pick:
        _left -= dt;
        if (_left <= 0) {
          carrying = true;
          _hopTo(_groundSpot(), _forReader ? BuddyMood.show : BuddyMood.read);
        }
      case BuddyMood.held:
        tilt *= math.max(0, 1 - 3 * dt); // hangs straight again
      case BuddyMood.fly:
        _fly(dt);
      case BuddyMood.dizzy:
        _left -= dt;
        if (_left <= 0) {
          _pets = 0;
          facingRight = feet.dx > _area.width / 2; // turns to the wall
          _wait(BuddyMood.sulk, 14);
          onEvent?.call(BuddyEvent.sulk);
        }
      case BuddyMood.idle ||
            BuddyMood.sulk ||
            BuddyMood.read ||
            BuddyMood.show ||
            BuddyMood.sleep ||
            BuddyMood.cheer:
        _left -= dt;
        if (_left <= 0) _next();
    }
  }

  void _land() {
    feet = _to;
    switch (_landing) {
      case BuddyMood.pick:
        facingRight = false; // the books are on its left
        _wait(BuddyMood.pick, 2.4);
      case BuddyMood.show:
        _wait(BuddyMood.show, showSeconds);
      case BuddyMood.sleep:
        facingRight = true;
        _wait(BuddyMood.sleep, _settled ? _between(10, 22) : _between(5, 9));
      case BuddyMood.read:
        _wait(BuddyMood.read, _between(8, 18));
      default:
        _wait(BuddyMood.idle, _between(0.8, 2.5));
    }
  }

  void _wait(BuddyMood next, double seconds) {
    // Poked in mid-air: come down where the hop was heading.
    if (mood == BuddyMood.hop) feet = _to;
    mood = next;
    _left = seconds;
  }

  Offset _groundSpot() => Offset(_between(_margin, _maxX), _area.height);

  void _next() {
    final wasAsleep = mood == BuddyMood.sleep;
    _putAway();
    if (!_onGround) return _hopTo(_groundSpot(), BuddyMood.idle);

    var roll = _random.nextDouble();
    if (_settled) {
      // The longer nothing happens, the sleepier it gets.
      final sleepy = ((untouched - 20) / 90).clamp(0.12, 0.5);
      if (roll < sleepy && !wasAsleep) {
        return _goToBed();
      }
      roll = _random.nextDouble();
      if (roll < 0.35 && _sinceFetch > 75) return fetchBook();
      if (roll < 0.75) return _wait(BuddyMood.read, _between(7, 18));
      return _walk();
    }
    if (roll < 0.50) return _walk();
    if (roll < 0.64) {
      final up = _between(0.55, 0.85) * _area.height;
      return _hopTo(Offset(_between(_margin, _maxX), up), BuddyMood.idle);
    }
    if (roll < 0.74) return _hopTo(feet, BuddyMood.idle); // on the spot
    if (roll < 0.90) {
      facingRight = !facingRight; // looks the other way
      return _wait(BuddyMood.idle, _between(0.8, 2.5));
    }
    if (roll < 0.95) return _wait(BuddyMood.read, _between(3, 6));
    _goToBed();
  }

  void _goToBed() {
    _bedtime = true;
    _hopTo(Offset(bedX, _area.height - 14), BuddyMood.sleep);
  }

  void _walk() {
    _to = _groundSpot();
    _speed = _between(28, 70) / (1 + neglect * 0.3); // drags its feet
    facingRight = _to.dx >= feet.dx;
    mood = BuddyMood.walk;
  }

  void _hopTo(Offset target, BuddyMood landing) {
    if (mood == BuddyMood.hop) feet = _to;
    _from = feet;
    _to = target;
    _landing = landing;
    _hopSeconds = 0.6 + (target - feet).distance / 900;
    if (target.dx != feet.dx) facingRight = target.dx > feet.dx;
    hop = 0;
    mood = BuddyMood.hop;
  }
}
