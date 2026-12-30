import AppKit
import Foundation

struct DisplaySpaceState: Equatable, Sendable {
    let spaceID: UInt64
    let isAnimating: Bool
}

struct SpaceTransitionSnapshot: Equatable, Sendable {
    let displays: [String: DisplaySpaceState]
    let dockWindowCount: Int?

    init(
        displays: [String: DisplaySpaceState] = [:],
        dockWindowCount: Int? = nil
    ) {
        self.displays = displays
        self.dockWindowCount = dockWindowCount
    }
}

protocol SpaceAnimationAccessing: AnyObject {
    var isAvailable: Bool { get }
    func refreshDisplays()
    func readSnapshot() -> SpaceTransitionSnapshot
}

final class SkyLightSpaceAnimationAccess: SpaceAnimationAccessing {
    private typealias MainConnectionIDFunction = @convention(c) () -> Int32
    private typealias CopyManagedDisplaySpacesFunction = @convention(c) (Int32) -> Unmanaged<CFArray>?
    private typealias ManagedDisplayIsAnimatingFunction = @convention(c) (Int32, CFString) -> Bool
    private typealias ManagedDisplayCurrentSpaceFunction = @convention(c) (Int32, CFString) -> UInt64
    private typealias WindowOwnerFunction = @convention(c) (Int32, UInt32, UnsafeMutablePointer<Int32>) -> Int32
    private typealias WindowCountFunction = @convention(c) (Int32, Int32, UnsafeMutablePointer<Int32>) -> Int32

    private static let frameworkPath =
        "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"

    private let handle: UnsafeMutableRawPointer?
    private let mainConnectionID: MainConnectionIDFunction?
    private let copyManagedDisplaySpaces: CopyManagedDisplaySpacesFunction?
    private let managedDisplayIsAnimating: ManagedDisplayIsAnimatingFunction?
    private let managedDisplayCurrentSpace: ManagedDisplayCurrentSpaceFunction?
    private let getWindowOwner: WindowOwnerFunction?
    private let getWindowCount: WindowCountFunction?

    private var cachedConnectionID: Int32 = 0
    private var cachedDisplays: [(id: String, cfID: CFString)] = []
    private var cachedDockPID: pid_t = 0
    private var cachedDockConnectionID: Int32 = 0

    var isAvailable: Bool {
        handle != nil
            && mainConnectionID != nil
            && (
                (copyManagedDisplaySpaces != nil && managedDisplayIsAnimating != nil)
                    || (getWindowOwner != nil && getWindowCount != nil)
            )
    }

    init(osVersion: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) {
        guard osVersion.majorVersion >= 13,
              let handle = dlopen(Self.frameworkPath, RTLD_NOW | RTLD_LOCAL) else {
            self.handle = nil
            self.mainConnectionID = nil
            self.copyManagedDisplaySpaces = nil
            self.managedDisplayIsAnimating = nil
            self.managedDisplayCurrentSpace = nil
            self.getWindowOwner = nil
            self.getWindowCount = nil
            return
        }
        self.handle = handle
        self.mainConnectionID = Self.resolve(handle, "SLSMainConnectionID")
        self.copyManagedDisplaySpaces = Self.resolve(handle, "SLSCopyManagedDisplaySpaces")
        self.managedDisplayIsAnimating = Self.resolve(handle, "SLSManagedDisplayIsAnimating")
        self.managedDisplayCurrentSpace = Self.resolve(handle, "SLSManagedDisplayGetCurrentSpace")
        self.getWindowOwner = Self.resolve(handle, "SLSGetWindowOwner")
        self.getWindowCount = Self.resolve(handle, "SLSGetWindowCount")
    }

    deinit {
        if let handle { dlclose(handle) }
    }

    func refreshDisplays() {
        guard isAvailable, let mainConnectionID else {
            cachedConnectionID = 0
            cachedDisplays = []
            cachedDockPID = 0
            cachedDockConnectionID = 0
            return
        }
        let cid = mainConnectionID()
        guard cid != 0 else {
            cachedConnectionID = 0
            cachedDisplays = []
            cachedDockPID = 0
            cachedDockConnectionID = 0
            return
        }
        cachedConnectionID = cid
        if let copyManagedDisplaySpaces,
           let rawArray = copyManagedDisplaySpaces(cid)?.takeRetainedValue() as? [[String: Any]] {
            cachedDisplays = rawArray.compactMap { entry in
                guard let identifier = entry["Display Identifier"] as? String,
                      !identifier.isEmpty else {
                    return nil
                }
                return (id: identifier, cfID: identifier as CFString)
            }
        } else {
            cachedDisplays = []
        }
        refreshDockConnectionIfNeeded(mainConnectionID: cid)
    }

    func readSnapshot() -> SpaceTransitionSnapshot {
        guard isAvailable else { return SpaceTransitionSnapshot() }
        if cachedConnectionID == 0 {
            refreshDisplays()
        }
        guard cachedConnectionID != 0 else { return SpaceTransitionSnapshot() }

        var states: [String: DisplaySpaceState] = [:]
        if let managedDisplayIsAnimating, !cachedDisplays.isEmpty {
            states.reserveCapacity(cachedDisplays.count)
            for display in cachedDisplays {
                let animating = managedDisplayIsAnimating(cachedConnectionID, display.cfID)
                let spaceID = managedDisplayCurrentSpace?(cachedConnectionID, display.cfID) ?? 0
                states[display.id] = DisplaySpaceState(spaceID: spaceID, isAnimating: animating)
            }
        }

        let dockWindowCount = readDockWindowCount(mainConnectionID: cachedConnectionID)
        return SpaceTransitionSnapshot(displays: states, dockWindowCount: dockWindowCount)
    }

    private func refreshDockConnectionIfNeeded(mainConnectionID cid: Int32) {
        guard let getWindowOwner, let getWindowCount else {
            cachedDockPID = 0
            cachedDockConnectionID = 0
            return
        }
        let dockPID = NSRunningApplication
            .runningApplications(withBundleIdentifier: "com.apple.dock")
            .first?
            .processIdentifier ?? 0
        guard dockPID != 0 else {
            cachedDockPID = 0
            cachedDockConnectionID = 0
            return
        }
        if cachedDockPID == dockPID, cachedDockConnectionID != 0 {
            var probeCount: Int32 = 0
            if getWindowCount(cid, cachedDockConnectionID, &probeCount) == 0 {
                return
            }
        }
        cachedDockPID = dockPID
        cachedDockConnectionID = 0
        guard let rawList = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] else {
            return
        }
        for entry in rawList {
            guard let ownerPID = entry[kCGWindowOwnerPID as String] as? pid_t,
                  ownerPID == dockPID,
                  let windowID = entry[kCGWindowNumber as String] as? UInt32,
                  windowID != 0 else {
                continue
            }
            var resolvedCID: Int32 = 0
            if getWindowOwner(cid, windowID, &resolvedCID) == 0, resolvedCID != 0 {
                cachedDockConnectionID = resolvedCID
                return
            }
        }
    }

    private func readDockWindowCount(mainConnectionID cid: Int32) -> Int? {
        guard let getWindowCount else { return nil }
        if cachedDockConnectionID == 0 {
            refreshDockConnectionIfNeeded(mainConnectionID: cid)
        }
        guard cachedDockConnectionID != 0 else { return nil }
        var count: Int32 = 0
        if getWindowCount(cid, cachedDockConnectionID, &count) == 0 {
            return Int(count)
        }
        cachedDockConnectionID = 0
        refreshDockConnectionIfNeeded(mainConnectionID: cid)
        guard cachedDockConnectionID != 0,
              getWindowCount(cid, cachedDockConnectionID, &count) == 0 else {
            return nil
        }
        return Int(count)
    }

    private static func resolve<T>(_ handle: UnsafeMutableRawPointer, _ name: String) -> T? {
        guard let symbol = dlsym(handle, name) else { return nil }
        return unsafeBitCast(symbol, to: T.self)
    }
}

@MainActor
protocol SpaceTransitionMonitoring: AnyObject {
    func start(onTransitionBegin: @escaping @MainActor () -> Void)
    func refreshDisplays()
    func stop()
}

@MainActor
final class SpaceTransitionMonitor: SpaceTransitionMonitoring {
    nonisolated static let dockTransitionWindowBurstThreshold = 4

    private let access: any SpaceAnimationAccessing
    private let pollInterval: DispatchTimeInterval
    nonisolated(unsafe) private var timer: DispatchSourceTimer?
    private var baselineStates: [String: DisplaySpaceState] = [:]
    private var baselineDockWindowCount: Int?
    private var onTransitionBegin: (@MainActor () -> Void)?

    var isRunning: Bool { timer != nil }

    init(
        access: any SpaceAnimationAccessing = SkyLightSpaceAnimationAccess(),
        pollInterval: DispatchTimeInterval = .milliseconds(12)
    ) {
        self.access = access
        self.pollInterval = pollInterval
    }

    deinit {
        timer?.cancel()
    }

    func start(onTransitionBegin: @escaping @MainActor () -> Void) {
        stop()
        guard access.isAvailable else { return }
        access.refreshDisplays()
        let initial = access.readSnapshot()
        baselineStates = initial.displays
        baselineDockWindowCount = initial.dockWindowCount
        self.onTransitionBegin = onTransitionBegin

        let source = DispatchSource.makeTimerSource(queue: .main)
        source.schedule(
            deadline: .now() + pollInterval,
            repeating: pollInterval,
            leeway: .milliseconds(2)
        )
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.pollOnce()
            }
        }
        timer = source
        source.resume()
    }

    func refreshDisplays() {
        guard isRunning else { return }
        access.refreshDisplays()
        let latest = access.readSnapshot()
        for (displayID, state) in latest.displays where baselineStates[displayID] == nil {
            baselineStates[displayID] = state
        }
        if baselineDockWindowCount == nil {
            baselineDockWindowCount = latest.dockWindowCount
        }
    }

    func stop() {
        timer?.cancel()
        timer = nil
        onTransitionBegin = nil
        baselineStates.removeAll()
        baselineDockWindowCount = nil
    }

    func pollOnce() {
        guard let callback = onTransitionBegin else { return }
        let current = access.readSnapshot()
        let triggered = Self.didBeginSpaceTransition(
            from: baselineStates,
            to: current.displays,
            baselineDockWindowCount: baselineDockWindowCount,
            currentDockWindowCount: current.dockWindowCount
        )
        baselineStates = current.displays
        if let currentDock = current.dockWindowCount {
            if let baseline = baselineDockWindowCount {
                baselineDockWindowCount = min(baseline, currentDock)
            } else {
                baselineDockWindowCount = currentDock
            }
        }
        guard triggered else { return }
        stop()
        callback()
    }

    nonisolated static func didBeginSpaceTransition(
        from previousStates: [String: DisplaySpaceState],
        to currentStates: [String: DisplaySpaceState],
        baselineDockWindowCount: Int? = nil,
        currentDockWindowCount: Int? = nil
    ) -> Bool {
        if let baselineDockWindowCount,
           let currentDockWindowCount,
           currentDockWindowCount - baselineDockWindowCount >= dockTransitionWindowBurstThreshold {
            return true
        }
        for (displayID, current) in currentStates {
            if let previous = previousStates[displayID] {
                if !previous.isAnimating && current.isAnimating {
                    return true
                }
                if previous.spaceID != 0,
                   current.spaceID != 0,
                   previous.spaceID != current.spaceID {
                    return true
                }
            } else if current.isAnimating {
                return true
            }
        }
        return false
    }
}
