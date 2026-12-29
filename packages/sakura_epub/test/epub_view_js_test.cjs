const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const source = fs.readFileSync(
  path.join(__dirname, '../lib/assets/webpage/html/epubView.js'), 'utf8');

// Run the actual reader functions with a minimal WebView environment.
const selectionCode = source.slice(
  source.indexOf('  var pollIntervals = [];'),
  source.indexOf('  // Handle selection clearing and changes'));
let nextTimer = 0;
const activeIntervals = new Set();
const selectionContext = {
  Map,
  window: {},
  setInterval() {
    const id = ++nextTimer;
    activeIntervals.add(id);
    return id;
  },
  clearInterval(id) { activeIntervals.delete(id); },
};
vm.createContext(selectionContext);
vm.runInContext(selectionCode, selectionContext);
const firstDocument = { URL: 'chapter.xhtml' };
const secondDocument = { URL: 'chapter.xhtml' };
selectionContext.startPolling({ document: firstDocument });
selectionContext.startPolling({ document: firstDocument });
assert.equal(activeIntervals.size, 1, 'same frame must have one poller');
selectionContext.startPolling({ document: secondDocument });
assert.equal(activeIntervals.size, 2, 'new frame with same URL needs its own poller');
selectionContext.stopPolling();
assert.equal(activeIntervals.size, 0, 'closing a book clears all pollers');

const turnCode = source.slice(
  source.indexOf('function _animatedTurn('),
  source.indexOf('// Wrapping rendition.next/prev'));
let scheduled = [];
let commits = 0;
const viewer = { style: {} };
const turnContext = {
  Promise,
  console,
  document: { getElementById: () => viewer },
  _pageTransition: 'slide',
  _turnAnimating: false,
  _queuedTurn: null,
  _lastNavDirection: 0,
  _transitionSpec: () => ({
    outMs: 200, inMs: 230, out: 'translateX(-100%)',
    inFrom: 'translateX(100%)', outOpacity: 1, inOpacity: 1, ease: 'ease',
  }),
  setTimeout(callback) { scheduled.push(callback); return scheduled.length; },
  clearTimeout() {},
  requestAnimationFrame(callback) { callback(); },
};
vm.createContext(turnContext);
vm.runInContext(turnCode, turnContext);
turnContext._animatedTurn(1, () => { commits++; return Promise.resolve(); });
const timerCount = scheduled.length;
turnContext._animatedTurn(1, () => { commits++; return Promise.resolve(); });
assert.equal(commits, 0, 'a second turn must not commit during animation');
assert.equal(scheduled.length, timerCount, 'a second turn must not add animations');
assert.equal(turnContext._lastNavDirection, 1);
assert.ok(turnContext._queuedTurn, 'the second turn waits instead of being lost');

// A selection whose chapter was unloaded must not keep blocking page turns.
const staleContext = {
  isSelecting: false, lastCfiRange: 'epubcfi(/6/2!/4/2)', hasSentSelection: true,
  rendition: { getContents: () => [] },
  cleared: 0,
  window: { flutter_inappwebview: { callHandler() { staleContext.cleared++; } } },
};
vm.createContext(staleContext);
vm.runInContext(source.slice(
  source.indexOf('function hasActiveSelection()'),
  source.indexOf('// Store original rendition methods')), staleContext);
assert.equal(staleContext.hasActiveSelection(), true);
staleContext.dropStaleSelection();
assert.equal(staleContext.hasActiveSelection(), false);
assert.equal(staleContext.cleared, 1, 'Flutter hears that the selection is gone');

// Some WebViews have already dispatched platform-ready before this script
// runs. Exercise both orders using the production bootstrap, not a copy.
const readyCode = source.slice(
  source.includes('// Reader bootstrap')
    ? source.indexOf('// Reader bootstrap')
    : source.indexOf('window.addEventListener("flutterInAppWebViewPlatformReady"'),
  source.indexOf('// Global touch event handlers'));
assert.ok(readyCode.length > 0, 'reader bootstrap must be present');
function readyContext(alreadyReady) {
  const listeners = new Map();
  let calls = 0;
  const context = {
    console,
    window: {
      flutter_inappwebview: {
        _platformReady: alreadyReady,
        callHandler(name) {
          assert.equal(name, 'readyToLoad');
          calls++;
          return Promise.resolve();
        },
      },
      addEventListener(name, callback) { listeners.set(name, callback); },
    },
  };
  vm.createContext(context);
  vm.runInContext(readyCode, context);
  return { context, listeners, calls: () => calls };
}
const earlyReady = readyContext(true);
assert.equal(earlyReady.calls(), 1, 'already-ready bridge must start the reader');
earlyReady.listeners.get('flutterInAppWebViewPlatformReady')();
assert.equal(earlyReady.calls(), 1, 'late duplicate event must not reload the book');
const lateReady = readyContext(false);
assert.equal(lateReady.calls(), 0, 'wait for the bridge when it is not ready');
lateReady.listeners.get('flutterInAppWebViewPlatformReady')();
assert.equal(lateReady.calls(), 1);
lateReady.listeners.get('flutterInAppWebViewPlatformReady')();
assert.equal(lateReady.calls(), 1);

console.log('EPUB selection, navigation and bootstrap checks passed');

// Book bytes arrive in chunks, and a lost chunk must not open a broken book.
const dataCode = source.slice(
  source.indexOf('var _incomingBook'), source.indexOf('function loadBook('));
let displayErrors = 0;
let unreadable = new Set();
const shown = [];
const dataContext = {
  Uint8Array, Error, Promise,
  console: { error() {} },
  atob: (text) => Buffer.from(text, 'base64').toString('latin1'),
  window: { flutter_inappwebview: { callHandler() { displayErrors++; } } },
  book: { spine: { get: (i) => (i < 3 ? { href: `s${i}` } : undefined) } },
  rendition: {
    display(target) {
      if (unreadable.has(target)) return Promise.reject(new Error('bad'));
      shown.push(target);
      return Promise.resolve();
    },
  },
};
vm.createContext(dataContext);
vm.runInContext(dataCode, dataContext);
const bytes = Buffer.from([0, 255, 7, 128, 9]);
dataContext.beginBookData(5);
dataContext.appendBookData(bytes.subarray(0, 3).toString('base64'));
assert.throws(() => dataContext.takeBookData(), /Incomplete/);
dataContext.beginBookData(5);
dataContext.appendBookData(bytes.subarray(0, 3).toString('base64'));
dataContext.appendBookData(bytes.subarray(3).toString('base64'));
assert.deepEqual(Buffer.from(dataContext.takeBookData()), bytes);

(async () => {
  unreadable = new Set(['stale-cfi', 's0']);
  await dataContext.displayWithFallback('stale-cfi');
  assert.deepEqual(shown, ['s1'], 'opens the first readable section');
  assert.equal(displayErrors, 0);
  unreadable = new Set(['stale-cfi', 's0', 's1', 's2']);
  await dataContext.displayWithFallback('stale-cfi');
  assert.equal(displayErrors, 1, 'an unreadable book reports the error');
})().catch((error) => { console.error(error); process.exit(1); });
