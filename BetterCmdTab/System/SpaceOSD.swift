import AppKit

/// Brief on-screen badge with the number of the Space just switched to, shown
/// after an instant Space switch. Adapted from InstantSpaceSwitcher's
/// `OSDWindow` (MIT, Copyright (c) 2026 jurplel).
@MainActor
final class SpaceOSD {
    static let shared = SpaceOSD()

    /// How long the badge stays fully visible before fading out.
    private let visibleDuration: TimeInterval = 0.2
    private let fadeDuration: TimeInterval = 0.2
    private let size: CGFloat = 140

    private var window: NSWindow?
    private var label: NSTextField?
    private var hideWorkItem: DispatchWorkItem?

    private init() {}

    /// Shows `number` (1-based Space index) centred on the screen with the
    /// display identified by `displayUUID`, or the screen under the pointer.
    func show(number: Int, displayUUID: String?) {
        guard Preferences.shared.showSpaceOSD else { return }
        if window == nil { createWindow() }
        guard let window, let label else { return }

        label.stringValue = "\(number)"
        let screen = Self.screen(forDisplayUUID: displayUUID) ?? Self.screenUnderMouse()
        if let frame = screen?.visibleFrame {
            window.setFrameOrigin(NSPoint(x: frame.midX - size / 2, y: frame.midY - size / 2))
        }

        hideWorkItem?.cancel()
        window.alphaValue = 1
        window.orderFrontRegardless()

        let work = DispatchWorkItem { [weak self] in self?.fadeOut() }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + visibleDuration, execute: work)
    }

    private func fadeOut() {
        guard let window else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = fadeDuration
            window.animator().alphaValue = 0
        }
    }

    private func createWindow() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: size, height: size),
            styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .statusBar
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true
        window.hidesOnDeactivate = false

        let background = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: size, height: size))
        background.material = .hudWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 18
        background.layer?.masksToBounds = true

        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: 48, weight: .medium)
        label.textColor = .labelColor
        label.alignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(label)
        window.contentView = background
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: background.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: background.centerYAnchor),
        ])

        self.window = window
        self.label = label
    }

    private static func screenUnderMouse() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
    }

    private static func screen(forDisplayUUID uuid: String?) -> NSScreen? {
        guard let uuid else { return nil }
        return NSScreen.screens.first { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
                  let cfUUID = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue() else { return false }
            guard let string = CFUUIDCreateString(nil, cfUUID) as String? else { return false }
            return string.caseInsensitiveCompare(uuid) == .orderedSame
        }
    }
}
