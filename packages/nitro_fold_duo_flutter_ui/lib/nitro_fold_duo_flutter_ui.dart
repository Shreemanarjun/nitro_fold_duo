/// Flutter widgets for nitro_fold_duo: fold-aware layout, reserved-region
/// geometry and Liquid Glass chrome, on top of the pure-Dart core.
library;

export 'package:nitro_fold_duo/nitro_fold_duo.dart'
    hide signal, lazySignal, readonly, computed;
export 'package:signals_flutter/signals_flutter.dart';

export 'src/bar/duo_bar_item.dart';
export 'src/bar/duo_bar_metrics.dart';
export 'src/bar/duo_bar_scaffold.dart';
export 'src/bar/duo_bar_style.dart';
export 'src/bar/duo_glass_capsule.dart';
export 'src/bar/duo_glass_surface.dart';
export 'src/bar/duo_vertical_bar.dart';
export 'src/geometry/duo_corner_insets.dart';
export 'src/geometry/duo_geometry.dart';
export 'src/geometry/duo_local_origin.dart';
export 'src/widgets/duo_builder.dart';
export 'src/widgets/duo_display_features.dart';
export 'src/widgets/duo_occlusion_safe_area.dart';
export 'src/widgets/duo_split.dart';
