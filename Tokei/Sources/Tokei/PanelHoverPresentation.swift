import AppKit

enum PanelHoverSettings {
    static let defaultsKey = "showsPanelOnHover"
    static let didChangeNotification = Notification.Name("tokei.showsPanelOnHoverDidChange")

    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }
}

/// 悬停显示状态面板的几何判定与延时常量（参考 Status Trio）。
struct PanelHoverPresentation: Equatable {
    static let showDelay: TimeInterval = 0.32
    static let hideDelay: TimeInterval = 0.28
    static let bridgeInset: CGFloat = 10

    let statusItemFrames: [NSRect]
    var panelFrames: [NSRect] = []

    init(statusItemFrames: [NSRect], panelFrames: [NSRect] = []) {
        self.statusItemFrames = statusItemFrames
        self.panelFrames = panelFrames
    }

    func containsStatusItem(_ point: NSPoint) -> Bool {
        statusItemFrames.contains { Self.containsInclusive($0, point) }
    }

    func containsPanel(_ point: NSPoint) -> Bool {
        panelFrames.contains { Self.containsInclusive($0, point) }
    }

    func isWithinHoverArea(_ point: NSPoint) -> Bool {
        if containsStatusItem(point) || containsPanel(point) {
            return true
        }
        if statusItemFrames.contains(where: {
            Self.containsInclusive($0.insetBy(dx: -Self.bridgeInset, dy: -Self.bridgeInset), point)
        }) {
            return true
        }
        if panelFrames.contains(where: {
            Self.containsInclusive($0.insetBy(dx: -Self.bridgeInset, dy: -Self.bridgeInset), point)
        }) {
            return true
        }
        for statusRect in statusItemFrames {
            for panelRect in panelFrames {
                let corridorMinX = max(min(statusRect.minX, panelRect.minX), statusRect.minX - Self.bridgeInset)
                let corridorMaxX = min(max(statusRect.maxX, panelRect.maxX), statusRect.maxX + Self.bridgeInset)
                let corridorMinY = min(statusRect.minY, panelRect.maxY)
                let corridorMaxY = max(statusRect.minY, panelRect.maxY)
                if corridorMaxX >= corridorMinX && corridorMaxY >= corridorMinY {
                    let corridor = NSRect(
                        x: corridorMinX,
                        y: corridorMinY,
                        width: corridorMaxX - corridorMinX,
                        height: corridorMaxY - corridorMinY
                    )
                    if Self.containsInclusive(corridor, point) {
                        return true
                    }
                }
            }
        }
        return false
    }

    static func containsInclusive(_ rect: NSRect, _ point: NSPoint) -> Bool {
        point.x >= rect.minX && point.x <= rect.maxX
            && point.y >= rect.minY && point.y <= rect.maxY
    }
}

struct PanelHoverIntent: Equatable {
    enum Transition: Equatable {
        case show
        case hide
    }

    private(set) var pending: Transition?
    private var token = 0

    mutating func begin(_ transition: Transition) -> Int {
        token &+= 1
        pending = transition
        return token
    }

    mutating func cancel() {
        guard pending != nil else { return }
        token &+= 1
        pending = nil
    }

    mutating func consume(_ expectedToken: Int) -> Transition? {
        guard token == expectedToken, let current = pending else { return nil }
        pending = nil
        return current
    }
}
