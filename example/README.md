# nitro_fold_duo_example

Demonstrates the Flutter widgets from `nitro_fold_duo_flutter_ui`, which
re-exports the pure-Dart `nitro_fold_duo` core.

The example depends on both packages by path:

```yaml
dependencies:
  nitro_fold_duo:
    path: ../
  nitro_fold_duo_flutter_ui:
    path: ../packages/nitro_fold_duo_flutter_ui
```

Run it on a connected device or simulator:

```sh
flutter pub get
flutter test
flutter run
```

For tests, `flutter test` runs the widget tests. `flutter analyze` checks the
example, the UI package and the pure core. See the root README for the full API
and DartNative setup.
