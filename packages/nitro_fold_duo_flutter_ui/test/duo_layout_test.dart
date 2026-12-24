import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_fold_duo_flutter_ui/nitro_fold_duo_flutter_ui.dart';

DuoReservedRegion _region(DuoRegionKind kind, Rect r, {bool isActive = true}) =>
    DuoReservedRegion(
      kind: kind,
      left: r.left,
      top: r.top,
      width: r.width,
      height: r.height,
      marginLeft: 0,
      marginTop: 0,
      marginRight: 0,
      marginBottom: 0,
      isActive: isActive,
    );

DuoState _state(List<DuoReservedRegion> regions) => DuoState(
  isSupported: true,
  hingeStatus: DuoHingeStatus.partiallyOpen,
  verticalBarEdge: DuoVerticalBarEdge.trailing,
  hingeAngle: 1.5,
  regions: regions,
  cornerInsets: const DuoInsets(left: 0, top: 0, right: 0, bottom: 0),
);

const _box = Size(400, 800);

void main() {
  group('DuoRegionGeometry', () {
    test('exposes the protective margins baked into the frame', () {
      final r = _region(
        DuoRegionKind.occlusion,
        const Rect.fromLTWH(10, 20, 30, 40),
      );
      expect(r.rect, const Rect.fromLTWH(10, 20, 30, 40));
      expect(r.margins, EdgeInsets.zero);

      final padded = DuoReservedRegion(
        kind: DuoRegionKind.division,
        left: 0,
        top: 0,
        width: 10,
        height: 10,
        marginLeft: 1,
        marginTop: 2,
        marginRight: 3,
        marginBottom: 4,
        isActive: true,
      );
      expect(padded.margins, const EdgeInsets.fromLTRB(1, 2, 3, 4));
    });
  });

  group('duoDivisionBand', () {
    test('no regions does not split', () {
      expect(duoDivisionBand(_state([]), _box), isNull);
    });

    test('horizontal band splits top from bottom', () {
      final state = _state([
        _region(DuoRegionKind.division, const Rect.fromLTWH(0, 380, 400, 40)),
      ]);
      final split = duoDivisionBand(state, _box);
      expect(split, isNotNull);
      expect(split!.horizontal, isTrue);
      expect(split.band, const Rect.fromLTWH(0, 380, 400, 40));
    });

    test('vertical band splits leading from trailing', () {
      final state = _state([
        _region(DuoRegionKind.division, const Rect.fromLTWH(180, 0, 40, 800)),
      ]);
      final split = duoDivisionBand(state, _box);
      expect(split, isNotNull);
      expect(split!.horizontal, isFalse);
      expect(split.band.left, 180);
    });

    test('inactive division is ignored', () {
      final state = _state([
        _region(
          DuoRegionKind.division,
          const Rect.fromLTWH(0, 380, 400, 40),
          isActive: false,
        ),
      ]);
      expect(duoDivisionBand(state, _box), isNull);
    });

    test('occlusion is never treated as a division', () {
      final state = _state([
        _region(DuoRegionKind.occlusion, const Rect.fromLTWH(0, 380, 400, 40)),
      ]);
      expect(duoDivisionBand(state, _box), isNull);
    });

    test('band that misses the box does not split', () {
      final state = _state([
        _region(DuoRegionKind.division, const Rect.fromLTWH(0, 900, 400, 40)),
      ]);
      expect(duoDivisionBand(state, _box), isNull);
    });

    test('band that only clips an edge leaves nothing on one side', () {
      final state = _state([
        _region(DuoRegionKind.division, const Rect.fromLTWH(0, -10, 400, 40)),
      ]);
      expect(duoDivisionBand(state, _box), isNull);
    });

    test('origin translates the band into the local box', () {
      // Division at global y 380..420; a box starting at global y 300 sees it
      // at local y 80..120 and is split by it.
      final state = _state([
        _region(DuoRegionKind.division, const Rect.fromLTWH(0, 380, 400, 40)),
      ]);
      final split = duoDivisionBand(
        state,
        const Size(400, 500),
        origin: const Offset(0, 300),
      );
      expect(split, isNotNull);
      expect(split!.band.top, 80);

      // The same division misses a box that starts below it.
      expect(
        duoDivisionBand(
          state,
          const Size(400, 500),
          origin: const Offset(0, 500),
        ),
        isNull,
      );
    });
  });

  group('duoOcclusionInsets', () {
    test('no regions means no padding', () {
      expect(duoOcclusionInsets(_state([]), _box), EdgeInsets.zero);
    });

    test('corner region is cleared from its cheapest edge only', () {
      // Touches the top (cost 170) and the right (cost 84) — take the right.
      final state = _state([
        _region(DuoRegionKind.occlusion, const Rect.fromLTWH(316, 0, 84, 170)),
      ]);
      expect(duoOcclusionInsets(state, _box), const EdgeInsets.only(right: 84));
    });

    test('regions on opposite edges both apply', () {
      final state = _state([
        _region(DuoRegionKind.occlusion, const Rect.fromLTWH(0, 0, 400, 30)),
        _region(DuoRegionKind.occlusion, const Rect.fromLTWH(0, 760, 400, 40)),
      ]);
      expect(
        duoOcclusionInsets(state, _box),
        const EdgeInsets.only(top: 30, bottom: 40),
      );
    });

    test('the deepest region on an edge wins', () {
      final state = _state([
        _region(DuoRegionKind.occlusion, const Rect.fromLTWH(0, 0, 400, 30)),
        _region(DuoRegionKind.occlusion, const Rect.fromLTWH(0, 0, 400, 50)),
      ]);
      expect(duoOcclusionInsets(state, _box), const EdgeInsets.only(top: 50));
    });

    test('a region floating inside the box cannot be padded away', () {
      final state = _state([
        _region(DuoRegionKind.occlusion, const Rect.fromLTWH(180, 380, 40, 40)),
      ]);
      expect(duoOcclusionInsets(state, _box), EdgeInsets.zero);
    });

    test('a region outside the box is ignored', () {
      final state = _state([
        _region(DuoRegionKind.occlusion, const Rect.fromLTWH(0, 900, 400, 40)),
      ]);
      expect(duoOcclusionInsets(state, _box), EdgeInsets.zero);
    });

    test('inactive region is ignored', () {
      final state = _state([
        _region(
          DuoRegionKind.occlusion,
          const Rect.fromLTWH(0, 0, 400, 30),
          isActive: false,
        ),
      ]);
      expect(duoOcclusionInsets(state, _box), EdgeInsets.zero);
    });

    test('origin translates the region into the local box', () {
      // Global region 0..30 is above a box that starts at global y 100, so it
      // no longer touches that box at all.
      final state = _state([
        _region(DuoRegionKind.occlusion, const Rect.fromLTWH(0, 0, 400, 30)),
      ]);
      expect(
        duoOcclusionInsets(state, _box, origin: const Offset(0, 100)),
        EdgeInsets.zero,
      );
    });
  });

  group('a division along an edge', () {
    // What Split View leaves of the fold: the window stops at the crease, so
    // the band only clips one edge of it.
    const cases = <(String, Rect, EdgeInsets)>[
      ('right', Rect.fromLTWH(386, 0, 14, 800), EdgeInsets.only(right: 14)),
      ('left', Rect.fromLTWH(0, 0, 14, 800), EdgeInsets.only(left: 14)),
      ('top', Rect.fromLTWH(0, 0, 400, 14), EdgeInsets.only(top: 14)),
      ('bottom', Rect.fromLTWH(0, 786, 400, 14), EdgeInsets.only(bottom: 14)),
      // Overhanging the box, as the frame does before the window clips it.
      ('right', Rect.fromLTWH(386, 0, 40, 800), EdgeInsets.only(right: 14)),
      ('left', Rect.fromLTWH(-26, 0, 40, 800), EdgeInsets.only(left: 14)),
    ];

    test('is cleared from that edge and no other', () {
      for (final (edge, rect, expected) in cases) {
        final state = _state([_region(DuoRegionKind.division, rect)]);

        expect(duoDivisionEdgeInsets(state, _box), expected, reason: edge);
        expect(duoOcclusionInsets(state, _box), expected, reason: edge);
        // It separates nothing, so there is no band to split around.
        expect(duoDivisionBand(state, _box), isNull, reason: edge);
      }
    });

    test('a division that crosses the box is left to the split', () {
      for (final rect in const [
        Rect.fromLTWH(180, 0, 40, 800),
        Rect.fromLTWH(0, 380, 400, 40),
        // An Android fold has no thickness.
        Rect.fromLTWH(200, 0, 0, 800),
      ]) {
        final state = _state([_region(DuoRegionKind.division, rect)]);

        expect(duoDivisionEdgeInsets(state, _box), EdgeInsets.zero);
        expect(duoOcclusionInsets(state, _box), EdgeInsets.zero);
        expect(duoDivisionBand(state, _box), isNotNull);
      }
    });

    test('is ignored when flat, outside the box, or of no thickness', () {
      for (final region in [
        _region(
          DuoRegionKind.division,
          const Rect.fromLTWH(386, 0, 14, 800),
          isActive: false,
        ),
        _region(DuoRegionKind.division, const Rect.fromLTWH(400, 0, 40, 800)),
        _region(DuoRegionKind.division, const Rect.fromLTWH(400, 0, 0, 800)),
      ]) {
        expect(duoDivisionEdgeInsets(_state([region]), _box), EdgeInsets.zero);
      }
    });

    test('resolves against the box it is asked about', () {
      final state = _state([
        _region(DuoRegionKind.division, const Rect.fromLTWH(456, 0, 14, 669)),
      ]);
      const origin = Offset(100, 0);

      // A 370-wide box starting at x 100 ends at 470, where the band does.
      expect(
        duoDivisionEdgeInsets(state, const Size(370, 669), origin: origin),
        const EdgeInsets.only(right: 14),
      );
      // A narrower one stops short of it.
      expect(
        duoDivisionEdgeInsets(state, const Size(300, 669), origin: origin),
        EdgeInsets.zero,
      );
    });

    test('occlusions are not the division helper\'s business', () {
      final state = _state([
        _region(DuoRegionKind.occlusion, const Rect.fromLTWH(316, 0, 84, 170)),
        _region(DuoRegionKind.division, const Rect.fromLTWH(0, 0, 14, 800)),
      ]);

      expect(
        duoDivisionEdgeInsets(state, _box),
        const EdgeInsets.only(left: 14),
      );
      expect(
        duoOcclusionInsets(state, _box),
        const EdgeInsets.only(left: 14, right: 84),
      );
    });
  });
}
