import Combine
import Flutter
import UIKit
import XCTest

@testable import nitro_fold_duo
@testable import nitro_fold_duo_flutter_ui

/// The plugin's native side, checked against UIKit itself.
///
/// The hinge can only be moved from the host, so `tool/ios_contract.sh` sets a
/// pose, names it in `DUO_STATUS` and `DUO_ANGLE`, and runs this once per pose.
/// Run without them, the pose is whatever the simulator is in and everything
/// that does not depend on knowing it is still checked.
@MainActor
final class DuoContractTests: XCTestCase {

  private func poll<T>(
    _ what: String, timeout: TimeInterval = 30, _ read: () -> T?
  ) async throws -> T {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
      if let value = read() { return value }
      try await Task.sleep(nanoseconds: 100_000_000)
    }
    XCTFail("\(what) never happened")
    throw CancellationError()
  }

  private func flutterView() -> UIView? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
    return (windows.first(where: \.isKeyWindow) ?? windows.first)?
      .rootViewController?.viewIfLoaded
  }

  /// What UIKit reports for [view] right now, in the plugin's own terms.
  @available(iOS 27.1, *)
  private func regions(of view: UIView) -> [DuoReservedRegion] {
    let kinds: [(UIView.ReservedRegion.Kind, DuoRegionKind)] = [
      (.division, .division), (.occlusion, .occlusion),
    ]
    return kinds.flatMap { native, kind in
      view.reservedRegions(kind: native, options: .includeInactive).map {
        DuoReservedRegion(
          kind: kind, left: $0.frame.minX, top: $0.frame.minY,
          width: $0.frame.width, height: $0.frame.height,
          marginLeft: $0.margins.left, marginTop: $0.margins.top,
          marginRight: $0.margins.right, marginBottom: $0.margins.bottom,
          isActive: $0.isActive)
      }
    }
  }

  /// Everything that has to hold whatever the pose and rotation.
  @available(iOS 27.1, *)
  private func check(_ state: DuoState, on view: UIView, _ context: String) {
    XCTAssertTrue(state.isSupported, context)

    // The plugin reads from its own probe view. Agreeing with the Flutter
    // view is what makes its frames Flutter's logical pixels.
    XCTAssertEqual(state.regions, regions(of: view), context)
    XCTAssertEqual(
      state.verticalBarEdge.rawValue,
      Int64(view.traitCollection.verticalBarEdge.rawValue), context)
    let corners = view.edgeInsets(for: .safeArea(cornerAdaptation: .horizontal))
    XCTAssertEqual(
      state.cornerInsets,
      DuoInsets(
        left: corners.left, top: corners.top, right: corners.right,
        bottom: corners.bottom), context)

    // The default query is the active regions and nothing else, which is why
    // the plugin has to ask for the inactive ones.
    let kinds: [(UIView.ReservedRegion.Kind, DuoRegionKind)] = [
      (.division, .division), (.occlusion, .occlusion),
    ]
    for (native, kind) in kinds {
      XCTAssertEqual(
        view.reservedRegions(kind: native).count,
        state.regions.filter { $0.kind == kind && $0.isActive }.count,
        "\(context): active \(kind)")
    }

    let bounds = view.bounds.insetBy(dx: -0.5, dy: -0.5)
    for region in state.regions {
      let frame = CGRect(
        x: region.left, y: region.top, width: region.width, height: region.height)
      XCTAssertTrue(bounds.contains(frame), "\(context): \(frame) outside \(view.bounds)")
      // The frame already includes its margins.
      XCTAssertGreaterThanOrEqual(
        region.width, region.marginLeft + region.marginRight, context)
      XCTAssertGreaterThanOrEqual(
        region.height, region.marginTop + region.marginBottom, context)
    }

    let divisions = state.regions.filter { $0.kind == .division }
    let angle = state.hingeAngle.map { $0 * 180 / .pi }
    switch state.hingeStatus {
    case .closed:
      // The cover display has no fold to divide it.
      XCTAssertFalse(divisions.contains(where: \.isActive), context)
      XCTAssertEqual(angle ?? -1, 0, accuracy: 1, context)
    case .partiallyOpen:
      XCTAssertEqual(divisions.count, 1, context)
      guard let fold = divisions.first else { return }
      XCTAssertTrue(fold.isActive, context)
      // The band has thickness and runs the full length of the view.
      XCTAssertGreaterThan(min(fold.width, fold.height), 0, context)
      XCTAssertTrue(
        abs(fold.height - view.bounds.height) < 0.5
          || abs(fold.width - view.bounds.width) < 0.5, context)
      XCTAssertTrue((angle ?? -1) > 0 && (angle ?? 999) < 180, context)
    case .fullyOpen:
      // A flat fold is still reported, as something that divides nothing.
      XCTAssertEqual(divisions.count, 1, context)
      XCTAssertFalse(divisions.contains(where: \.isActive), context)
      XCTAssertEqual(angle ?? -1, 180, accuracy: 1, context)
    case .unknown:
      XCTFail("\(context): no hinge status on a device that has a hinge")
    }
  }

  func testPublishedStateMatchesUIKitInEveryRotation() async throws {
    guard #available(iOS 27.1, *) else {
      throw XCTSkip("The fold APIs arrived in iOS 27.1")
    }
    let environment = ProcessInfo.processInfo.environment

    // Dart creates the plugin instance when the first frame reads the state.
    let watcher = try await poll("the plugin attaching") { DuoFoldWatcher.shared }
    let box = watcher.box
    let view = try await poll("the Flutter view") { self.flutterView() }
    _ = try await poll("a supported state") { box.current.isSupported ? true : nil }

    if let status = environment["DUO_STATUS"] {
      _ = try await poll("hinge status \(status)", timeout: 15) {
        String(describing: box.current.hingeStatus) == status ? true : nil
      }
    }
    if let degrees = environment["DUO_ANGLE"].flatMap(Double.init) {
      // The system rounds: asking the simulator for 135° reads back 132.5°.
      let angle = try XCTUnwrap(box.current.hingeAngle) * 180 / .pi
      XCTAssertEqual(angle, degrees, accuracy: 6)
    }

    let scene = try XCTUnwrap(view.window?.windowScene)
    let original = scene.interfaceOrientation
    let masks: [UIInterfaceOrientationMask] = [
      .portrait, .landscapeRight, .landscapeLeft,
      UIInterfaceOrientationMask(rawValue: 1 << UInt(original.rawValue)),
    ]
    var shapes = Set<String>()
    for mask in masks {
      scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask))
      try await Task.sleep(nanoseconds: 1_500_000_000)

      // Nothing tells the plugin the regions moved except a layout pass, so
      // give it one to catch up, then insist it did.
      let context = "\(box.current.hingeStatus) \(Int(view.bounds.width))x\(Int(view.bounds.height))"
      _ = try await poll("\(context): the published regions catching up", timeout: 10) {
        box.current.regions == self.regions(of: view) ? true : nil
      }
      let state = box.current
      check(state, on: view, context)
      // A late Dart subscriber is handed the same state it would read.
      XCTAssertEqual(box.subject.value, state, context)

      // An active fold lies across the short way: the panes it makes are
      // side by side when the view is wide and stacked when it is tall.
      if let fold = state.regions.first(where: { $0.kind == .division && $0.isActive }) {
        XCTAssertEqual(
          fold.height > fold.width, view.bounds.width > view.bounds.height, context)
      }
      shapes.insert(context)
    }
    print("DuoContractTests checked: \(shapes.sorted().joined(separator: ", "))")
  }

  func testACapsuleReportsItsButtonsAndMenuChoices() throws {
    var presses: [DuoBarPress] = []
    let subscription = DuoCapsuleBus.shared.presses.sink { presses.append($0) }
    defer { subscription.cancel() }

    let id: Int64 = 9001
    let capsule = DuoGlassCapsuleView(
      frame: CGRect(x: 0, y: 0, width: 44, height: 132), viewId: id)
    func buttons() -> [UIButton] {
      var found: [UIButton] = []
      func walk(_ view: UIView) {
        if let button = view as? UIButton { found.append(button) }
        view.subviews.forEach(walk)
      }
      walk(capsule.view())
      return found.sorted { $0.tag < $1.tag }
    }
    XCTAssertTrue(buttons().isEmpty)

    // Dart addresses a capsule by its platform view id, through the registry.
    DuoGlassCapsuleRegistry.shared.apply(
      id: id, symbols: ["bookmark", "tag", "ellipsis"], titles: ["Save for later", "", "More"],
      selectedIndex: 1, tint: 0xFF11_2233, symbolPointSize: 17, isDark: true)

    XCTAssertEqual(buttons().map(\.tag), [0, 1, 2])
    XCTAssertEqual(buttons().map(\.isSelected), [false, true, false])
    XCTAssertEqual(buttons()[0].accessibilityLabel, "Save for later")
    XCTAssertEqual(buttons()[2].accessibilityLabel, "More")
    XCTAssertTrue(buttons().allSatisfy { $0.image(for: .normal) != nil })
    XCTAssertEqual(capsule.view().overrideUserInterfaceStyle, .dark)
    var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
    XCTAssertTrue(buttons()[0].tintColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha))
    XCTAssertEqual(red, 0x11 / 255.0, accuracy: 0.01)
    XCTAssertEqual(green, 0x22 / 255.0, accuracy: 0.01)
    XCTAssertEqual(blue, 0x33 / 255.0, accuracy: 0.01)

    // A plain button reports itself, tagged with the view that owns it.
    buttons()[0].sendActions(for: .touchUpInside)
    buttons()[1].sendActions(for: .touchUpInside)
    XCTAssertEqual(presses.map(\.viewId), [id, id])
    XCTAssertEqual(presses.map(\.index), [0, 1])
    XCTAssertEqual(presses.map(\.menuIndex), [-1, -1])

    // The overflow button gets a real menu, and its entries report instead.
    DuoGlassCapsuleRegistry.shared.setMenu(
      id: id, buttonIndex: 2, titles: ["Format", "Theme"],
      symbols: ["textformat", "paintbrush"])
    let overflow = buttons()[2]
    XCTAssertTrue(overflow.showsMenuAsPrimaryAction)
    let entries = try XCTUnwrap(overflow.menu).children.compactMap { $0 as? UIAction }
    XCTAssertEqual(entries.map(\.title), ["Format", "Theme"])
    XCTAssertTrue(entries.allSatisfy { $0.image != nil })

    presses.removeAll()
    overflow.sendActions(for: .touchUpInside)
    XCTAssertTrue(presses.isEmpty, "a menu button opens its menu, it is not a press")
    if #available(iOS 16.0, *) {
      entries[1].performWithSender(nil, target: nil)
      XCTAssertEqual(presses.map(\.index), [2])
      XCTAssertEqual(presses.map(\.menuIndex), [1])
    }

    // An empty menu clears it, a button that is not there is ignored, and
    // the same symbols keep the same buttons.
    DuoGlassCapsuleRegistry.shared.setMenu(id: id, buttonIndex: 2, titles: [], symbols: [])
    DuoGlassCapsuleRegistry.shared.setMenu(id: id, buttonIndex: 7, titles: ["x"], symbols: [])
    XCTAssertNil(buttons()[2].menu)
    XCTAssertFalse(buttons()[2].showsMenuAsPrimaryAction)
    let kept = buttons()
    DuoGlassCapsuleRegistry.shared.apply(
      id: id, symbols: ["bookmark", "tag", "ellipsis"], titles: [], selectedIndex: -1,
      tint: 0, symbolPointSize: 17, isDark: false)
    XCTAssertEqual(buttons(), kept)
    XCTAssertEqual(buttons().map(\.isSelected), [false, false, false])
    // With no title the label falls back to the one iOS derives from the symbol.
    XCTAssertNotEqual(buttons()[0].accessibilityLabel, "Save for later")
    XCTAssertEqual(buttons()[0].tintColor, .label)
    XCTAssertEqual(capsule.view().overrideUserInterfaceStyle, .light)

    // New symbols rebuild the column; an unknown id reaches nothing.
    DuoGlassCapsuleRegistry.shared.apply(
      id: id, symbols: ["flag"], titles: ["Flag"], selectedIndex: 0, tint: 0,
      symbolPointSize: 22, isDark: false)
    DuoGlassCapsuleRegistry.shared.apply(
      id: id + 1, symbols: ["a", "b"], titles: [], selectedIndex: 0, tint: 0,
      symbolPointSize: 17, isDark: false)
    XCTAssertEqual(buttons().count, 1)
    XCTAssertEqual(buttons()[0].accessibilityLabel, "Flag")
  }

  func testAGlassSurfaceTakesItsShape() {
    let id: Int64 = 9002
    let surface = DuoGlassSurfaceView(frame: CGRect(x: 0, y: 0, width: 200, height: 52), viewId: id)

    DuoGlassSurfaceRegistry.shared.apply(id: id, cornerRadius: 14, tint: 0, isDark: true)
    XCTAssertEqual(surface.view().layer.cornerRadius, 14)
    XCTAssertEqual(surface.view().overrideUserInterfaceStyle, .dark)

    DuoGlassSurfaceRegistry.shared.apply(id: id, cornerRadius: 0, tint: 0x8011_2233, isDark: false)
    DuoGlassSurfaceRegistry.shared.apply(id: id + 1, cornerRadius: 30, tint: 0, isDark: true)
    XCTAssertEqual(surface.view().layer.cornerRadius, 0)
    XCTAssertEqual(surface.view().overrideUserInterfaceStyle, .light)
    XCTAssertNotNil((surface.view() as? UIVisualEffectView)?.effect)
  }
}
