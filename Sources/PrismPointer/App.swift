import AppKit
import SwiftUI
import Darwin

@main
enum PrismPointer {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--write-iconset" {
            do { try AppIcon.writeSet(to: URL(fileURLWithPath: CommandLine.arguments[2])) }
            catch { print("Icon export failed. \(error.localizedDescription)"); exit(1) }
            return
        }
        if CommandLine.arguments.contains("--self-test") {
            runChecks()
            return
        }
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate {
    private let prefs = Preferences()
    private let overlay = Overlay()
    private let popover = NSPopover()
    private var exits: [DispatchSourceSignal] = []
    private var item: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item = status
        status.button?.target = self
        status.button?.action = #selector(togglePopover(_:))
        status.button?.toolTip = "PrismPointer"
        status.button?.image = AppIcon.status
        status.button?.setAccessibilityLabel("PrismPointer")

        popover.behavior = .transient
        popover.animates = false
        let controls = Controls(prefs: prefs) { [weak self] size in
            guard let self, size.width > 0, size.height > 0 else { return }
            if self.popover.contentSize != size { self.popover.contentSize = size }
        }
        popover.contentViewController = NSHostingController(rootView: controls)
        let bar = NSMenu()
        let edit = NSMenu(title: "Edit")
        let editItem = NSMenuItem()
        bar.addItem(editItem)
        editItem.submenu = edit
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        NSApplication.shared.mainMenu = bar
        if CommandLine.arguments.contains("--safe-mode") { prefs.style.enabled = false }
        prefs.onChange = { [weak self] style in self?.overlay.apply(style) }
        for sig in [SIGTERM, SIGINT, SIGHUP] {
            signal(sig, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            source.setEventHandler { NSApplication.shared.terminate(nil) }
            source.resume()
            exits.append(source)
        }
        overlay.apply(prefs.style)
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self, selector: #selector(resume(_:)), name: name, object: nil)
        }
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            center.addObserver(self, selector: #selector(suspend(_:)), name: name, object: nil)
        }
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        if item != nil { overlay.rebuild() }
    }

    @objc private func resume(_ note: Notification) { overlay.rebuild() }
    @objc private func suspend(_ note: Notification) { overlay.stop() }

    @objc private func togglePopover(_ button: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            prefs.refreshLogin()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        overlay.stop()
        if let item { NSStatusBar.system.removeStatusItem(item) }
    }
}
