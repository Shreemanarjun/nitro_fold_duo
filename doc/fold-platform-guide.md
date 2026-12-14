# Fold support: what each platform guarantees

What Apple and Google document about foldables, how this plugin maps onto it,
what was checked on devices, and what is still open.

Checked on 14 December 2026 with `nitro` 0.9.3, Flutter 3.47.5, Xcode 27.2
(iOS 27.2 SDK), an iPhone Duo simulator on iOS 27.1 and the generic foldable
Android emulator on API 34 with `androidx.window` 1.5.1. No physical foldable
was available, and every build was a debug build.

## Sources

| Source | Authoritative for |
|---|---|
| UIKit headers in the SDK: `UIViewReservedRegion.h`, `UIHinge.h`, `UIHingeInteraction.h`, `UIVerticalBarEdge.h`, `UIViewController.h`, `UINavigationItem.h`, `UIViewLayoutRegion.h` | Exact iOS signatures, units and availability |
| [Prepare your app for iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111461) | Resizing, orientations, size classes |
| [Raise the bar with iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111462) | The vertical bar |
| [Strike a pose with adaptive layouts on iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111463/) | Reserved regions, poses, split arrangement |
| [Leverage multiple displays and scenes on iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111464) | Hinge, Split View, scene accessories |
| [Make your app fold aware](https://developer.android.com/develop/adaptive-apps/guides/foldables/make-your-app-fold-aware) | Postures, hinge-angle caveat |
| [`FoldingFeature`](https://developer.android.com/reference/kotlin/androidx/window/layout/FoldingFeature), [`State`](https://developer.android.com/reference/kotlin/androidx/window/layout/FoldingFeature.State), [`OcclusionType`](https://developer.android.com/reference/kotlin/androidx/window/layout/FoldingFeature.OcclusionType) | Bounds, state, separation, occlusion |
| [`WindowInfoTracker`](https://developer.android.com/reference/kotlin/androidx/window/layout/WindowInfoTracker) | When layout info is emitted |
| [`SensorEvent.values`](https://developer.android.com/reference/android/hardware/SensorEvent) | Hinge-angle sensor units and range |
| [Android 16 behaviour changes](https://developer.android.com/about/versions/16/behavior-changes-16) | Orientation and resizability on large screens |
| [Large-screen app quality](https://developer.android.com/docs/quality-guidelines/large-screen-app-quality) | What Google Play expects to be tested |
| [WindowManager release notes](https://developer.android.com/jetpack/androidx/releases/window) | Library versions and fixes |
| [`DisplayFeature`](https://api.flutter.dev/flutter/dart-ui/DisplayFeature-class.html), [`DisplayFeatureSubScreen`](https://api.flutter.dev/flutter/widgets/DisplayFeatureSubScreen-class.html) | What Flutter does with a fold |
| [flutter/flutter#192515](https://github.com/flutter/flutter/issues/192515), [#193025](https://github.com/flutter/flutter/pull/193025) | Flutter's own iPhone Duo support, still open |

Apple's reference pages on developer.apple.com could not be read by the fetch
tool (they returned a title and no body), so every iOS signature below comes
from the SDK headers on disk and every iOS behaviour rule from the talk
transcripts. The Android emulator's foldable page returned 404.

## Where the platforms differ

| | iPhone Duo (iOS 27.1+) | Android foldables |
|---|---|---|
| Fold geometry | `UIView.reservedRegions(kind:options:)`, per view | `WindowInfoTracker.windowLayoutInfo`, per window |
| Coordinate space | The view's own, frame includes margins | The window's; no margins |
| Fold thickness | 40pt band on the inner display | Can be zero (it is on the emulator) |
| Flat fold | Region stays, `isActive == false` | Feature stays, `state == FLAT`, `isSeparating == false` |
| Closed | `UIHinge.Status.closed` | No such state; no fold reported at all |
| Posture source | `UIHinge.status`, system determined | `FoldingFeature.state`: `FLAT` or `HALF_OPENED` only |
| Hinge angle | Radians; rate and precision are system policy | Degrees, 0 to 360; range and accuracy vary by device |
| Cameras | Occlusion regions, active or inactive | Not part of the fold API |
| Occluding hinge | Not applicable, one continuous panel | `OcclusionType.FULL` on dual-screen devices |
| Vertical bar | System strip on the cover display and inner landscape | None; bars stay horizontal |
| Orientation | Cover honours `UISupportedInterfaceOrientations`, inner ignores it | Ignored on displays of 600dp and wider when targeting API 36 |
| Change signal | No callback; re-read in a layout pass | A `Flow` that emits |
| Flutter's `displayFeatures` | Empty until #193025 lands | Filled by the engine |

## Rules to hold to

### iOS

- **`FOLD.IOS.FRAME`** A region's frame is "in the view's coordinate space,
  including the margins" (`UIViewReservedRegion.h`). Do not inset by `margins`
  again. The plugin reads regions from a probe pinned to the Flutter view, so
  frames arrive in Flutter logical pixels.
- **`FOLD.IOS.INACTIVE`** The default query returns active regions only. A flat
  fold is inactive. The plugin asks with `.includeInactive` and forwards
  `isActive`; layouts must split only on an active division.
- **`FOLD.IOS.OBSERVE`** There is no regions-did-change callback. The plugin
  re-reads in `layoutSubviews`, `safeAreaInsetsDidChange` and
  `didMoveToWindow`, and registers for
  `systemTraitsAffectingVerticalBarEdge`.
- **`FOLD.IOS.HINGE`** "Prefer `status` over the angle"; the angle's "rate and
  granularity ... are system policy" (`UIHinge.h`). Apple: hinge data "is ideal
  for driving interactions or effects. For layout, use the arrangement and
  region APIs" (talk 111464). Asking the simulator for 135° reads back 132.5°.
- **`FOLD.IOS.HINGE.NIL`** A nil hinge means the interaction left a hierarchy
  that provides updates. The plugin resets to `unknown` and a null angle.
- **`FOLD.IOS.BAREDGE`** `verticalBarEdge` is the system's preferred edge
  "regardless of whether a vertical bar is currently visible"
  (`UIVerticalBarEdge.h`). It is not a visibility flag.
- **`FOLD.IOS.ORIENTATION`** The cover display "respects your supported
  interface orientations"; the inner display "doesn't honor" them (talk
  111461). Lay out from size, not from orientation.
- **`FOLD.IOS.SCREEN`** Do not use the main screen on a two-display device
  (talk 111461). The plugin's Swift sources do not.
- **`FOLD.IOS.SCROLL`** "Continuous scrolling content like articles, feeds,
  documents, and lists don't displace" (talk 111463). Keep those out of
  `DuoSplit`.
- **`FOLD.IOS.SPLITVIEW`** Every app takes part in Split View on the inner
  display (talk 111464). The window is then half width and the fold clips its
  edge.

### Android

- **`FOLD.ANDROID.BOUNDS`** `bounds` is "within the application window in the
  window coordinate space". This equals Flutter-view space only while the
  `FlutterView` sits at the window origin, so the plugin subtracts the view's
  position in the window.
- **`FOLD.ANDROID.STATE`** `FoldingFeature.State` has `FLAT` and `HALF_OPENED`
  and nothing else. There is no documented way to detect a closed device.
- **`FOLD.ANDROID.SEPARATING`** "Display panels connected by a hinge are always
  separated. Folds on flexible screens should be treated as separating when
  they are not `FoldingFeature.State.FLAT`."
  The plugin maps `isSeparating` to `isActive`.
- **`FOLD.ANDROID.OCCLUSION`** For `FULL`: "Fully occluded areas should always
  be avoided when placing interactive UI elements and text." `NONE` covers a
  continuous fold and a zero-width hinge. The plugin adds an occlusion region
  for `FULL`.
- **`FOLD.ANDROID.EMIT`** "The first `WindowLayoutInfo` will not be emitted
  until `Activity.onStart()`", and what arrives when "is device dependent". Do
  not retain the flow across activity recreation.
- **`FOLD.ANDROID.ANGLE`** "`FoldingFeature` does not expose the angle ...
  Different devices have different reporting ranges, and sensor accuracy can
  vary from device to device." The sensor reports degrees from 0 to 360; the
  plugin converts to radians.
- **`FOLD.ANDROID.ORIENTATION`** Targeting API 36, `screenOrientation`,
  `resizeableActivity` and aspect-ratio limits "no longer apply on displays
  with smallest width >= 600dp". The inner display rotates whatever the
  manifest says.
- **`FOLD.ANDROID.CONFIG`** Folding and unfolding is a configuration change.
  Flutter's activity declares the relevant `configChanges`, so it is not
  recreated; state survived every fold and rotation in the device run.
- **`FOLD.ANDROID.LIBRARY`** `androidx.window` 1.5.0 and 1.5.1 fix a
  `NullPointerException` and a `ClassCastException` raised by faulty device
  implementations. The plugin now depends on 1.5.1 (was 1.3.0).

### Flutter

- **`FOLD.FLUTTER.SUBSCREEN`** `DisplayFeatureSubScreen` avoids a feature when
  "the area it occupies is not 0 or the state is
  `DisplayFeatureState.postureHalfOpened`", and only when it spans the screen.
  A zero-width Android fold is avoided when bent.
- **`FOLD.FLUTTER.DUPLICATE`** The Android engine already fills
  `MediaQuery.displayFeatures`, and #193025 would do so on iOS.
  `DuoDisplayFeatures` now leaves out any feature the platform already reports.

## API support

"Device" means driven on the simulator or emulator in the run below.

| API | iOS | Android | Checked by |
|---|---|---|---|
| `currentState()` | Yes | Yes | Device and contract test, both |
| `stateChanges` | Yes | Yes | Device, both: fold, rotate, Split View update live |
| `DuoState.isSupported` | `true` from 27.1 | `true` once an activity is attached | Device, both |
| `hingeStatus.closed` | Yes | Never: reports `unknown` | Device, both |
| `hingeStatus.partiallyOpen` / `fullyOpen` | Yes | Yes | Device and contract test, both |
| `hingeAngle` | Radians | Radians, from degrees | Device, both: 0, 90, 135, 180 |
| Division region | Yes, 40pt | Yes, zero width on the emulator | Device, both, four rotations |
| Occlusion region | Cameras and status cluster | Only an occluding hinge | Device on iOS; contract test on Android with a faked hinge |
| Region margins | Reported | Always zero | Dart tests only |
| `verticalBarEdge` | Leading, trailing, unspecified | Always unspecified | Device, both |
| `cornerInsets` | From iOS 26 | From API 31; 0 on the emulator | Device on iOS; Android value never non-zero |
| `updateGlassCapsule` / `updateGlassSurface` | Yes | Accepted and ignored | Device and contract test, both |
| `setGlassCapsuleMenu` | Yes | Accepted and ignored | Device on iOS: menu entry reached Dart; contract test, both |
| `glassCapsulePresses` | Yes | Never emits | Device on iOS: button, menu, tab, back; contract test, both |
| `DuoSplit` | Yes | Yes | Device, both; Dart tests |
| `DuoOcclusionSafeArea` | Yes | Yes | Dart tests only; the example does not use it |
| `duoDivisionEdgeInsets` | Yes | Yes | Dart tests; device on iOS through `DuoBarScaffold` in Split View |
| `DuoDisplayFeatures` | Yes | Yes, defers to the engine | Device, both: dialog placement |
| `DuoBarScaffold` vertical bar | Yes | Horizontal chrome | Device, both |

## Device run

Each row was driven by hand through Argent, reading the app's status line and
State tab and checking pane, bar and dialog placement.

### iPhone Duo simulator (slimmed with `simslim`, 170 of 170 daemons off)

| Pose | Result |
|---|---|
| Closed, portrait | 466×678, bar trailing in an 84pt strip, two occlusions, panes stacked |
| Closed, landscape left | 678×466, bar moves to leading, capsules compress to three plus overflow |
| Closed, landscape right | Bar trailing, tab capsule sits above the camera |
| Closed, upside down | Not rotated: the cover honours the Info.plist |
| Half open, inner landscape | 951×669, division 456,0 40×669, panes either side, crease empty |
| Half open, inner portrait | 669×951, division 0,456 669×40, horizontal chrome, panes above and below |
| Half open, both flipped rotations | Regions mirrored, layout unchanged |
| 90°, 120°, 135° | `partiallyOpen`; 120° reads back 118.3° and 135° reads back 132.5° |
| Flat, landscape and portrait | Division inactive, panes share the box, no gutter |
| Fold with a dialog open | Dialog moves to one side of the crease as the device bends |
| Closed, open, closed | Cover layout recovered |
| Split View, left | 469×669, division clipped to 456,0 14×669, bar edge leading, horizontal chrome ending at 456 |
| Split View, right | 469×669, division 0,0 14×669, bar trailing with its strip, title and body starting at 14 |
| Split View back to full screen | Full geometry recovered |
| Native capsule button, overflow entry, tab, back | Each reached Dart |

### Android generic foldable emulator (API 34)

| Pose | Result |
|---|---|
| Flat | `fullyOpen`, 180°, division 421,0 0×701 inactive, panes side by side |
| Half open | `partiallyOpen`, 90°, division active, panes either side of x 421 |
| 135° | `partiallyOpen`, 135° |
| Half open, rotated left and right | 701×781, division 0,421 701×0, panes above and below |
| Half open, upside down | Same as upright |
| Closed, portrait and landscape | `unknown`, 0°, no regions, panes share the box |
| Closed, half open | Inner split layout recovered |
| Dialog, half open, both axes | Kept on one side of the fold |
| Pushed page and back, share action | Reached Dart; state survived rotation |

## Defects found and fixed

- **`FOLD.FIX.ANDROID.ATTACH`** Android reported `isSupported == false` on
  every device. The bridge creates an instance when Dart first asks, after the
  activity attached, and forwards an attach only to instances that already
  exist. `NitroFoldDuoImpl.onAttached` now picks up the current activity. This
  predates the `nitro` upgrade.
- **`FOLD.FIX.ORIGIN`** After a rotation `DuoSplit` kept its panes where the
  fold used to be, 82pt off on the Duo's inner portrait, until something
  rebuilt it. The origin was only re-read on build, and an ancestor moving the
  widget does not rebuild it. `DuoLocalOrigin` now re-reads after every frame.
  `DuoOcclusionSafeArea` shares the fix. Covered by a test that fails on the
  old code.
- **`FOLD.FIX.DUPLICATE`** `DuoDisplayFeatures` added the plugin's fold to a
  list in which the Android engine already reports one. This follows from the
  code and Flutter's documentation; the doubled list was not read off a
  device. See `FOLD.FLUTTER.DUPLICATE`.
- **`FOLD.FIX.EDGE.DIVISION`** In Split View an active division clips 14pt of
  the window edge and nothing inset it; in the right-hand window the example's
  text started 2pt inside it. `duoDivisionEdgeInsets` clears it, and
  `DuoBarScaffold` and `duoOcclusionInsets` apply it. Checked on the simulator
  in both halves.
- **`FOLD.FIX.ANDROID.ORIGIN`** Android regions were in window coordinates. The
  plugin now subtracts the `FlutterView`'s position in the window and
  republishes on layout, which also picks up corner insets that were not known
  when the activity attached. See `FOLD.ANDROID.BOUNDS`.
- **`FOLD.FIX.EXAMPLE.PADDING`** The example's horizontal chrome offered the
  status-bar inset to the body a second time, leaving a blank band above the
  list.
- **`FOLD.FIX.EXAMPLE.DETAIL`** The example's pushed page centred its text
  across the crease.

## Open

Ordered by how much each can hurt an app.

- **`FOLD.GAP.ANDROID.CLOSED`** `hingeStatus` is `unknown` on a closed Android
  device, never `closed`. The platform has no such state. Branch on "no active
  division", which is correct on both platforms.
- **`FOLD.GAP.IOS.SPLITVIEW.BAR`** In the left Split View window the system
  reports a leading bar edge but reserves no strip, so the plugin draws
  horizontal chrome where a UIKit app would get a vertical bar.
- **`FOLD.GAP.IOS.INSTANCES`** Each `NitroFoldDuoImpl` creates its own watcher
  and replaces the shared one, so a second instance would leave the first with
  a state that no longer updates. One instance is all the Dart API creates.
- **`FOLD.GAP.IOS.STALE`** The hinge handler re-reads regions outside a layout
  pass. Reviewers of #193025 report `isActive` can lag the hinge there. No
  inconsistent state was seen in the run; the layout-pass read corrects it.
- **`FOLD.GAP.IOS.SCENES`** Only the key window's first Flutter view is
  observed. A second scene or engine gets no regions.
- **`FOLD.GAP.ANDROID.SENSOR`** The hinge sensor is a wake-up sensor and stays
  registered while the app is in the background.
- **`FOLD.GAP.ANDROID.HEIGHT`** The fold is reported at the window's full
  height (701) against a 641-high view. `DuoSplit` tolerates it.
- **`FOLD.GAP.CONTRACT.IOS`** The iOS contract test cannot rotate the inner
  display or enter Split View, so the inner display in portrait and both Split
  View halves are covered by the hand-driven run only.
- **`FOLD.GAP.UNTESTED`** Not run: a physical foldable, a Pixel Fold emulator,
  Android multi-window, right-to-left layout on a device, an active inner
  camera, and any release build.

## Coverage

Hand-written Dart is at 539 of 539 lines (`flutter test --coverage`, 124
tests). The generated Dart bridge is only exercised on a device.

- **Android native.** `NitroFoldDuoContractTest` runs on an emulator and fakes
  the fold through `WindowLayoutInfoPublisherRule`: flat and half-opened folds
  on both axes, an occluding hinge, the fold going away, the hinge angle, an
  instance created after the activity attached, a `FlutterView` away from the
  window origin, and the bar calls. Five tests, and it fails on each of three
  deliberate breakages of the implementation.

  ```sh
  cd example/android && ./gradlew :nitro_fold_duo:connectedDebugAndroidTest
  ```

- **iOS native.** `DuoContractTests` in `example/ios/RunnerTests` runs inside
  the app and compares what the plugin published with what UIKit reports for
  the Flutter view, in every rotation the display allows, plus the capsule and
  surface views. `tool/ios_contract.sh` walks the simulator through 0°, 90°,
  135°, 180° and back to 0° and runs it at each. It fails when the plugin stops
  asking for inactive regions.

  ```sh
  cd example && tool/ios_contract.sh <duo-udid>
  ```

- **Patrol.** Two tests run on each platform through the real bridge; the four
  that press native capsules stay skipped on iOS for the XCUITest reason the
  README gives. `tool/patrol_test.sh` fails a run in which no test ran.

Still to do: run the three commands above in CI on cached builds, and script
the hand-driven rows (`example/tool/fold_check.dart` walks the iOS poses but
needs the `marionette` CLI, which was not installed here).
