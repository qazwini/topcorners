// TopCorners — makes the area below the menu bar look like a screen with
// four rounded corners, by drawing black "caps" in the two top corners just
// under the menu bar, and (optionally) painting the menu bar black.

import AppKit
import ServiceManagement

// MARK: - Settings

enum CornerStyle: String { case continuous, circular }

final class Settings {
    static let shared = Settings()
    private let d = UserDefaults.standard

    var enabled: Bool {
        get { d.object(forKey: "enabled") as? Bool ?? true }
        set { d.set(newValue, forKey: "enabled") }
    }
    var blackMenuBar: Bool {
        get { d.object(forKey: "blackMenuBar") as? Bool ?? true }
        set { d.set(newValue, forKey: "blackMenuBar") }
    }
    var radius: CGFloat {
        get { CGFloat(d.object(forKey: "radius") as? Double ?? 32) }
        set { d.set(Double(newValue), forKey: "radius") }
    }
    var style: CornerStyle {
        get { CornerStyle(rawValue: d.string(forKey: "style") ?? "") ?? .continuous }
        set { d.set(newValue.rawValue, forKey: "style") }
    }
}

// MARK: - Drawing

/// Draws one black corner cap. The view is flipped (origin top-left).
/// `mirrored` draws the top-right cap instead of the top-left one.
final class CornerView: NSView {
    var mirrored = false
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)
        let r = Settings.shared.radius
        guard r > 0 else { return }

        if mirrored {
            ctx.translateBy(x: bounds.width, y: 0)
            ctx.scaleBy(x: -1, y: 1)
        }

        let p = CGMutablePath()
        switch Settings.shared.style {
        case .circular:
            p.move(to: .zero)
            p.addLine(to: CGPoint(x: r, y: 0))
            p.addArc(center: CGPoint(x: r, y: r), radius: r,
                     startAngle: -.pi / 2, endAngle: .pi, clockwise: true)
            p.closeSubpath()
        case .continuous:
            // Apple-style continuous ("squircle") corner, top-left quadrant.
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * r, y: y * r) }
            p.move(to: .zero)
            p.addLine(to: pt(1.52866483, 0))
            p.addCurve(to: pt(0.63149399, 0.07491100),
                       control1: pt(1.08849323, 0), control2: pt(0.86840689, 0))
            p.addCurve(to: pt(0.07491100, 0.63149399),
                       control1: pt(0.37282392, 0.16905470), control2: pt(0.16905470, 0.37282392))
            p.addCurve(to: pt(0, 1.52866483),
                       control1: pt(0, 0.86840689), control2: pt(0, 1.08849323))
            p.closeSubpath()
        }
        ctx.addPath(p)
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fillPath()
    }
}

final class SolidView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()
    }
}

// MARK: - Full-screen detection
// There's no public API for "is this display showing a full-screen app's Space",
// so read the Space type from SkyLight (read-only; type 4 = full-screen).
// If the symbols ever disappear, this returns false and the app does nothing.

enum Spaces {
    private typealias ConnFn = @convention(c) () -> Int32
    private typealias CurrentSpaceFn = @convention(c) (Int32, CFString) -> UInt64
    private typealias SpaceTypeFn = @convention(c) (Int32, UInt64) -> Int32

    private static let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW)
    private static func sym<T>(_ name: String, _ t: T.Type) -> T? {
        dlsym(handle, name).map { unsafeBitCast($0, to: t) }
    }
    private static let conn: Int32? = sym("SLSMainConnectionID", ConnFn.self)?()
    private static let currentSpace = sym("SLSManagedDisplayGetCurrentSpace", CurrentSpaceFn.self)
    private static let spaceType = sym("SLSSpaceGetType", SpaceTypeFn.self)

    static func isFullScreen(_ display: CGDirectDisplayID) -> Bool {
        guard let conn, let currentSpace, let spaceType,
              let uuid = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue(),
              let uuidString = CFUUIDCreateString(nil, uuid) else { return false }
        return spaceType(conn, currentSpace(conn, uuidString)) == 4
    }
}

// MARK: - Overlay windows

/// A window AppKit won't push out from under the menu bar.
final class OverlayWindow: NSWindow {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

func makeOverlayWindow(level: NSWindow.Level) -> NSWindow {
    let w = OverlayWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
    w.isOpaque = false
    w.backgroundColor = .clear
    w.hasShadow = false
    w.ignoresMouseEvents = true
    w.level = level
    w.isReleasedWhenClosed = false
    // Show on every Space, including full-screen apps' Spaces.
    w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    w.animationBehavior = .none
    return w
}

final class OverlayController {
    // Just below the menu bar: above every app window and the Dock,
    // but below the menu bar itself and any menus / popovers.
    private let level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) - 1)

    private lazy var leftWin = makeOverlayWindow(level: level)
    private lazy var rightWin = makeOverlayWindow(level: level)
    private lazy var barWin = makeOverlayWindow(level: level)
    private let leftView = CornerView()
    private let rightView: CornerView = { let v = CornerView(); v.mirrored = true; return v }()

    init() {
        leftWin.contentView = leftView
        rightWin.contentView = rightView
        barWin.contentView = SolidView()

        let nc = NotificationCenter.default
        nc.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                       object: nil, queue: .main) { [weak self] _ in self?.update() }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil, queue: .main) { [weak self] _ in self?.update() }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil, queue: .main) { [weak self] _ in self?.update() }
        // Poll as a safety net (e.g. an app entering or leaving full screen).
        Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in self?.update() }
    }

    /// The built-in display only. With just an external monitor, there's none.
    private var builtInScreen: (NSScreen, CGDirectDisplayID)? {
        for s in NSScreen.screens {
            if let id = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
               CGDisplayIsBuiltin(id) != 0 {
                return (s, id)
            }
        }
        return nil
    }

    /// Bounds (global, top-left origin) of ordinary app windows on screen right now.
    /// Bounds are readable without Screen Recording permission.
    private func appWindowBounds() -> [CGRect] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                    kCGNullWindowID) as? [[String: Any]]
        else { return [] }
        let me = ProcessInfo.processInfo.processIdentifier
        return list.compactMap { w in
            guard (w[kCGWindowLayer as String] as? Int) == 0,
                  (w[kCGWindowOwnerPID as String] as? Int32) != me,
                  (w[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let b = w[kCGWindowBounds as String] as? NSDictionary,
                  let r = CGRect(dictionaryRepresentation: b)
            else { return nil }
            return r
        }
    }

    func update() {
        let s = Settings.shared
        guard s.enabled, let (screen, displayID) = builtInScreen,
              Spaces.isFullScreen(displayID) else { hideAll(); return }

        // In a full-screen Space the app's content starts below the notch / menu
        // bar area. Find where: the top of the full-width app window(s) on this display.
        let cg = CGDisplayBounds(displayID)
        let appTops = appWindowBounds()
            .filter { abs($0.width - cg.width) <= 2 && cg.intersects($0) }
            .map { $0.minY - cg.minY }
        // Content reaching the very top already has the real rounded corners.
        guard let inset = appTops.min(), inset >= 1 else { hideAll(); return }

        let f = screen.frame
        let r = s.radius
        let side = ceil(r * 1.6) + 1
        let top = f.maxY - inset

        show(leftWin, true, NSRect(x: f.minX, y: top - side, width: side, height: side))
        show(rightWin, true, NSRect(x: f.maxX - side, y: top - side, width: side, height: side))
        if r != lastRadius { lastRadius = r; redraw() }

        show(barWin, s.blackMenuBar, NSRect(x: f.minX, y: top, width: f.width, height: inset))
    }

    private func show(_ w: NSWindow, _ visible: Bool, _ frame: NSRect) {
        guard visible else { if w.isVisible { w.orderOut(nil) }; return }
        if w.frame != frame { w.setFrame(frame, display: true) }
        if !w.isVisible { w.orderFrontRegardless() }
    }

    private var lastRadius: CGFloat = -1

    func redraw() {
        leftView.needsDisplay = true
        rightView.needsDisplay = true
    }

    private func hideAll() {
        [leftWin, rightWin, barWin].forEach { $0.orderOut(nil) }
    }
}

// MARK: - Settings window (no menu bar icon)
// Open the app again (double-click it, Spotlight, or `open TopCorners.app`)
// while it's running to bring up this window.

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var overlay: OverlayController!
    private var window: NSWindow?
    private var radiusLabel: NSTextField!
    private var loginBox: NSButton!

    func applicationDidFinishLaunching(_ n: Notification) {
        overlay = OverlayController()
        overlay.update()
        // First ever launch: show the settings so it's clear the app is running.
        if !UserDefaults.standard.bool(forKey: "launchedBefore") {
            UserDefaults.standard.set(true, forKey: "launchedBefore")
            showSettings()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return false
    }

    private func showSettings() {
        if window == nil { window = makeWindow() }
        loginBox.state = SMAppService.mainApp.status == .enabled ? .on : .off
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let s = Settings.shared
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 10),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "TopCorners"
        w.isReleasedWhenClosed = false
        w.delegate = self

        let enabled = NSButton(checkboxWithTitle: "Rounded top corners", target: self,
                               action: #selector(toggleEnabled(_:)))
        enabled.state = s.enabled ? .on : .off
        let bar = NSButton(checkboxWithTitle: "Black menu bar", target: self,
                           action: #selector(toggleBar(_:)))
        bar.state = s.blackMenuBar ? .on : .off

        let slider = NSSlider(value: Double(s.radius), minValue: 0, maxValue: 60,
                              target: self, action: #selector(radiusChanged(_:)))
        slider.isContinuous = true
        slider.widthAnchor.constraint(equalToConstant: 180).isActive = true
        radiusLabel = NSTextField(labelWithString: "")
        radiusLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        radiusLabel.widthAnchor.constraint(equalToConstant: 36).isActive = true
        updateRadiusLabel()
        let radiusRow = NSStackView(views: [NSTextField(labelWithString: "Radius"), slider, radiusLabel])

        let shape = NSPopUpButton(frame: .zero, pullsDown: false)
        shape.addItems(withTitles: ["Continuous (squircle)", "Circular"])
        shape.selectItem(at: s.style == .continuous ? 0 : 1)
        shape.target = self
        shape.action = #selector(shapeChanged(_:))
        let shapeRow = NSStackView(views: [NSTextField(labelWithString: "Shape"), shape])

        loginBox = NSButton(checkboxWithTitle: "Launch at login", target: self,
                            action: #selector(toggleLogin(_:)))

        let hint = NSTextField(wrappingLabelWithString:
            "Close this window and TopCorners keeps running. Open the app again to get back here.")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.preferredMaxLayoutWidth = 300

        let quit = NSButton(title: "Quit TopCorners", target: NSApp,
                            action: #selector(NSApplication.terminate(_:)))

        let stack = NSStackView(views: [enabled, bar, radiusRow, shapeRow, loginBox, hint, quit])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        stack.setCustomSpacing(18, after: loginBox)
        w.contentView = stack
        return w
    }

    private func updateRadiusLabel() {
        radiusLabel.stringValue = String(format: "%.1f", Settings.shared.radius)
    }

    @objc private func radiusChanged(_ sender: NSSlider) {
        // Snap to half points.
        Settings.shared.radius = (CGFloat(sender.doubleValue) * 2).rounded() / 2
        updateRadiusLabel()
        overlay.update()
    }

    @objc private func toggleEnabled(_ b: NSButton) { Settings.shared.enabled = b.state == .on; overlay.update() }
    @objc private func toggleBar(_ b: NSButton) { Settings.shared.blackMenuBar = b.state == .on; overlay.update() }
    @objc private func shapeChanged(_ p: NSPopUpButton) {
        Settings.shared.style = p.indexOfSelectedItem == 0 ? .continuous : .circular
        overlay.redraw()
    }

    @objc private func toggleLogin(_ b: NSButton) {
        do {
            if b.state == .on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch {
            let a = NSAlert()
            a.messageText = "Couldn't change the login item"
            a.informativeText = error.localizedDescription
            a.runModal()
        }
        b.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
