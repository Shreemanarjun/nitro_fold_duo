## Unreleased

- Upgraded to Nitro 1.1.0 (`nitro` / `nitro_generator` / `nitro_annotations` 1.1.0) and regenerated all bridges (shared Dart bridge bootstrap, lazy Swift/Kotlin registration, packed-53 instance-id layout).

## 0.0.3

* Removed stale unused `linux/src/HybridNitroFoldDuoImpl.cpp` and `windows/src/HybridNitroFoldDuoImpl.cpp` TODO stubs; the desktop build compiles `src/HybridNitroFoldDuo.cpp` via `NITRO_IMPL_SRC_nitro_fold_duo` (unchanged behaviour: `isSupported == false`).

## 0.0.2

Fixes found by running every pose on an iPhone Duo simulator and an Android
foldable emulator. Android in particular was not usable in 0.0.1.

**Fixed**

* Android reported `isSupported == false` on every device, with no fold and no
  hinge. The plugin never saw the activity when Dart asked for it after the
  activity had attached, which is the order a normal launch runs in.
* `DuoSplit` and `DuoOcclusionSafeArea` kept using the position they had before
  a rotation until something rebuilt them, leaving panes off the crease.
* `DuoDisplayFeatures` no longer publishes a fold the platform already reports,
  which it did on Android and would on iOS once Flutter fills
  `MediaQuery.displayFeatures` there itself.
* Android regions are now in the Flutter view's coordinates rather than the
  window's, so an add-to-app host that places the view away from the window
  origin gets correct regions.
* Android corner insets and view position are re-read on layout; the first
  snapshot was taken before the activity had laid out its views.

**Added**

* `duoDivisionEdgeInsets`, for a fold that only clips an edge of the window, as
  it does in Split View. `DuoBarScaffold` and `duoOcclusionInsets` (and so
  `DuoOcclusionSafeArea`) now keep clear of it.

**Changed**

* Requires `nitro` 0.9.3.
* Android uses `androidx.window` 1.5.1, which fixes two crashes on devices with
  a faulty WindowManager implementation.
* A closed Android foldable reports `hingeStatus == unknown`, never `closed`:
  the platform has no closed state. Branch on `duoActiveDivision`.

**Tests**

* Native contract tests for both platforms, and Patrol wired into the Android
  example. See [doc/fold-platform-guide.md](doc/fold-platform-guide.md) for what
  each platform documents and what was checked.

## 0.0.1

Initial release: iPhone Duo support, over a Nitro FFI bridge with no method
channels.

**Geometry and hinge**

* `duoState` and the derived `duoActiveDivision`, `duoActiveOcclusions`,
  `duoHingeStatus`, `duoVerticalBarEdge` and `duoCornerInsets` signals report
  the fold, the cameras, the hinge and the corner clearance, and rebuild a
  widget when the device folds, rotates or changes display.
* `DuoSplit` places two panes either side of an active fold, `DuoOcclusionSafeArea`
  keeps content clear of a camera, and `DuoLayout` exposes the same decisions as
  pure functions for custom layouts.
* `DuoDisplayFeatures` publishes the fold through `MediaQuery.displayFeatures`,
  which `dart:ui` only fills in on Android — so dialogs, popups and routes that
  already avoid a hinge on a Fold behave the same on iPhone Duo.

**The vertical bar**

* `DuoBarScaffold` keeps the body clear of the strip the system reserves and
  draws the bar in it, falling back to your own horizontal chrome where the
  system keeps bars horizontal.
* `DuoVerticalBar` lays the strip out the way the system does: status
  clearance, back control, toolbar groups and the tab bar, each group one real
  `UIGlassEffect` capsule, with anything that does not fit behind a `UIMenu`.
* `DuoBarStyle` and `DuoBarTheme` carry the measurements and tint;
  `DuoBarStyle.compression` mirrors `UIVerticalBarCompressionBehavior`.
* `DuoGlassSurface` is the same material without the buttons, for chrome that
  content scrolls under.

**Platforms**

* iOS 27.1 for the reserved-region, hinge and vertical-bar APIs; older systems
  report `isSupported == false`.
* Android reports the fold through Jetpack WindowManager and the hinge angle
  through the hinge sensor.
* macOS, Windows and Linux answer the whole API as "no Duo" and ignore the bar
  calls, so an app can call it without a platform check.
