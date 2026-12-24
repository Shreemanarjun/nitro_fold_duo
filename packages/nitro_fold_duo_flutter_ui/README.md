# nitro_fold_duo_flutter_ui

Flutter widgets, Material integrations and native Liquid Glass platform views
for [`nitro_fold_duo`](https://pub.dev/packages/nitro_fold_duo).

This package re-exports the pure-Dart core, so Flutter apps import one package:

```yaml
dependencies:
  nitro_fold_duo_flutter_ui: ^0.0.1
```

```dart
import 'package:nitro_fold_duo_flutter_ui/nitro_fold_duo_flutter_ui.dart';

SignalBuilder(
  builder: (context) => Text(duoState.value.hingeStatus.name),
)
```

It provides `DuoSplit`, `DuoOcclusionSafeArea`, `DuoDisplayFeatures`,
`DuoBarScaffold`, `DuoVerticalBar`, `DuoGlassCapsule`, `DuoGlassSurface`,
`DuoBarStyle`, `DuoBarTheme`, `DuoLayout` and the Flutter geometry adapters.
It re-exports `signals_flutter` and requires Flutter 3.29 or later.

For DartNative apps use the pure-Dart core package directly. The Flutter
widgets and platform views in this package are not available in DartNative.
See the [main README](https://github.com/Shreemanarjun/nitro_fold_duo#readme)
for platform setup and limits.
