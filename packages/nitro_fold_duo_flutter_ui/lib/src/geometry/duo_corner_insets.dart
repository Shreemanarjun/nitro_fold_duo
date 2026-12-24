import 'package:flutter/widgets.dart';
import 'package:nitro_fold_duo/nitro_fold_duo.dart' as core;
import 'package:signals_flutter/signals_flutter.dart';

import 'duo_geometry.dart';

/// What the display's rounded corners eat into each edge.
///
/// Flutter's own padding describes bars and cutouts but says nothing about
/// corner radius, so content at a corner can be clipped by it.
final ReadonlySignal<EdgeInsets> duoCornerInsets = computed(
  () => core.duoState.value.cornerInsets.edgeInsets,
  options: ComputedOptions(name: 'duoCornerInsets'),
);
