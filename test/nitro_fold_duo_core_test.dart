import 'dart:async';

import 'package:nitro_fold_duo/nitro_fold_duo.dart';
import 'package:test/test.dart';

/// Pure-Dart core stand-in for the native bridge, with no Flutter imports.
class FakeDuoBridge implements NitroFoldDuo {
  FakeDuoBridge({DuoState? initial})
    : _current = initial ?? duoStateUnavailable;

  DuoState _current;
  final _states = StreamController<DuoState>.broadcast();
  final _presses = StreamController<DuoBarPress>.broadcast();

  void emit(DuoState state) {
    _current = state;
    _states.add(state);
  }

  @override
  DuoState currentState() => _current;

  @override
  Stream<DuoState> get stateChanges => _states.stream;

  @override
  Stream<DuoBarPress> get glassCapsulePresses => _presses.stream;

  @override
  void updateGlassCapsule(
    int viewId,
    List<String> symbols,
    List<String> titles,
    int selectedIndex,
    int tint,
    double symbolPointSize,
    bool isDark,
  ) {}

  @override
  void updateGlassSurface(
    int viewId,
    double cornerRadius,
    int tint,
    bool isDark,
  ) {}

  @override
  void setGlassCapsuleMenu(
    int viewId,
    int buttonIndex,
    List<String> titles,
    List<String> symbols,
  ) {}

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DuoReservedRegion _region(
  DuoRegionKind kind,
  double left,
  double top,
  double width,
  double height, {
  bool isActive = true,
}) => DuoReservedRegion(
  kind: kind,
  left: left,
  top: top,
  width: width,
  height: height,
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

void main() {
  tearDown(() {
    debugClearDuoBridge();
    debugSetDuoState(null);
  });

  group('duoBridge', () {
    test('is null where the native library is absent', () {
      expect(duoBridge, isNull);
    });

    test('answers an override and clears back to the real bridge', () {
      final fake = FakeDuoBridge();
      debugSetDuoBridge(fake);
      expect(duoBridge, same(fake));

      debugSetDuoBridge(null);
      expect(duoBridge, isNull);

      debugClearDuoBridge();
      expect(duoBridge, isNull);
    });
  });

  group('duoState', () {
    test('reports no Duo when the native bridge is unavailable', () {
      expect(duoState.value, duoStateUnavailable);
      expect(duoState.value.isSupported, isFalse);
      expect(duoState.value.regions, isEmpty);
    });

    test('is the same signal every read', () {
      expect(identical(duoState, duoState), isTrue);
    });

    test('debugSetDuoState publishes a staged device', () {
      final staged = _state([_region(DuoRegionKind.division, 0, 0, 40, 800)]);
      debugSetDuoState(staged);
      expect(duoState.value, same(staged));
    });

    test('seeds from the bridge and follows its stream', () async {
      final fake = FakeDuoBridge(
        initial: _state([_region(DuoRegionKind.division, 0, 380, 400, 40)]),
      );
      debugSetDuoBridge(fake);
      debugSetDuoState(null);

      expect(duoState.value.hingeStatus, DuoHingeStatus.partiallyOpen);

      fake.emit(
        DuoState(
          isSupported: true,
          hingeStatus: DuoHingeStatus.fullyOpen,
          verticalBarEdge: DuoVerticalBarEdge.leading,
          hingeAngle: 3.1,
          regions: const [],
          cornerInsets: const DuoInsets(left: 1, top: 2, right: 3, bottom: 4),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(duoState.value.hingeStatus, DuoHingeStatus.fullyOpen);
      expect(duoVerticalBarEdge.value, DuoVerticalBarEdge.leading);
      expect(duoActiveDivision.value, isNull);
      expect(duoHingeStatus.value, DuoHingeStatus.fullyOpen);
    });

    test('debugSetDuoState(null) drops back to the device', () {
      debugSetDuoState(_state([]));
      debugSetDuoState(null);
      expect(duoState.value, duoStateUnavailable);
    });
  });

  group('pure region helpers', () {
    test('active regions filter by kind and isActive', () {
      final state = _state([
        _region(DuoRegionKind.division, 0, 380, 400, 40),
        _region(DuoRegionKind.occlusion, 0, 0, 400, 30),
        _region(DuoRegionKind.division, 0, 0, 0, 800, isActive: false),
      ]);
      expect(state.activeDivisions, hasLength(1));
      expect(state.activeDivision!.top, 380);
      expect(state.activeOcclusions, hasLength(1));
      expect(state.activeDivision!.isHorizontalBand, isTrue);
    });

    test('inactive division yields no active division', () {
      final state = _state([
        _region(DuoRegionKind.division, 0, 380, 400, 40, isActive: false),
      ]);
      expect(state.activeDivision, isNull);
    });
  });

  group('duoDivisionBandIn', () {
    const boxWidth = 400.0;
    const boxHeight = 800.0;

    test('no regions does not split', () {
      expect(
        duoDivisionBandIn(_state([]), width: boxWidth, height: boxHeight),
        isNull,
      );
    });

    test('horizontal band splits top from bottom', () {
      final state = _state([_region(DuoRegionKind.division, 0, 380, 400, 40)]);
      final split = duoDivisionBandIn(
        state,
        width: boxWidth,
        height: boxHeight,
      );
      expect(split, isNotNull);
      expect(split!.horizontal, isTrue);
      expect(split.top, 380);
      expect(split.height, 40);
    });

    test('vertical band splits leading from trailing', () {
      final state = _state([_region(DuoRegionKind.division, 180, 0, 40, 800)]);
      final split = duoDivisionBandIn(
        state,
        width: boxWidth,
        height: boxHeight,
      );
      expect(split, isNotNull);
      expect(split!.horizontal, isFalse);
      expect(split.left, 180);
    });

    test('inactive division and occlusion are ignored', () {
      expect(
        duoDivisionBandIn(
          _state([
            _region(DuoRegionKind.division, 0, 380, 400, 40, isActive: false),
          ]),
          width: boxWidth,
          height: boxHeight,
        ),
        isNull,
      );
      expect(
        duoDivisionBandIn(
          _state([_region(DuoRegionKind.occlusion, 0, 380, 400, 40)]),
          width: boxWidth,
          height: boxHeight,
        ),
        isNull,
      );
    });

    test('miss or edge-only band does not split', () {
      expect(
        duoDivisionBandIn(
          _state([_region(DuoRegionKind.division, 0, 900, 400, 40)]),
          width: boxWidth,
          height: boxHeight,
        ),
        isNull,
      );
      expect(
        duoDivisionBandIn(
          _state([_region(DuoRegionKind.division, 0, -10, 400, 40)]),
          width: boxWidth,
          height: boxHeight,
        ),
        isNull,
      );
    });

    test('origin translates the band into the local box', () {
      final state = _state([_region(DuoRegionKind.division, 0, 380, 400, 40)]);
      final split = duoDivisionBandIn(
        state,
        width: 400,
        height: 500,
        originY: 300,
      );
      expect(split, isNotNull);
      expect(split!.top, 80);

      expect(
        duoDivisionBandIn(state, width: 400, height: 500, originY: 500),
        isNull,
      );
    });
  });

  group('duoOcclusionInsetsIn', () {
    const boxWidth = 400.0;
    const boxHeight = 800.0;

    test('no regions means no padding', () {
      expect(
        duoOcclusionInsetsIn(_state([]), width: boxWidth, height: boxHeight),
        (left: 0.0, top: 0.0, right: 0.0, bottom: 0.0),
      );
    });

    test('corner region is cleared from its cheapest edge only', () {
      final state = _state([_region(DuoRegionKind.occlusion, 316, 0, 84, 170)]);
      expect(duoOcclusionInsetsIn(state, width: boxWidth, height: boxHeight), (
        left: 0.0,
        top: 0.0,
        right: 84.0,
        bottom: 0.0,
      ));
    });

    test('regions on opposite edges both apply and deepest wins', () {
      final state = _state([
        _region(DuoRegionKind.occlusion, 0, 0, 400, 30),
        _region(DuoRegionKind.occlusion, 0, 0, 400, 50),
        _region(DuoRegionKind.occlusion, 0, 760, 400, 40),
      ]);
      expect(duoOcclusionInsetsIn(state, width: boxWidth, height: boxHeight), (
        left: 0.0,
        top: 50.0,
        right: 0.0,
        bottom: 40.0,
      ));
    });

    test('floating, outside and inactive regions are ignored', () {
      expect(
        duoOcclusionInsetsIn(
          _state([_region(DuoRegionKind.occlusion, 180, 380, 40, 40)]),
          width: boxWidth,
          height: boxHeight,
        ),
        (left: 0.0, top: 0.0, right: 0.0, bottom: 0.0),
      );
      expect(
        duoOcclusionInsetsIn(
          _state([_region(DuoRegionKind.occlusion, 0, 900, 400, 40)]),
          width: boxWidth,
          height: boxHeight,
        ),
        (left: 0.0, top: 0.0, right: 0.0, bottom: 0.0),
      );
      expect(
        duoOcclusionInsetsIn(
          _state([
            _region(DuoRegionKind.occlusion, 0, 0, 400, 30, isActive: false),
          ]),
          width: boxWidth,
          height: boxHeight,
        ),
        (left: 0.0, top: 0.0, right: 0.0, bottom: 0.0),
      );
    });

    test('origin translates the region into the local box', () {
      final state = _state([_region(DuoRegionKind.occlusion, 0, 0, 400, 30)]);
      expect(
        duoOcclusionInsetsIn(
          state,
          width: boxWidth,
          height: boxHeight,
          originY: 100,
        ),
        (left: 0.0, top: 0.0, right: 0.0, bottom: 0.0),
      );
    });
  });

  group('division along an edge', () {
    test('is cleared from that edge only', () {
      final cases = <(DuoReservedRegion, DuoBorderInsets)>[
        (
          _region(DuoRegionKind.division, 386, 0, 14, 800),
          (left: 0.0, top: 0.0, right: 14.0, bottom: 0.0),
        ),
        (
          _region(DuoRegionKind.division, 0, 0, 14, 800),
          (left: 14.0, top: 0.0, right: 0.0, bottom: 0.0),
        ),
        (
          _region(DuoRegionKind.division, 0, 0, 400, 14),
          (left: 0.0, top: 14.0, right: 0.0, bottom: 0.0),
        ),
        (
          _region(DuoRegionKind.division, 0, 786, 400, 14),
          (left: 0.0, top: 0.0, right: 0.0, bottom: 14.0),
        ),
      ];
      for (final (region, expected) in cases) {
        final state = _state([region]);
        expect(
          duoDivisionEdgeInsetsIn(state, width: 400, height: 800),
          expected,
          reason: '$region',
        );
        expect(
          duoOcclusionInsetsIn(state, width: 400, height: 800),
          expected,
          reason: '$region',
        );
        expect(
          duoDivisionBandIn(state, width: 400, height: 800),
          isNull,
          reason: '$region',
        );
      }
    });

    test('division crossing the box is left to the split', () {
      for (final region in [
        _region(DuoRegionKind.division, 180, 0, 40, 800),
        _region(DuoRegionKind.division, 0, 380, 400, 40),
        _region(DuoRegionKind.division, 200, 0, 0, 800),
      ]) {
        final state = _state([region]);
        expect(duoDivisionEdgeInsetsIn(state, width: 400, height: 800), (
          left: 0.0,
          top: 0.0,
          right: 0.0,
          bottom: 0.0,
        ));
        expect(duoOcclusionInsetsIn(state, width: 400, height: 800), (
          left: 0.0,
          top: 0.0,
          right: 0.0,
          bottom: 0.0,
        ));
        expect(duoDivisionBandIn(state, width: 400, height: 800), isNotNull);
      }
    });

    test('resolves against the box it is asked about', () {
      final state = _state([_region(DuoRegionKind.division, 456, 0, 14, 669)]);
      expect(
        duoDivisionEdgeInsetsIn(state, width: 370, height: 669, originX: 100),
        (left: 0.0, top: 0.0, right: 14.0, bottom: 0.0),
      );
      expect(
        duoDivisionEdgeInsetsIn(state, width: 300, height: 669, originX: 100),
        (left: 0.0, top: 0.0, right: 0.0, bottom: 0.0),
      );
    });
  });
}
