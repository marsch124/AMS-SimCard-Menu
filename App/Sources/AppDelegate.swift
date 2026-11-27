import AppKit
import ServiceManagement
import SimCardCore
import SwiftUI
import UserNotifications

@main
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, UNUserNotificationCenterDelegate {
    private var model: AppModel?
    private var status: StatusItemController?
    private var settingsWindow: NSWindow?
    private var simWindow: NSWindow?
    private let windowState = WindowState()
    private var stopSignal: DispatchSourceSignal?

    private static let prefix = "com.schabbauer.AMSSimCardMenu."
    private static let refreshName = Notification.Name(prefix + "refresh")

    /// Tells the running copy something, then quits. A moment for the message to leave: quitting at once lost it.
    private func tellRunningCopy(_ name: Notification.Name, _ word: String?) {
        DistributedNotificationCenter.default().postNotificationName(name, object: word, userInfo: nil, deliverImmediately: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { NSApp.terminate(nil) }
    }

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    private func value(after flag: String) -> String? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    /// 0.3: opening the app again while it runs (Deck Mate's SIM key, Raycast, Finder) opens the panel.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        status?.show()
        return false
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let arguments = CommandLine.arguments
        // For checks: pictures of every screen with invented values, by day and by night.
        if let folder = value(after: "--snapshots") {
            // 0.4.1: the guide's pictures are made at 3 pixels a point (--scale 3); everything else stays at 2.
            if let scale = value(after: "--scale").flatMap(Double.init), scale >= 1, scale <= 4 { Snapshots.scale = CGFloat(scale) }
            Snapshots.write(to: URL(fileURLWithPath: folder))
            NSApp.terminate(nil)
            return
        }
        // For checks: prints the titles of the right-click menu, then quits.
        if arguments.contains("--right-menu-items") {
            print(StatusItemController.rightMenuTitles.joined(separator: "\n"))
            NSApp.terminate(nil)
            return
        }
        // For checks: goes through every question and order against a PRETEND modem (Tools/fake-modem.py), then
        // quits. It uses its own password for this run only and never touches the keychain or the real count.
        if let host = value(after: "--check") {
            Keychain.checkPassword = value(after: "--password") ?? ""
            Task { @MainActor in
                print(await Checks.run(host: host, password: Keychain.checkPassword ?? ""))
                NSApp.terminate(nil)
            }
            return
        }
        // For checks: prints what the app reads from the modem right now, then quits. It changes nothing.
        if arguments.contains("--read") {
            Task { @MainActor in
                print(await AppModel.readout(host: self.value(after: "--modem")))
                Diary.finish()
                NSApp.terminate(nil)
            }
            return
        }
        // For checks: what the operator's texts on the modem would change in the package, then quits. Saves nothing.
        if arguments.contains("--texts") {
            Task { @MainActor in
                let client = ModemClient(host: self.value(after: "--modem") ?? UserDefaults.standard.string(forKey: "modemAddress") ?? "192.168.188.1")
                if let password = Keychain.read(), await client.read(["loginfo"])?["loginfo"] != "ok" { _ = await client.login(password: password) }
                let list = await client.messages() ?? []
                let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
                let kept = (try? Data(contentsOf: Places.stateFile)).flatMap { try? decoder.decode(Kept.self, from: $0) }
                let package = kept?.package ?? DataPackage(startDay: DayKey.of(Date()))
                let result = PackageFromTexts.apply(list, to: package, counter: kept?.counter ?? UsageCounter())
                print("messages \(list.count), operator texts read: \(OperatorTexts.all(list).count)")
                print("before: \(package.sizeGB) GB, \(package.days) days from \(package.startDay), cost \(package.cost.map { String($0) } ?? "–"), extra \(package.extraBytes)")
                let p = result.package
                print("after:  \(p.sizeGB) GB, \(p.days) days from \(p.startDay), cost \(p.cost.map { String($0) } ?? "–"), plan \(p.plan ?? "–"), extra \(Words.data(p.extraBytes))")
                print("ended card: \(result.ended.map { "\($0.startDay)–\($0.lastDay), \(Words.data($0.usedBytes))" } ?? "none")")
                result.said.forEach { print("said: " + $0) }
                NSApp.terminate(nil)
            }
            return
        }
        // For checks: tells the running copy to read the modem now, then quits.
        if arguments.contains("--refresh") {
            tellRunningCopy(Self.refreshName, nil)
            return
        }
        // Switches "Open at login" on or off from outside, then quits: "--open-at-login on". "status" only looks.
        if let word = value(after: "--open-at-login") {
            if word == "on" {
                try? SMAppService.mainApp.register()
                UserDefaults.standard.set(true, forKey: LoginItem.wantedKey)
                KeeperJob.writeFile()
            } else if word == "off" {
                try? SMAppService.mainApp.unregister()
                UserDefaults.standard.set(false, forKey: LoginItem.wantedKey)
                KeeperJob.remove()
            }
            print("open at login:", SMAppService.mainApp.status == .enabled ? "on" : "off",
                  "· asked for:", UserDefaults.standard.object(forKey: LoginItem.wantedKey) as? Bool ?? "never said",
                  "·", KeeperJob.stateLine())
            NSApp.terminate(nil)
            return
        }
        if KeeperJob.mustQuitForEarlierCopy() {
            NSApp.terminate(nil)
            return
        }
        var keeperNote = ""
        if Keeper.handsOver(wanted: KeeperJob.wanted, openedByKeeper: KeeperJob.openedByKeeper,
                            plain: KeeperJob.plain, inApplications: KeeperJob.inApplications) {
            if KeeperJob.handOver() {
                Diary.note("Opened by hand or by the Mac's login list; handed over to the keeper")
                Diary.finish()
                NSApp.terminate(nil)
                return
            }
            keeperNote = "; the keeper did not answer in 3 s, carrying on without it"
        } else if KeeperJob.openedByKeeper {
            KeeperJob.writeFile()
        }
        // A polite stop from outside ends the app cleanly, so the keeper does not open it again.
        signal(SIGTERM, SIG_IGN)
        let stop = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        stop.setEventHandler { NSApp.terminate(nil) }
        stop.resume()
        stopSignal = stop

        // For checks: a pretend modem and a count of its own ("--modem 127.0.0.1:8188 --store <folder>").
        if let folder = value(after: "--store") { Places.checkFolder = URL(fileURLWithPath: folder) }
        // For checks: PARAGON's waiting list in a throwaway file, never the real one.
        if let path = value(after: "--paragon-outbox") { AppModel.paragonOutbox = URL(fileURLWithPath: path) }
        if let password = value(after: "--password") { Keychain.checkPassword = password }
        AppModel.checkHost = value(after: "--modem")
        let model = AppModel()
        self.model = model
        model.showWindow = { [weak self] section in self?.openWindow(section) }
        model.showSettings = { [weak self] in self?.openSettings() }
        Diary.note("Started \(AppInfo.version) (\(AppInfo.build)); "
                   + (KeeperJob.openedByKeeper ? "opened by the keeper" : "opened by hand or by the Mac's login list") + keeperNote + "; "
                   + LoginItem.checkAtStart() + "; " + KeeperJob.stateLine())
        status = StatusItemController(model: model, openSettings: { [weak self] in self?.openSettings() })

        let notices = UNUserNotificationCenter.current()
        notices.delegate = self
        notices.requestAuthorization(options: [.alert, .sound]) { _, _ in }

        let center = DistributedNotificationCenter.default()
        center.addObserver(self, selector: #selector(showSettings), name: Notification.Name(Self.prefix + "openSettings"), object: nil)
        center.addObserver(self, selector: #selector(showWindow), name: Notification.Name(Self.prefix + "openWindow"), object: nil)
        center.addObserver(self, selector: #selector(showRightMenu), name: Notification.Name(Self.prefix + "showRightMenu"), object: nil)
        center.addObserver(self, selector: #selector(refresh), name: Self.refreshName, object: nil)
    }

    /// A notice also shows while one of the app's own windows is in front.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }

    @objc private func showSettings(_ notification: Notification) {
        let word = notification.object as? String ?? ""
        openSettings(tab: SettingsView.Tab(rawValue: word) ?? .settings, atEnd: word == "end")
    }
    @objc private func showWindow(_ notification: Notification) {
        openWindow(Section(rawValue: notification.object as? String ?? "") ?? .graphs)
    }
    @objc private func showRightMenu() { status?.showMenuForCheck() }
    @objc private func refresh() { model?.readNow() }

    private func front(_ window: NSWindow?) {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }

    private func openSettings(tab: SettingsView.Tab = .settings, atEnd: Bool = false) {
        guard let model else { return }
        model.loadModemSettings()
        let content = NSHostingController(rootView: SettingsView(model: model, close: { [weak self] in
            self?.settingsWindow?.close()
        }, startTab: tab, atEnd: atEnd))
        if let settingsWindow {
            settingsWindow.contentViewController = content
        } else {
            let window = NSWindow(contentViewController: content)
            window.title = "Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        front(settingsWindow)
    }

    private func openWindow(_ section: Section) {
        guard let model else { return }
        windowState.section = section
        if simWindow == nil {
            let content = NSHostingController(rootView: WindowView(model: model, state: windowState, close: { [weak self] in
                self?.simWindow?.close()
            }))
            let window = NSWindow(contentViewController: content)
            // No app name as a window title: the page strip says where you are.
            window.title = ""
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            simWindow = window
        }
        model.windowOpen = true
        front(simWindow)
    }

    func windowWillClose(_ notification: Notification) {
        if (notification.object as? NSWindow) === simWindow { model?.windowOpen = false }
    }
}

/// Goes through every question and order the app has, against a pretend modem. Never used on the real one.
enum Checks {
    @MainActor
    static func run(host: String, password: String) async -> String {
        let client = ModemClient(host: host)
        var lines: [String] = []
        func say(_ name: String, _ good: Bool, _ more: String = "") {
            lines.append((good ? "PASS  " : "FAIL  ") + name + (more.isEmpty ? "" : "  — " + more))
        }
        func reading() async -> ModemReading? { await client.read(ReadingFields.status).map(ModemReading.init(fields:)) }

        guard let before = await reading() else { return "FAIL  the pretend modem at \(host) does not answer" }
        say("reads without logging in", !before.loggedIn, "bars \(before.signalBars.map(String.init) ?? "–"), battery \(before.batteryPercent.map(String.init) ?? "blank")")
        say("a wrong password is refused", await client.login(password: password + "-wrong") == .wrongPassword)
        say("the right password logs in", await client.login(password: password) == .ok)
        if let after = await reading() {
            say("reads everything once logged in", after.loggedIn && after.batteryShown != nil && after.monthBytes != nil)
            lines.append(AppModel.describe(after))
        } else { say("reads everything once logged in", false) }

        let messages = await client.messages() ?? []
        say("text messages", !messages.isEmpty, "\(messages.count), first: \(messages.first?.text.prefix(40) ?? "")")
        let devices = await client.devices() ?? []
        say("devices", !devices.isEmpty, devices.map(\.name).joined(separator: ", "))
        let code = await client.code("*134#", reply: false)
        say("balance code", code.answer != nil, code.answer ?? "no answer")
        let settings = await client.modemSettings()
        say("modem settings", settings.roaming != nil || settings.network != nil,
            "roaming \(settings.roaming.map(String.init) ?? "–"), network \(settings.network?.rawValue ?? "–")")

        say("Wi-Fi off", await client.send(ModemAPI.wifi(on: false)))
        say("… shows as off", await reading()?.wifiOn == false)
        say("Wi-Fi on", await client.send(ModemAPI.wifi(on: true)))
        say("internet off", await client.send(ModemAPI.disconnect()))
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        say("… shows as off", await reading()?.connected == false)
        say("internet on", await client.send(ModemAPI.connect()))
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        say("… shows as on", await reading()?.connected == true)
        say("roaming off", await client.send(ModemAPI.roaming(on: false, keepingAutoDial: true)))
        say("network automatic", await client.send(ModemAPI.networkType(.automatic)))
        say("send a text message", await client.send(ModemAPI.smsSend(to: "+34 600 000 000", text: "Check från appen ñ", at: Date())))
        if let first = messages.first {
            say("mark a message read", await client.send(ModemAPI.smsMarkRead(ids: [first.id])))
            say("delete a message", await client.send(ModemAPI.smsDelete(ids: [first.id])))
            say("… it is gone", !(await client.messages() ?? []).contains { $0.id == first.id })
        }
        say("restart", await client.send(ModemAPI.restart()))
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        say("… the modem is away", await reading() == nil)
        var back = false
        for _ in 0..<20 where !back {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            back = await reading() != nil
        }
        say("… and back", back)
        return lines.joined(separator: "\n")
    }
}

/// Pictures of every screen with invented values, for looking them over without the real menu bar.
enum Snapshots {
    /// Pixels a point.
    static var scale: CGFloat = 2

    @MainActor
    static func write(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (scheme, tag) in [(ColorScheme.light, "day"), (ColorScheme.dark, "night")] {
            let back = scheme == .dark ? Color(white: 0.16) : Color(white: 0.96)
            let panels: [(String, AppModel.Example)] = [
                ("panel-fine", .fine), ("panel-no-password", .noPassword), ("panel-low-battery", .lowBattery),
                ("panel-nearly-used", .nearlyUsed), ("panel-offline", .offline), ("panel-unreachable", .unreachable),
                ("panel-last-day", .lastDay), ("panel-over", .over), ("panel-no-size", .noSize), ("panel-new-sim", .newSim),
            ]
            for (name, kind) in panels {
                save(PanelView(model: .sample(kind)).background(back).environment(\.colorScheme, scheme),
                     folder.appendingPathComponent("\(name)-\(tag).png"))
            }
            for section in Section.allCases {
                let state = WindowState()
                state.section = section
                save(WindowView(model: .sample(.fine), state: state, scrolls: false).background(back).environment(\.colorScheme, scheme),
                     folder.appendingPathComponent("window-\(section.id.lowercased().replacingOccurrences(of: " ", with: "-"))-\(tag).png"))
            }
            for (tab, name) in [(SettingsView.Tab.settings, "settings"), (.guide, "settings-guide"), (.news, "settings-news")] {
                save(SettingsView(model: .sample(.fine), scrolls: false, startTab: tab).background(back).environment(\.colorScheme, scheme),
                     folder.appendingPathComponent("\(name)-\(tag).png"))
            }
            save(SettingsView(model: .sample(.fine), scrolls: false, startTab: .settings).frame(height: 900).background(back)
                    .environment(\.colorScheme, scheme), folder.appendingPathComponent("settings-whole-\(tag).png"))
            save(SettingsView(model: .sample(.fine), scrolls: false, startTab: .guide).frame(height: 8000).background(back)
                    .environment(\.colorScheme, scheme), folder.appendingPathComponent("settings-guide-whole-\(tag).png"))
            save(SettingsView(model: .sample(.fine), scrolls: false, startTab: .news).frame(height: 1300).background(back)
                    .environment(\.colorScheme, scheme), folder.appendingPathComponent("settings-news-whole-\(tag).png"))
            let dark = scheme == .dark
            save(HStack(spacing: 18) {
                Image(nsImage: settled(StatusItemController.image(.fine), dark: dark))
                Image(nsImage: settled(StatusItemController.image(.needsYou), dark: dark))
                Image(nsImage: settled(StatusItemController.image(.off), dark: dark))
                Image(nsImage: settled(StatusItemController.image(MarkLook(tone: .fine, charging: true)), dark: dark))
                Image(nsImage: settled(StatusItemController.image(MarkLook(tone: .needsYou, charging: true)), dark: dark))
                Image(nsImage: settled(StatusItemController.image(MarkLook(tone: .off, charging: true)), dark: dark))
            }
            .padding(.horizontal, 12).padding(.vertical, 4)
            .background(dark ? Color(white: 0.2) : Color(white: 0.88)), folder.appendingPathComponent("menubar-\(tag).png"))
        }
        // 0.4.1: the bigger view of How it works, for checking.
        for (scheme, tag) in [(ColorScheme.light, "day"), (ColorScheme.dark, "night")] {
            let back = scheme == .dark ? Color(white: 0.16) : Color(white: 0.96)
            for name in ["graphs", "panel"] {
                guard let section = Guide.howItWorks.first(where: { $0.picture == name }) else { continue }
                save(GuideViewerView(section: section, zoom: 1.5).background(back).environment(\.colorScheme, scheme),
                     folder.appendingPathComponent("guide-viewer-\(name)-\(tag).png"))
            }
        }
        save(Image(nsImage: TileArt.image(size: 256)), folder.appendingPathComponent("tile-256.png"))
    }

    private static func settled(_ image: NSImage, dark: Bool) -> NSImage {
        let out = NSImage(size: image.size)
        NSAppearance(named: dark ? .darkAqua : .aqua)?.performAsCurrentDrawingAppearance {
            guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(image.size.width * 4),
                                             pixelsHigh: Int(image.size.height * 4), bitsPerSample: 8, samplesPerPixel: 4,
                                             hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                             bytesPerRow: 0, bitsPerPixel: 0) else { return }
            rep.size = image.size
            guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return }
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            image.draw(in: NSRect(origin: .zero, size: image.size))
            NSGraphicsContext.restoreGraphicsState()
            out.addRepresentation(rep)
        }
        return out
    }

    @MainActor
    private static func save<V: View>(_ view: V, _ url: URL) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff), let png = bitmap.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
    }
}
