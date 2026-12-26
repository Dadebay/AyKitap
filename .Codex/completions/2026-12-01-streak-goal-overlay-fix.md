# Streak goal overlay crash fix

- `StreakGoalCelebration.show` now accepts the Navigator's `OverlayState` and inserts directly into it. Passing the Overlay's own context to `Overlay.of` previously threw `No Overlay widget found`.
- The entry is removed and disposed after its animation finishes.
- The streak widget tests now use the app's normal `MaterialApp`/Navigator structure, without a test-only outer Overlay.
- Verification: `flutter test test/core/services/streak_service_test.dart` passed (5 tests). Targeted analysis reported only the existing `material_ui` transitive dependency info lint.
