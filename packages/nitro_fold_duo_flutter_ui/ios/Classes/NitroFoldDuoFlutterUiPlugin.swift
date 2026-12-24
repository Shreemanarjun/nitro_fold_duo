import Flutter
import UIKit

/// Registers only the Flutter platform views. The Nitro fold implementation is
/// self-registering in the pure-Dart core pod, so it works without Flutter.
public class NitroFoldDuoFlutterUiPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        registrar.register(
            DuoGlassCapsuleFactory(), withId: "nitro_fold_duo/glass_capsule")
        registrar.register(
            DuoGlassSurfaceFactory(), withId: "nitro_fold_duo/glass_surface")
    }
}
