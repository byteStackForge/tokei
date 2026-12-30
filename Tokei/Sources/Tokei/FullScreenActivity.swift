import AppKit
import CoreGraphics

struct FullScreenWindowInfo: Equatable {
    var ownerPID: pid_t
    var ownerName: String?
    var layer: Int
    var alpha: Double
    var bounds: CGRect
}

enum FullScreenActivity {
    private static let ignoredOwnerNames: Set<String> = [
        "Window Server", "Dock", "Control Center", "Notification Center",
    ]

    private static let boundsTolerance: CGFloat = 2

    static func isActive(
        windows: [FullScreenWindowInfo],
        displayBounds: [CGRect],
        ownPID: pid_t,
        frontmostPID: pid_t? = nil
    ) -> Bool {
        guard !displayBounds.isEmpty else { return false }
        return windows.contains { window in
            window.layer == 0
                && window.ownerPID != ownPID
                && (frontmostPID.map { window.ownerPID == $0 } ?? true)
                && !(window.ownerName.map { ignoredOwnerNames.contains($0) } ?? false)
                && window.alpha > 0.01
                && displayBounds.contains { covers(window.bounds, $0) }
        }
    }

    private static func covers(_ window: CGRect, _ display: CGRect) -> Bool {
        abs(window.minX - display.minX) <= boundsTolerance
            && abs(window.minY - display.minY) <= boundsTolerance
            && abs(window.width - display.width) <= boundsTolerance
            && abs(window.height - display.height) <= boundsTolerance
    }

    static func isActive() -> Bool {
        let rawWindows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] ?? []
        return isActive(
            windows: rawWindows.compactMap(windowInfo(from:)),
            displayBounds: activeDisplayBounds(),
            ownPID: ProcessInfo.processInfo.processIdentifier,
            frontmostPID: NSWorkspace.shared.frontmostApplication?.processIdentifier
        )
    }

    private static func windowInfo(from raw: [String: Any]) -> FullScreenWindowInfo? {
        guard
            let layer = (raw[kCGWindowLayer as String] as? NSNumber)?.intValue,
            let ownerPID = (raw[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
            let bounds = rect(from: raw[kCGWindowBounds as String])
        else { return nil }
        return FullScreenWindowInfo(
            ownerPID: ownerPID,
            ownerName: raw[kCGWindowOwnerName as String] as? String,
            layer: layer,
            alpha: (raw[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1,
            bounds: bounds
        )
    }

    private static func rect(from value: Any?) -> CGRect? {
        if let rect = value as? CGRect { return rect }
        guard let dictionary = value as? [String: Any] else { return nil }
        return CGRect(dictionaryRepresentation: dictionary as CFDictionary)
    }

    private static func activeDisplayBounds() -> [CGRect] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else {
            return []
        }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else {
            return []
        }
        return displays.prefix(Int(count)).map(CGDisplayBounds)
    }
}

@MainActor
final class FullScreenActivityMonitor {
    struct Timing {
        let schedule: (TimeInterval, @escaping @MainActor () -> Void) -> Void

        static func live() -> Timing {
            Timing(schedule: { delay, action in
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    Task { @MainActor in action() }
                }
            })
        }
    }

    private struct Registration {
        let center: NotificationCenter
        let token: NSObjectProtocol
    }

    private let probe: @MainActor () -> Bool
    private let workspaceNotificationCenter: NotificationCenter
    private let defaultNotificationCenter: NotificationCenter
    private let reevaluationDelay: TimeInterval
    private let timing: Timing

    private var registrations: [Registration] = []
    private var isReevaluationScheduled = false

    private(set) var isFullScreenActive = false
    var onExitFullScreen: (() -> Void)?

    init(
        probe: @escaping @MainActor () -> Bool = { FullScreenActivity.isActive() },
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        defaultNotificationCenter: NotificationCenter = .default,
        reevaluationDelay: TimeInterval = 0.6,
        timing: Timing = .live()
    ) {
        self.probe = probe
        self.workspaceNotificationCenter = workspaceNotificationCenter
        self.defaultNotificationCenter = defaultNotificationCenter
        self.reevaluationDelay = reevaluationDelay
        self.timing = timing
    }

    func start() {
        guard registrations.isEmpty else { return }
        let items: [(NotificationCenter, Notification.Name)] = [
            (workspaceNotificationCenter, NSWorkspace.activeSpaceDidChangeNotification),
            (workspaceNotificationCenter, NSWorkspace.didActivateApplicationNotification),
            (defaultNotificationCenter, NSApplication.didChangeScreenParametersNotification),
        ]
        registrations = items.map { center, name in
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.scheduleReevaluation()
                }
            }
            return Registration(center: center, token: token)
        }
        isFullScreenActive = probe()
    }

    func stop() {
        for registration in registrations {
            registration.center.removeObserver(registration.token)
        }
        registrations.removeAll()
        isReevaluationScheduled = false
    }

    private func scheduleReevaluation() {
        guard !isReevaluationScheduled else { return }
        isReevaluationScheduled = true
        timing.schedule(reevaluationDelay) { [weak self] in
            guard let self else { return }
            self.isReevaluationScheduled = false
            self.reevaluate()
        }
    }

    func reevaluate() {
        let next = probe()
        guard next != isFullScreenActive else { return }
        let wasFullScreen = isFullScreenActive
        isFullScreenActive = next
        if wasFullScreen && !next {
            onExitFullScreen?()
        }
    }
}
