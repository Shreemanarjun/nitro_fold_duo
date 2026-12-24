import Combine
import Foundation
import UIKit

/// Host-neutral holders for the Liquid Glass platform views.
///
/// The Flutter platform views that fill these registries live in the companion
/// UI package (`nitro_fold_duo_flutter_ui`) so this core compiles and runs
/// under DartNative without the Flutter SDK. With no views registered the
/// native calls are harmless no-ops.
public protocol DuoGlassCapsuleApplying: AnyObject {
    @MainActor func apply(
        symbols: [String], titles: [String], selectedIndex: Int, tint: Int,
        symbolPointSize: Double, isDark: Bool)
    @MainActor func setMenu(buttonIndex: Int, titles: [String], symbols: [String])
}

public protocol DuoGlassSurfaceApplying: AnyObject {
    @MainActor func apply(cornerRadius: Double, tint: Int, isDark: Bool)
}

extension DuoBarPress: @unchecked Sendable {}

/// Carries capsule button presses from the UIKit main thread to Dart's UI
/// isolate over the Nitro stream.
public final class DuoCapsuleBus: @unchecked Sendable {
    public static let shared = DuoCapsuleBus()
    public let presses = PassthroughSubject<DuoBarPress, Never>()
    private init() {}
}

/// Live capsules, keyed by the platform view id the host assigned.
@MainActor
public final class DuoGlassCapsuleRegistry {
    public static let shared = DuoGlassCapsuleRegistry()
    private var views: [Int64: DuoGlassCapsuleApplying] = [:]

    private init() {}

    public func add(_ view: DuoGlassCapsuleApplying, id: Int64) {
        views[id] = view
    }

    public func remove(id: Int64) {
        views.removeValue(forKey: id)
    }

    public func apply(
        id: Int64, symbols: [String], titles: [String], selectedIndex: Int,
        tint: Int, symbolPointSize: Double, isDark: Bool
    ) {
        views[id]?.apply(
            symbols: symbols, titles: titles, selectedIndex: selectedIndex,
            tint: tint, symbolPointSize: symbolPointSize, isDark: isDark)
    }

    public func setMenu(
        id: Int64, buttonIndex: Int, titles: [String], symbols: [String]
    ) {
        views[id]?.setMenu(
            buttonIndex: buttonIndex, titles: titles, symbols: symbols)
    }
}

/// Live glass surfaces, keyed by the platform view id the host assigned.
@MainActor
public final class DuoGlassSurfaceRegistry {
    public static let shared = DuoGlassSurfaceRegistry()
    private var views: [Int64: DuoGlassSurfaceApplying] = [:]

    private init() {}

    public func add(_ view: DuoGlassSurfaceApplying, id: Int64) {
        views[id] = view
    }

    public func remove(id: Int64) {
        views.removeValue(forKey: id)
    }

    public func apply(
        id: Int64, cornerRadius: Double, tint: Int, isDark: Bool
    ) {
        views[id]?.apply(
            cornerRadius: cornerRadius, tint: tint, isDark: isDark)
    }
}
