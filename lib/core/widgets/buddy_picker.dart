import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/strings/buddy_strings.dart';
import '../services/app_prefs.dart';
import '../services/buddy_care.dart';
import '../services/device_tier.dart';
import '../theme/app_colors.dart';
import 'app_buddy.dart';
import 'buddy_brain.dart';
import 'buddy_painter.dart';
import 'primary_button.dart';

/// Every [BuddyKind] as a card; tapping one makes it the reader's buddy.
class BuddyPicker extends StatefulWidget {
  const BuddyPicker({super.key, required this.columns});

  /// 2 or 3, so that the six cards fill every row.
  final int columns;

  @override
  State<BuddyPicker> createState() => _BuddyPickerState();
}

class _BuddyPickerState extends State<BuddyPicker>
    with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker =
      createTicker((elapsed) => _time.value = elapsed.inMicroseconds / 1e6);

  // The chosen one walks on the spot, the others just stand there breathing.
  final _walking = BuddyBrain()..mood = BuddyMood.walk;
  final _idle = BuddyBrain();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  void _choose(BuddyKind kind) {
    HapticFeedback.selectionClick();
    setBuddyKind(kind);
    // Picking one is asking to see it.
    if (!buddyEnabled.value) setBuddyEnabled(true);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable:
            Listenable.merge([buddyEnabled, buddyKind, BuddyCare.instance]),
        builder: (context, _) {
          _walking
            ..neglect = BuddyCare.instance.neglect
            ..outfits = BuddyCare.instance.outfits;
          return Column(children: [
            // Plain rows: a dialog measures its content, which a GridView
            // cannot answer.
            for (var i = 0; i < BuddyKind.values.length; i += widget.columns)
              Row(children: [
                for (final kind
                    in BuddyKind.values.skip(i).take(widget.columns))
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 0.9,
                      child: Padding(
                          padding: const EdgeInsets.all(5), child: _card(kind)),
                    ),
                  ),
              ]),
          ]);
        },
      );

  Widget _card(BuddyKind kind) {
    final selected = buddyEnabled.value && buddyKind.value == kind;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _choose(kind),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
                color: selected ? AppColors.primary : Colors.transparent,
                width: 2),
          ),
          child: Column(children: [
            Expanded(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter:
                        BuddyPainter(kind, selected ? _walking : _idle, _time),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(BuddyStrings.name(kind),
                  style: TextStyle(
                      color: selected ? AppColors.primary : AppColors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Offers the choice once, on the first launch that has the buddy.
Future<void> maybeShowBuddyPicker(BuildContext context) async {
  if (!DeviceTier.canShowBuddy || MediaQuery.disableAnimationsOf(context)) {
    return;
  }
  if (await AppPrefs.isBuddyPromptSeen()) return;
  // Over the main tabs only: someone already reading is asked next launch.
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
  await AppPrefs.setBuddyPromptSeen();
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: AlertDialog(
          scrollable: true,
          backgroundColor: AppColors.surface,
          insetPadding: const EdgeInsets.all(20),
          contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(BuddyStrings.choose,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppColors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800)),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(children: [
              Text(BuddyStrings.promptBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.grey2, fontSize: 13.5, height: 1.5)),
              const SizedBox(height: 16),
              const BuddyPicker(columns: 3),
            ]),
          ),
          actions: [
            PrimaryButton(
              label: BuddyStrings.promptDone,
              height: 50,
              onPressed: () => Navigator.pop(dialogContext),
            ),
            Center(
              child: TextButton(
                onPressed: () {
                  setBuddyEnabled(false);
                  Navigator.pop(dialogContext);
                },
                child: Text(BuddyStrings.promptNoThanks,
                    style: TextStyle(color: AppColors.grey2, fontSize: 14)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
