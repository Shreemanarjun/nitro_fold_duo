import 'package:flutter/widgets.dart';

/// Tracks a widget's origin in Flutter view coordinates so reserved regions,
/// which arrive in that space, can be resolved against its own box.
///
/// The origin is read after layout, so a widget that moves settles one frame
/// later. Fold changes are user-paced, so that is not observable in practice.
mixin DuoLocalOrigin<T extends StatefulWidget> on State<T> {
  Offset localOrigin = Offset.zero;

  @override
  void initState() {
    super.initState();
    _syncAfterFrame();
  }

  /// Re-armed after every frame rather than from `build`: an ancestor can move
  /// this widget without rebuilding it — a rotation delivers the new size one
  /// frame and the safe-area inset the next — and an origin read only on build
  /// would stay where the widget used to be.
  void _syncAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncAfterFrame();
      final box = context.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final origin = box.localToGlobal(Offset.zero);
      if (origin != localOrigin) setState(() => localOrigin = origin);
    });
  }
}
