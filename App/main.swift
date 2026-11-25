// MiniMode — a menu bar switch that turns a MacBook into an always-on home server.
//
// Click the icon        → toggle MiniMode on/off
// Two-finger click      → status and options
//
// All power changes go through the bundled `minimode` CLI (Contents/Resources/minimode),
// so the app and the terminal command always behave the same way.
import AppKit
import IOKit.ps
import ServiceManagement

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    let defaults = UserDefaults.standard
    var lastOnAC: Bool? = nil
    var onCached = false
    var lastDisplayOff = Date.distantPast

    var cli: String {
        if let p = Bundle.main.path(forResource: "minimode", ofType: nil) { return p }
        return "/usr/local/bin/minimode"
    }

    var autoOffWhenUnplugged: Bool {
        get { defaults.object(forKey: "autoOffWhenUnplugged") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "autoOffWhenUnplugged") }
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        menu.delegate = self
        item.button?.target = self
        item.button?.action = #selector(statusClicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        refresh()
        lastOnAC = onAC()

        // react to plugging in / unplugging
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        if let src = IOPSNotificationCreateRunLoopSource({ ctx in
            let me = Unmanaged<App>.fromOpaque(ctx!).takeUnretainedValue()
            DispatchQueue.main.async { me.powerChanged() }
        }, ctx)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), src, .defaultMode)
        }
        // pick up changes made from the terminal
        Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in self?.refresh() }
        // with sleep disabled, closing the lid leaves the screen on — turn it off ourselves
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.checkLid() }

        if !defaults.bool(forKey: "didFirstRun") {
            defaults.set(true, forKey: "didFirstRun")
            firstRun()
        }
    }

    // MARK: - State

    func isOn() -> Bool { run("/usr/bin/pmset", ["-g"]).range(of: #"SleepDisabled\s+1"#, options: .regularExpression) != nil }
    func onAC() -> Bool { run("/usr/bin/pmset", ["-g", "batt"]).contains("AC Power") }
    func batteryText() -> String {
        let out = run("/usr/bin/pmset", ["-g", "batt"])
        let pct = out.range(of: #"\d+%"#, options: .regularExpression).map { String(out[$0]) } ?? "?"
        return (onAC() ? "Plugged in" : "On battery") + " · " + pct
    }
    func hasPermission() -> Bool { FileManager.default.fileExists(atPath: "/etc/sudoers.d/minimode")
        || runStatus("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-g"]) }

    func setMode(_ on: Bool) {
        let (ok, err) = runCLI([on ? "on" : "off"])
        if !ok {
            if !hasPermission() { askForPermission() }
            else { alert("Couldn't switch MiniMode", err) }
        }
        refresh()
    }

    func powerChanged() {
        let ac = onAC()
        defer { lastOnAC = ac }
        if lastOnAC == true && !ac && autoOffWhenUnplugged && isOn() { setMode(false) }
        refresh()
    }

    // MARK: - Lid

    func lidClosed() -> Bool {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        defer { IOObjectRelease(root) }
        guard root != 0,
              let v = IORegistryEntryCreateCFProperty(root, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? Bool else { return false }
        return v
    }

    func checkLid() {
        guard onCached, lidClosed(), CGDisplayIsAsleep(CGMainDisplayID()) == 0,
              Date().timeIntervalSince(lastDisplayOff) > 5 else { return }
        lastDisplayOff = Date()
        run("/usr/bin/pmset", ["displaysleepnow"])
    }

    // MARK: - UI

    func refresh() {
        onCached = isOn()
        item.button?.image = icon(off: !onCached)
        item.button?.toolTip = onCached ? "MiniMode: ON — click to turn off" : "MiniMode: OFF — click to turn on"
    }

    /// Mac mini symbol; crossed out when off.
    func icon(off: Bool) -> NSImage {
        let cfg = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
        if off, let native = NSImage(systemSymbolName: "macmini.slash", accessibilityDescription: "MiniMode off")?
            .withSymbolConfiguration(cfg) {
            native.isTemplate = true
            return native
        }
        let base = NSImage(systemSymbolName: "macmini", accessibilityDescription: "MiniMode")!.withSymbolConfiguration(cfg)!
        let size = NSSize(width: base.size.width + 2, height: base.size.height + 2)
        let img = NSImage(size: size, flipped: false) { r in
            base.draw(in: NSRect(x: 1, y: 1, width: base.size.width, height: base.size.height))
            if off {
                let ctx = NSGraphicsContext.current!
                let a = NSPoint(x: 1, y: r.height - 1), b = NSPoint(x: r.width - 1, y: 1)
                ctx.compositingOperation = .destinationOut
                let gap = NSBezierPath(); gap.move(to: a); gap.line(to: b)
                gap.lineWidth = 4; gap.lineCapStyle = .round; gap.stroke()
                ctx.compositingOperation = .sourceOver
                NSColor.black.setStroke()
                let line = NSBezierPath(); line.move(to: a); line.line(to: b)
                line.lineWidth = 1.6; line.lineCapStyle = .round; line.stroke()
            }
            return true
        }
        img.isTemplate = true
        img.accessibilityDescription = off ? "MiniMode off" : "MiniMode on"
        return img
    }

    @objc func statusClicked() {
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.control) == true {
            item.menu = menu
            item.button?.performClick(nil)
            item.menu = nil
        } else {
            setMode(!isOn())
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let on = isOn()

        let title = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        title.attributedTitle = NSAttributedString(string: on ? "MiniMode: ON" : "MiniMode: OFF",
            attributes: [.font: NSFont.boldSystemFont(ofSize: 13),
                         .foregroundColor: on ? NSColor.systemGreen : NSColor.secondaryLabelColor])
        menu.addItem(title)
        menu.addItem(info(on ? "Stays awake, even with the lid closed" : "Normal laptop sleep"))
        menu.addItem(info(batteryText()))
        if on && !onAC() { menu.addItem(info("⚠️ On battery — plug in, or turn off before bagging it")) }
        menu.addItem(.separator())

        menu.addItem(action(on ? "Turn MiniMode Off" : "Turn MiniMode On", #selector(toggleFromMenu)))
        let auto = action("Turn Off Automatically When Unplugged", #selector(toggleAuto))
        auto.state = autoOffWhenUnplugged ? .on : .off
        menu.addItem(auto)
        let login = action("Open at Login", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        if !hasPermission() { menu.addItem(action("Allow Switching Without Password…", #selector(askForPermission))) }

        menu.addItem(.separator())
        menu.addItem(action("Install Terminal Command…", #selector(installCLI)))
        menu.addItem(action("About MiniMode", #selector(about)))
        menu.addItem(NSMenuItem(title: "Quit MiniMode", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        menu.addItem(info("Quitting keeps the current setting"))
        menu.addItem(info("Tip: click the icon to toggle"))
    }

    func info(_ s: String) -> NSMenuItem {
        let i = NSMenuItem(title: s, action: nil, keyEquivalent: ""); i.isEnabled = false; return i
    }
    func action(_ s: String, _ sel: Selector) -> NSMenuItem {
        let i = NSMenuItem(title: s, action: sel, keyEquivalent: ""); i.target = self; return i
    }

    @objc func toggleFromMenu() { setMode(!isOn()) }
    @objc func toggleAuto() { autoOffWhenUnplugged.toggle() }

    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            alert("Couldn't change Open at Login",
                  "Add MiniMode in System Settings → General → Login Items instead.\n\n\(error.localizedDescription)")
        }
    }

    /// Installs /etc/sudoers.d/minimode (pmset only) after one macOS password prompt.
    @objc func askForPermission() {
        let a = NSAlert()
        a.messageText = "Let MiniMode switch without a password?"
        a.informativeText = "Changing sleep settings needs admin rights. MiniMode can add a rule that lets your account run /usr/bin/pmset (power settings only) without a password. You'll be asked for your password once.\n\nYou can remove it any time with: minimode unsetup"
        a.addButton(withTitle: "Allow"); a.addButton(withTitle: "Not Now")
        guard a.runModal() == .alertFirstButtonReturn else { return }
        let user = NSUserName()
        let script = """
        do shell script "t=$(mktemp) && echo '\(user) ALL=(root) NOPASSWD: /usr/bin/pmset' > $t && /usr/sbin/visudo -cf $t && /usr/bin/install -m 0440 -o root -g wheel $t /etc/sudoers.d/minimode && rm -f $t" with administrator privileges
        """
        var err: NSDictionary?
        NSAppleScript(source: script)?.executeAndReturnError(&err)
        if let err, (err[NSAppleScript.errorNumber] as? Int) != -128 {
            alert("Couldn't add the rule", "\(err[NSAppleScript.errorMessage] ?? err)")
        }
    }

    @objc func installCLI() {
        let script = """
        do shell script "mkdir -p /usr/local/bin && ln -sf \(cli.replacingOccurrences(of: " ", with: "\\\\ ")) /usr/local/bin/minimode" with administrator privileges
        """
        var err: NSDictionary?
        NSAppleScript(source: script)?.executeAndReturnError(&err)
        if err == nil { alert("Installed", "You can now run `minimode on`, `minimode off` and `minimode status` in Terminal.") }
    }

    @objc func about() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: NSAttributedString(string: "Turn your MacBook into an always-on home server.\nhttps://github.com/minimode-app/minimode")
        ])
    }

    func firstRun() {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = "MiniMode is in your menu bar"
        a.informativeText = "Look for the Mac mini icon at the top right.\n\n• Click it to turn MiniMode on or off (crossed out = off).\n• Two-finger click for status and options.\n\nWith MiniMode on, your Mac stays awake on the charger — even with the lid closed — and the screen turns off when you close it."
        a.runModal()
        if !hasPermission() { askForPermission() }
    }

    func alert(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert(); a.messageText = title; a.informativeText = text; a.runModal()
    }

    // MARK: - Process helpers

    func runCLI(_ args: [String]) -> (Bool, String) {
        let p = Process(); p.executableURL = URL(fileURLWithPath: cli); p.arguments = args
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = pipe
        p.standardInput = FileHandle.nullDevice
        do { try p.run() } catch { return (false, error.localizedDescription) }
        let out = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        p.waitUntilExit()
        return (p.terminationStatus == 0, out)
    }

    @discardableResult
    func run(_ path: String, _ args: [String]) -> String {
        let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = args
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = pipe
        try? p.run()
        let out = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        p.waitUntilExit()
        return out
    }

    func runStatus(_ path: String, _ args: [String]) -> Bool {
        let p = Process(); p.executableURL = URL(fileURLWithPath: path); p.arguments = args
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return false }
        p.waitUntilExit(); return p.terminationStatus == 0
    }
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
