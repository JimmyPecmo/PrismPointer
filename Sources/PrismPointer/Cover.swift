import AppKit
import Darwin
import QuartzCore

// There is no supported background hide API. Resolve these exports from the
// current process only. Never change another app's connection or preferences.
enum BackgroundCursor {
    private typealias Connection = @convention(c) () -> Int32
    private typealias Property = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
    private static let api: (Connection, Property)? = {
        guard let handle = dlopen(nil, RTLD_LAZY),
              let get = dlsym(handle, "CGSMainConnectionID") ?? dlsym(handle, "_CGSDefaultConnection"),
              let set = dlsym(handle, "CGSSetConnectionProperty") else { return nil }
        return (unsafeBitCast(get, to: Connection.self), unsafeBitCast(set, to: Property.self))
    }()
    static var available: Bool { api != nil && CursorVisibility.canVerify }

    static func set(_ on: Bool) -> Bool {
        guard let (connection, property) = api else { return false }
        let id = connection()
        let value: CFBoolean = on ? kCFBooleanTrue : kCFBooleanFalse
        return id != 0 && property(id, id, "SetsCursorInBackground" as CFString, value) == 0
    }
}

// Expose only these operations to the state machine. The self-test uses
// in-memory counters, so running checks never takes over the pointer.
struct CursorOperations {
    var supported: () -> Bool = { BackgroundCursor.available }
    var visible: () -> Bool = { CursorVisibility.visible }
    var configure: (Bool) -> Bool = { BackgroundCursor.set($0) }
    var hide: () -> Bool = { CGDisplayHideCursor(CGMainDisplayID()) == .success }
    var show: () -> Bool = { CGDisplayShowCursor(CGMainDisplayID()) == .success }
    var now: () -> Double = { CACurrentMediaTime() }
}

// One successful hide at most. The background timer only calls the matched
// CoreGraphics show if the main run loop stops delivering replacement frames.
final class CursorCover: @unchecked Sendable {
    private let api: CursorOperations
    init(api: CursorOperations = CursorOperations()) { self.api = api }

    private let lock = NSLock()
    private var owned = false
    private var configured = false
    private var expired = false
    private var lastFrame: Double = 0
    private var timer: DispatchSourceTimer?

    var nativeVisible: Bool { api.visible() }

    var hiding: Bool {
        lock.lock()
        defer { lock.unlock() }
        return owned
    }

    private func showLocked() {
        if owned && api.show() { owned = false }
    }

    func expireIfNeeded() {
        lock.lock()
        defer { lock.unlock() }
        if owned && api.now() - lastFrame > 0.5 {
            showLocked()
            expired = true
        }
    }

    // Called only when a complete drawable cursor is ready at a valid position.
    func acquire() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !expired, api.supported() else { return false }
        let now = api.now()
        lastFrame = now
        if owned {
            if !api.visible() { return true }
            // The Dock can restore the pointer on every pass over its icons.
            // Balance the old hide, then reassert once in this same frame.
            // A verified recovery is a success regardless of frequency.
            showLocked()
            guard !owned else { return false }
        }
        guard api.visible() else { return false }
        if timer == nil {
            let monitor = DispatchSource.makeTimerSource(queue: .global(qos: .userInitiated))
            monitor.schedule(deadline: .now() + .milliseconds(200), repeating: .milliseconds(150))
            monitor.setEventHandler { [weak self] in self?.expireIfNeeded() }
            monitor.resume()
            timer = monitor
        }

        // A system UI handoff can invalidate the flag even though the app
        // still believes it is set. Reconfigure once before rendering outside.
        // Never stack two requests, even if the show call failed.
        for attempt in 0...1 {
            if attempt == 1 {
                guard !owned, api.visible() else { return false }
                if configured { _ = api.configure(false) }
                configured = false
            }
            if !configured {
                configured = api.configure(true)
                guard configured else { return false }
            }
            guard api.hide() else { continue }
            owned = true
            if !api.visible() { return true }
            showLocked()
        }
        return false
    }

    func releaseCursor() {
        lock.lock()
        defer { lock.unlock() }
        showLocked()
        if !owned {
            if configured { _ = api.configure(false) }
            configured = false
            timer?.cancel()
            timer = nil
            expired = false
        }
    }
}
