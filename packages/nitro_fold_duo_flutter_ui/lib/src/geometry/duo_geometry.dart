import 'package:flutter/widgets.dart';
import 'package:nitro_fold_duo/nitro_fold_duo.dart';

/// Flutter geometry adapters over the pure-Dart core geometry.

extension DuoInsetsGeometry on DuoInsets {
  EdgeInsets get edgeInsets => EdgeInsets.fromLTRB(left, top, right, bottom);
}

/// Region helpers in Flutter's geometry types. [rect] and [margins] are in
/// logical pixels relative to the Flutter view's origin; [rect] already
/// includes [margins].
extension DuoRegionGeometry on DuoReservedRegion {
  Rect get rect => Rect.fromLTWH(left, top, width, height);

  EdgeInsets get margins =>
      EdgeInsets.fromLTRB(marginLeft, marginTop, marginRight, marginBottom);
}

/// The reserved band that actually separates a box of [size] at [origin] in
/// Flutter view coordinates, or null when no active division crosses it.
({Rect band, bool horizontal})? duoDivisionBand(
  DuoState state,
  Size size, {
  Offset origin = Offset.zero,
}) {
  final band = duoDivisionBandIn(
    state,
    width: size.width,
    height: size.height,
    originX: origin.dx,
    originY: origin.dy,
  );
  if (band == null) return null;
  return (
    band: Rect.fromLTWH(band.left, band.top, band.width, band.height),
    horizontal: band.horizontal,
  );
}

/// Padding that clears active occlusion regions out of a box of [size] at
/// [origin] in Flutter view coordinates, along with any active division that
/// only runs down one of its edges.
EdgeInsets duoOcclusionInsets(
  DuoState state,
  Size size, {
  Offset origin = Offset.zero,
}) {
  final insets = duoOcclusionInsetsIn(
    state,
    width: size.width,
    height: size.height,
    originX: origin.dx,
    originY: origin.dy,
  );
  return EdgeInsets.fromLTRB(
    insets.left,
    insets.top,
    insets.right,
    insets.bottom,
  );
}

/// Padding that clears an active division lying along an edge of a box of
/// [size] at [origin] in Flutter view coordinates.
EdgeInsets duoDivisionEdgeInsets(
  DuoState state,
  Size size, {
  Offset origin = Offset.zero,
}) {
  final insets = duoDivisionEdgeInsetsIn(
    state,
    width: size.width,
    height: size.height,
    originX: origin.dx,
    originY: origin.dy,
  );
  return EdgeInsets.fromLTRB(
    insets.left,
    insets.top,
    insets.right,
    insets.bottom,
  );
}
