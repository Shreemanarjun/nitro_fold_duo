import 'dart:math' as math;

import '../nitro_fold_duo.native.dart';

/// What a platform without the Duo bridge reports: no fold, no hinge, no bar.
const DuoState duoStateUnavailable = DuoState(
  isSupported: false,
  hingeStatus: DuoHingeStatus.unknown,
  verticalBarEdge: DuoVerticalBarEdge.unspecified,
  hingeAngle: null,
  regions: <DuoReservedRegion>[],
  cornerInsets: DuoInsets(left: 0, top: 0, right: 0, bottom: 0),
);

/// Four edge distances in logical pixels.
typedef DuoBorderInsets =
    ({double left, double top, double right, double bottom});

/// A division band resolved against a box, in that box's coordinates.
typedef DuoDivisionBand =
    ({double left, double top, double width, double height, bool horizontal});

/// Region helpers shared by every host.
extension DuoReservedRegionGeometry on DuoReservedRegion {
  /// True when the region is a horizontal band, i.e. a division here separates
  /// content into a top and a bottom area.
  bool get isHorizontalBand => width >= height;

  double get right => left + width;

  double get bottom => top + height;
}

extension DuoStateRegions on DuoState {
  Iterable<DuoReservedRegion> _active(DuoRegionKind kind) =>
      regions.where((r) => r.isActive && r.kind == kind);

  /// Regions that currently separate content, i.e. a partially open fold.
  Iterable<DuoReservedRegion> get activeDivisions =>
      _active(DuoRegionKind.division);

  /// Regions that can currently obscure content, e.g. a camera.
  Iterable<DuoReservedRegion> get activeOcclusions =>
      _active(DuoRegionKind.occlusion);

  DuoReservedRegion? get activeDivision =>
      activeDivisions.isEmpty ? null : activeDivisions.first;
}

/// The reserved band that actually separates a box of [width] by [height]
/// whose origin sits at ([originX], [originY]) in view coordinates, or null
/// when no active division crosses it.
///
/// A division that misses the box, or only clips one of its edges, leaves
/// nothing on one side and so does not separate anything.
DuoDivisionBand? duoDivisionBandIn(
  DuoState state, {
  required double width,
  required double height,
  double originX = 0,
  double originY = 0,
}) {
  for (final division in state.activeDivisions) {
    final left = division.left - originX;
    final top = division.top - originY;
    final right = left + division.width;
    final bottom = top + division.height;
    if (division.isHorizontalBand) {
      if (top > 0 && bottom < height) {
        return (
          left: left,
          top: top,
          width: division.width,
          height: division.height,
          horizontal: true,
        );
      }
    } else if (left > 0 && right < width) {
      return (
        left: left,
        top: top,
        width: division.width,
        height: division.height,
        horizontal: false,
      );
    }
  }
  return null;
}

/// Padding that clears active occlusion regions out of a box of [width] by
/// [height] at ([originX], [originY]) in view coordinates, along with any
/// active division that only runs down one of its edges.
///
/// Each region is cleared from the single cheapest edge it touches: a corner
/// camera only needs clearing from one side, and insetting from both would
/// throw away a whole band of the layout for nothing. A region that floats
/// inside the box touches no edge and is left to the layout, since padding
/// cannot clear it, which is also why a division that crosses the box is left
/// to [duoDivisionBandIn].
DuoBorderInsets duoOcclusionInsetsIn(
  DuoState state, {
  required double width,
  required double height,
  double originX = 0,
  double originY = 0,
}) => _edgeClearance(
  [...state.activeOcclusions, ...state.activeDivisions],
  width,
  height,
  originX,
  originY,
);

/// Padding that clears an active division lying along an edge of a box of
/// [width] by [height] at ([originX], [originY]) in view coordinates.
///
/// This is the fold an app meets in Split View: the window stops at the
/// crease, so the reserved band only clips its edge. It separates nothing,
/// and [duoDivisionBandIn] returns null for it, but the system still reserves
/// it.
DuoBorderInsets duoDivisionEdgeInsetsIn(
  DuoState state, {
  required double width,
  required double height,
  double originX = 0,
  double originY = 0,
}) => _edgeClearance(state.activeDivisions, width, height, originX, originY);

DuoBorderInsets _edgeClearance(
  Iterable<DuoReservedRegion> regions,
  double width,
  double height,
  double originX,
  double originY,
) {
  var insets = (left: 0.0, top: 0.0, right: 0.0, bottom: 0.0);

  for (final region in regions) {
    final left = region.left - originX;
    final top = region.top - originY;
    final right = left + region.width;
    final bottom = top + region.height;
    // Same as rect.overlaps(box) for the box 0..width, 0..height.
    if (right <= 0 || left >= width || bottom <= 0 || top >= height) {
      continue;
    }

    // A division runs the whole length of the box, so its two ends always
    // touch an edge. Only the edge it lies along can clear it.
    final division = region.kind == DuoRegionKind.division;
    final fromSides = !division || !region.isHorizontalBand;
    final fromEnds = !division || region.isHorizontalBand;

    final options = <(double, DuoBorderInsets)>[
      if (fromSides && left <= 0)
        (right, (left: right, top: 0, right: 0, bottom: 0)),
      if (fromEnds && top <= 0)
        (bottom, (left: 0, top: bottom, right: 0, bottom: 0)),
      if (fromSides && right >= width)
        (width - left, (left: 0, top: 0, right: width - left, bottom: 0)),
      if (fromEnds && bottom >= height)
        (height - top, (left: 0, top: 0, right: 0, bottom: height - top)),
    ];
    if (options.isEmpty) continue;

    final pick = options.reduce((a, b) => a.$1 <= b.$1 ? a : b).$2;
    insets = (
      left: math.max(insets.left, pick.left),
      top: math.max(insets.top, pick.top),
      right: math.max(insets.right, pick.right),
      bottom: math.max(insets.bottom, pick.bottom),
    );
  }
  return insets;
}
