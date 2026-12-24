import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitro_fold_duo_flutter_ui/nitro_fold_duo_flutter_ui.dart';

import 'duo_test_support.dart';

const _primary = Key('primary');
const _secondary = Key('secondary');
const _child = Key('child');

class _Split extends StatelessWidget {
  const _Split({this.fallbackAxis = Axis.vertical});

  final Axis fallbackAxis;

  @override
  Widget build(BuildContext context) => DuoSplit(
    fallbackAxis: fallbackAxis,
    primary: const ColoredBox(key: _primary, color: Color(0xFF000000)),
    secondary: const ColoredBox(key: _secondary, color: Color(0xFFFFFFFF)),
  );
}

void main() {
  tearDown(() => debugSetDuoState(null));

  group('DuoSplit', () {
    testWidgets('puts the panes either side of a horizontal fold', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      debugSetDuoState(
        duo(regions: [division(const Rect.fromLTWH(0, 380, 400, 40))]),
      );

      await tester.pumpWidget(
        host(child: const _Split(), size: const Size(400, 800)),
      );

      // The band itself stays empty: 380 above it, 380 below, 40 reserved.
      expect(tester.getSize(find.byKey(_primary)).height, 380);
      expect(tester.getSize(find.byKey(_secondary)).height, 380);
      expect(tester.getTopLeft(find.byKey(_secondary)).dy, 420);
    });

    testWidgets('puts the panes either side of a vertical fold', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      debugSetDuoState(
        duo(regions: [division(const Rect.fromLTWH(180, 0, 40, 800))]),
      );

      await tester.pumpWidget(
        host(child: const _Split(), size: const Size(400, 800)),
      );

      expect(tester.getSize(find.byKey(_primary)).width, 180);
      expect(tester.getTopLeft(find.byKey(_secondary)).dx, 220);
    });

    testWidgets('shares the box along the fallback axis with no fold', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      debugSetDuoState(duo(hinge: DuoHingeStatus.closed));

      await tester.pumpWidget(
        host(child: const _Split(), size: const Size(400, 800)),
      );
      expect(tester.getSize(find.byKey(_primary)).height, 400);

      await tester.pumpWidget(
        host(
          child: const _Split(fallbackAxis: Axis.horizontal),
          size: const Size(400, 800),
        ),
      );
      expect(tester.getSize(find.byKey(_primary)).width, 200);
    });

    testWidgets('with no fallback axis it follows the box', (tester) async {
      // What the system's split arrangement does: side by side when the box
      // is wider than it is tall, stacked when it is taller than it is wide.
      const auto = DuoSplit(
        primary: ColoredBox(key: _primary, color: Color(0xFF000000)),
        secondary: ColoredBox(key: _secondary, color: Color(0xFFFFFFFF)),
      );
      addTearDown(() => tester.binding.setSurfaceSize(null));
      debugSetDuoState(duo(hinge: DuoHingeStatus.closed));

      await tester.binding.setSurfaceSize(const Size(400, 800));
      await tester.pumpWidget(host(child: auto, size: const Size(400, 800)));
      expect(tester.getSize(find.byKey(_primary)).height, 400);

      await tester.binding.setSurfaceSize(const Size(800, 400));
      await tester.pumpWidget(host(child: auto, size: const Size(800, 400)));
      expect(tester.getSize(find.byKey(_primary)).width, 400);
    });

    testWidgets('re-splits when the device folds', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      debugSetDuoState(duo(hinge: DuoHingeStatus.closed));

      await tester.pumpWidget(
        host(child: const _Split(), size: const Size(400, 800)),
      );
      expect(tester.getSize(find.byKey(_primary)).height, 400);

      debugSetDuoState(
        duo(regions: [division(const Rect.fromLTWH(0, 380, 400, 40))]),
      );
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byKey(_primary)).height, 380);
    });

    testWidgets('resolves the fold against its own box, not the window', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      // A fold at global y 380..420, under a 200pt header: locally 180..220.
      debugSetDuoState(
        duo(regions: [division(const Rect.fromLTWH(0, 380, 400, 40))]),
      );

      await tester.pumpWidget(
        host(
          size: const Size(400, 800),
          child: Column(
            children: [
              const SizedBox(
                height: 200,
                child: ColoredBox(color: Color(0xFF000000)),
              ),
              Expanded(child: const _Split()),
            ],
          ),
        ),
      );
      // The origin is read after layout, so the split settles a frame later.
      await tester.pump();

      expect(tester.getSize(find.byKey(_primary)).height, 180);
    });

    testWidgets('follows an ancestor that moves it without rebuilding it', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      debugSetDuoState(
        duo(regions: [division(const Rect.fromLTWH(0, 380, 400, 40))]),
      );
      // Only the header rebuilds, the way a safe-area inset arrives a frame
      // after a rotation: the split is moved, not rebuilt.
      final header = ValueNotifier<double>(100);
      addTearDown(header.dispose);

      await tester.pumpWidget(
        host(
          size: const Size(400, 800),
          child: Column(
            children: [
              ValueListenableBuilder<double>(
                valueListenable: header,
                builder: (context, height, _) => SizedBox(height: height),
              ),
              const Expanded(child: _Split()),
            ],
          ),
        ),
      );
      await tester.pump();
      expect(tester.getSize(find.byKey(_primary)).height, 280);

      header.value = 200;
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(_primary)).height, 180);

      header.value = 0;
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(_primary)).height, 380);
    });
  });

  group('customisation', () {
    testWidgets('DuoSplit can draw inside the reserved band', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      debugSetDuoState(
        duo(regions: [division(const Rect.fromLTWH(0, 380, 400, 40))]),
      );

      await tester.pumpWidget(
        host(
          size: const Size(400, 800),
          child: DuoSplit(
            primary: const ColoredBox(key: _primary, color: Color(0xFF000000)),
            secondary: const ColoredBox(
              key: _secondary,
              color: Color(0xFFFFFFFF),
            ),
            band: const ColoredBox(key: Key('band'), color: Color(0xFFFF0000)),
          ),
        ),
      );

      // The band fills the crease the panes leave empty.
      expect(tester.getSize(find.byKey(const Key('band'))).height, 40);
      expect(tester.getTopLeft(find.byKey(const Key('band'))).dy, 380);
    });

    testWidgets('DuoOcclusionSafeArea honours a minimum', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      // A camera on the right worth 84, and a floor of 20 everywhere.
      debugSetDuoState(
        duo(regions: [occlusion(const Rect.fromLTWH(316, 0, 84, 170))]),
      );

      await tester.pumpWidget(
        host(
          size: const Size(400, 800),
          child: const DuoOcclusionSafeArea(
            minimum: EdgeInsets.all(20),
            child: ColoredBox(key: _child, color: Color(0xFF000000)),
          ),
        ),
      );

      // Right takes the camera's 84; the other edges take the floor.
      expect(tester.getSize(find.byKey(_child)).width, 400 - 84 - 20);
      expect(tester.getTopLeft(find.byKey(_child)), const Offset(20, 20));
    });
  });

  group('DuoOcclusionSafeArea', () {
    testWidgets('clears an occlusion from the cheapest edge', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      // Touches top (cost 170) and right (cost 84): the right edge wins.
      debugSetDuoState(
        duo(regions: [occlusion(const Rect.fromLTWH(316, 0, 84, 170))]),
      );

      await tester.pumpWidget(
        host(
          size: const Size(400, 800),
          child: const DuoOcclusionSafeArea(
            child: ColoredBox(key: _child, color: Color(0xFF000000)),
          ),
        ),
      );

      expect(tester.getSize(find.byKey(_child)).width, 400 - 84);
    });

    testWidgets('leaves the child alone when nothing is occluded', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      debugSetDuoState(duo());

      await tester.pumpWidget(
        host(
          size: const Size(400, 800),
          child: DuoOcclusionSafeArea(
            child: const ColoredBox(key: _child, color: Color(0xFF000000)),
          ),
        ),
      );

      expect(tester.getSize(find.byKey(_child)), const Size(400, 800));
    });
  });
}
