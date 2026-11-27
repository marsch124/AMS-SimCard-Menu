import ServiceManagement
import SimCardCore
import SwiftUI

/// "Open at login": remembers what you asked for and puts it right when the Mac has dropped it.
enum LoginItem {
    static let wantedKey = "wantsOpenAtLogin"

    /// Returns one line for the diary.
    static func checkAtStart() -> String {
        let store = UserDefaults.standard
        let status = SMAppService.mainApp.status
        // The first start with this check: what is set now is what you asked for.
        if store.object(forKey: wantedKey) == nil { store.set(status == .enabled, forKey: wantedKey) }
        guard store.bool(forKey: wantedKey) else { return "open at login: off" }
        switch status {
        case .enabled: return "open at login: on"
        case .requiresApproval: return "open at login: waits for your yes in System Settings, Login Items"
        default:
            try? SMAppService.mainApp.register()
            return SMAppService.mainApp.status == .enabled
                ? "open at login: the Mac had dropped it; switched on again"
                : "open at login: the Mac had dropped it and switching it on again did not work"
        }
    }

    static func set(_ wanted: Bool) {
        UserDefaults.standard.set(wanted, forKey: wantedKey)
        if wanted { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
        // The keeper follows the switch: its start order is written or removed with it.
        if wanted { KeeperJob.writeFile() } else { KeeperJob.remove() }
    }
}

/// Settings in three tabs: the settings themselves, How it works, What's new.
/// The header and the bottom line (version, Quit, Done) stay on every tab.
struct SettingsView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case settings = "Settings", guide = "How it works", news = "What\u{2019}s new"
        var id: String { rawValue }
    }

    @ObservedObject var model: AppModel
    var close: () -> Void = {}
    /// False only for pictures, where a scrolling area cannot be drawn.
    var scrolls = true
    /// The tab shown first.
    var startTab: Tab = .settings
    /// For checks: open with the page scrolled to its end.
    var atEnd = false
    @State private var picked: Tab?
    @State private var openAtLogin = UserDefaults.standard.bool(forKey: LoginItem.wantedKey)
    @State private var address = ""
    /// 0.3: which swap is asking "are you sure?".
    @State private var swapAsk: SwapNote.Kind?
    @State private var password = ""
    @State private var saved = false
    @Environment(\.colorScheme) private var scheme

    private var tab: Tab { picked ?? startTab }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                AppTile(size: 26)
                Text("AMS SimCard Menu").font(.title3.weight(.semibold))
                Text(AppInfo.version).font(.callout).foregroundStyle(.secondary)
            }
            tabs

            Group {
                if scrolls {
                    ScrollViewReader { proxy in
                        ScrollView {
                            page.padding(.trailing, 6)
                            Color.clear.frame(height: 1).id("pageEnd")
                        }
                        .onAppear {
                            if atEnd {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { proxy.scrollTo("pageEnd", anchor: .bottom) }
                            }
                        }
                    }
                } else {
                    page.frame(maxHeight: .infinity, alignment: .top).clipped()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            HStack(spacing: 8) {
                Text("Version \(AppInfo.version) (\(AppInfo.build))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("settingsVersion")
                Spacer()
                AppButton(title: "Quit AMS SimCard Menu", full: false, id: "quitButton") { NSApp.terminate(nil) }
                AppButton(title: "Done", id: "doneButton", action: close)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(14)
        .frame(width: 460, height: 580)
        .onAppear { address = model.modemAddress }
        .onChange(of: model.modemAddress) { _, now in address = now }
        .accessibilityIdentifier("settings")
    }

    /// Three drawn tab buttons: the one in use is full colour, in the colour of its page.
    private var tabs: some View {
        HStack(spacing: 6) {
            ForEach(Tab.allCases) { one in
                let selected = one == tab
                Button { picked = one } label: {
                    Text(one.rawValue)
                        .font(.callout.weight(selected ? .semibold : .regular))
                        .lineLimit(1)
                        .foregroundStyle(selected ? Color.white : hue(one).ink(scheme))
                        .frame(maxWidth: .infinity)
                        .frame(height: 26)
                        .background(selected ? hue(one).card(scheme) : hue(one).pale(scheme),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("tab-\(one.id)")
            }
        }
    }

    /// The tabs' own colours only tell the tabs apart.
    private func hue(_ tab: Tab) -> Hue {
        switch tab {
        case .settings: return Palette.main
        case .guide: return Hue(day: 0x6B7A12, night: 0xC5D86D, fill: 0x6B7A12, fillNight: 0x76861C)
        case .news: return Hue(day: 0x9D2C8F, night: 0xE596DB, fill: 0x9D2C8F, fillNight: 0xA83C9A)
        }
    }

    @ViewBuilder private var page: some View {
        switch tab {
        case .settings: settingsPage
        case .guide: guidePage
        case .news: newsPage
        }
    }

    // MARK: Settings

    private func small(_ words: String) -> some View {
        Text(words).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func heading(_ words: String, _ hue: Hue) -> some View {
        Text(words).font(.headline).foregroundStyle(hue.ink(scheme))
    }

    private func block<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5, content: content)
    }

    private func toggle(_ title: String, _ value: Binding<Bool>, hue: Hue = Palette.main, id: String) -> some View {
        Toggle(title, isOn: value).tint(hue.card(scheme)).accessibilityIdentifier(id)
    }

    private var loginWords: (String, Hue?) {
        if !model.passwordSet { return ("No password typed yet.", Palette.needsYou) }
        if model.wrongPassword { return ("The modem did not accept this password. Type it again.", Palette.needsYou) }
        if !model.reachable { return ("The modem does not answer.", nil) }
        if model.reading?.loggedIn == true { return ("Logged in to the modem.", Palette.data) }
        return ("Not logged in yet.", nil)
    }

    private var settingsPage: some View {
        let state = model.packageState
        return VStack(alignment: .leading, spacing: 14) {
            // 0.4, his ask: the package first, above the modem.
            block {
                heading("The package", Palette.data)
                Text(model.sizeSet
                     ? "\(Words.size(model.package.sizeGB)) \u{00B7} \(model.package.days) days \u{00B7} \(Words.packageLine(state))"
                     : "No size set \u{00B7} \(model.package.days) days \u{00B7} \(Words.packageLine(state))")
                    .font(.callout).accessibilityIdentifier("packageSummary")
                AppButton(title: "Change it under New card", full: false, mark: .newCard, id: "openNewCard") { model.showWindow(.newCard) }
            }

            block {
                heading("The modem", Palette.data)
                HStack(spacing: 6) {
                    Text("Address").font(.callout).frame(width: 70, alignment: .leading)
                    TextField("192.168.188.1", text: $address).textFieldStyle(.roundedBorder).frame(width: 170)
                        .accessibilityIdentifier("addressField")
                    AppButton(title: model.findBusy ? "Looking\u{2026}" : "Find the modem", hue: Palette.data, full: false, id: "findModem") {
                        model.findModem()
                    }
                }
                if let words = model.findWords {
                    Text(words).font(.caption).foregroundStyle(Palette.data.ink(scheme)).accessibilityIdentifier("findLine")
                }
                HStack(spacing: 6) {
                    Text("Password").font(.callout).frame(width: 70, alignment: .leading)
                    SecureField(model.passwordSet ? "kept in the keychain" : "the modem\u{2019}s password", text: $password)
                        .textFieldStyle(.roundedBorder).frame(width: 170)
                        .onSubmit(saveModem)
                        .accessibilityIdentifier("passwordField")
                    AppButton(title: saved ? "Saved" : "Save", id: "saveModem", action: saveModem)
                }
                Text(model.work == .loggingIn ? model.work.words : loginWords.0).font(.callout.weight(.medium))
                    .foregroundStyle(loginWords.1?.ink(scheme) ?? Color.secondary)
                    .accessibilityIdentifier("loginLine")
                small("It is the password you type on the modem\u{2019}s own page. It is kept in this Mac\u{2019}s keychain, and the app only sends it to the modem. The app tries a password once: five wrong tries lock the modem\u{2019}s login for five minutes.")
                if model.passwordSet {
                    AppButton(title: "Forget the password", hue: Palette.danger, full: false, id: "forgetPassword") { model.forgetPassword() }
                }
            }

            block {
                heading("Changed the modem or the SIM card?", Palette.data)
                if let ask = swapAsk {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(ask == .sim ? "A new SIM card in the modem?" : "A new modem with the same SIM card?").font(.callout.weight(.semibold))
                        small(ask == .sim
                              ? "This card goes into Past cards on the New card page. A new package starts today with this card\u{2019}s size (\(model.sizeSet ? Words.size(model.package.sizeGB) : "no size")). Vodafone\u{2019}s text corrects it, or change it under New card."
                              : "The count goes on from the new modem\u{2019}s own count, so nothing is counted twice. The package stays as it is. A new modem often has its own address and password: type them above.")
                        HStack(spacing: 6) {
                            AppButton(title: "Cancel", hue: Palette.data, full: false, id: "swapCancel") { swapAsk = nil }
                                .keyboardShortcut(.cancelAction)
                            AppButton(title: ask == .sim ? "New SIM card" : "New modem", hue: Palette.data, id: "swapDo") {
                                swapAsk = nil
                                if ask == .sim { model.newSim(byHand: true) } else { model.newModem(byHand: true) }
                            }
                        }
                    }
                    .padding(9).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Palette.data.pale(scheme), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("swapBox")
                } else {
                    HStack(spacing: 6) {
                        AppButton(title: "New SIM card\u{2026}", hue: Palette.data, full: false, mark: .newCard, id: "swapSim") { swapAsk = .sim }
                        AppButton(title: "New modem\u{2026}", hue: Palette.data, full: false, id: "swapModem") { swapAsk = .modem }
                    }
                }
                small("The app sees both by itself: it reads the modem\u{2019}s and the card\u{2019}s own numbers and keeps only a short code of them. Use these buttons if it did not.")
            }

            block {
                heading("Notices", Palette.needsYou)
                toggle("Modem battery low", $model.switches.battery, id: "noticeBattery")
                toggle("Data nearly used, and used up", $model.switches.data, id: "noticeData")
                toggle("Mobile internet lost, and back", $model.switches.internet, id: "noticeInternet")
                toggle("New text message", $model.switches.message, id: "noticeMessage")
                toggle("New card soon", $model.switches.cardEnds, id: "noticeCard")
                toggle("Much data today", $model.switches.today, id: "noticeToday")
                toggle("Your week on Sunday evening", $model.switches.week, id: "noticeWeek")
                small("Battery: at \(NoticeRules.batteryLow) % and not charging. Data: at \(Int(NoticeRules.nearlyUsed * 100)) % and at 100 % of the package. Internet: after one minute without it. New card: \(NoticeRules.cardWarnDays) days before the package ends, and on its last day. Today: when today goes over what a day may use so the card lasts. Week: Sunday from 19:00.")
            }

            block {
                heading("Reconnect by itself", Palette.data)
                toggle("Reconnect when the internet drops", $model.reconnectOn, id: "reconnectToggle")
                small("After \(Int(Reconnect.after)) seconds without internet the app asks the modem to connect, at most every \(Int(Reconnect.pause / 60)) minutes. Never after you switched the internet off yourself.")
            }

            block {
                heading("When the modem hangs", Palette.data)
                toggle("Restart the modem when it hangs", $model.restartWhenStuck, id: "restartStuckToggle")
                small("When the modem says it is connected but for 3 minutes things go out and nothing comes back, the app restarts it, at most once in 30 minutes, and tells you.")
            }

            block {
                heading("PARAGON", plum)
                toggle("New card day as a task", $model.paragonOn, hue: plum, id: "paragonToggle")
                small("Two days before the card ends, the task \u{201C}Buy a new Vodafone SIM card\u{201D} goes into PARAGON\u{2019}s Inbox. PARAGON files it when it next opens. Nothing else in PARAGON is touched.")
            }

            block {
                heading("Places", Palette.places)
                toggle("Note places", $model.placesOn, hue: Palette.places, id: "placesToggle")
                small("The Mac notes where it is while it uses this modem, for the Map. Places stay on this Mac. The name of a new place is asked from Apple\u{2019}s maps.")
                if model.placesOn { small(model.placeStateWords) }
            }

            block {
                heading("The SIM card\u{2019}s network", Palette.signal)
                if model.reading?.loggedIn == true {
                    Toggle("Allow roaming (using the card outside its own country)", isOn: Binding(
                        get: { model.roamingAllowed ?? false }, set: { model.setRoaming(on: $0) }))
                        .tint(Palette.signal.card(scheme)).accessibilityIdentifier("roamingToggle")
                    HStack(spacing: 6) {
                        Text("Network").font(.callout)
                        ForEach([ModemAPI.NetworkType.automatic, .fourGOnly, .threeGOnly], id: \.rawValue) { choice in
                            AppButton(title: choice == .automatic ? "Automatic" : (choice == .fourGOnly ? "4G only" : "3G only"),
                                      hue: Palette.signal, full: model.networkChoice == choice, id: "network-\(choice.rawValue)") {
                                model.setNetwork(choice)
                            }
                        }
                    }
                    small("The button in full colour is the modem\u{2019}s choice now. Changing it takes the internet away for a few seconds.")
                } else {
                    small("Shown once the app is logged in to the modem.")
                }
            }

            block {
                Toggle("Open at login", isOn: $openAtLogin)
                    .tint(Palette.main.card(scheme))
                    .onChange(of: openAtLogin) { _, wanted in LoginItem.set(wanted) }
                    .accessibilityIdentifier("openAtLoginToggle")
                small("While this is on, the app also comes back by itself if it ever stops unexpectedly.")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("settingsPage")
    }

    /// PARAGON's own colour: used only for its block here.
    /// The PARAGON block is about the card's last day, so it takes the data blue: no colour of its own (grey means off).
    private var plum: Hue { Palette.data }

    private func saveModem() {
        let trimmed = address.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty, trimmed != model.modemAddress { model.modemAddress = trimmed }
        if !password.isEmpty {
            model.setPassword(password)
            password = ""
        } else {
            model.readNow()
        }
        saved = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { saved = false }
    }

    // MARK: How it works, with the signs

    private var guidePage: some View {
        let ink = hue(.guide).ink(scheme)
        return VStack(alignment: .leading, spacing: 20) {
            // 0.4: each part is a picture of the real screen and a few short lines.
            ForEach(Guide.howItWorks) { section in
                VStack(alignment: .leading, spacing: 7) {
                    Text(section.title).font(.headline).foregroundStyle(ink)
                    if section.menuBarMarks { GuideMenuBarMarks() }
                    if let name = section.picture { GuidePicture(name: name, marks: section.marks) }
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(section.lines) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                if let n = line.n {
                                    GuideNumber(n: n, size: 15)
                                } else {
                                    Text("\u{2013}").foregroundStyle(.secondary)
                                }
                                Text(line.text).fixedSize(horizontal: false, vertical: true)
                            }
                            .font(.callout)
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Signs in this app").font(.headline).foregroundStyle(ink)
                ForEach(Guide.signs) { sign in
                    HStack(alignment: .center, spacing: 8) {
                        SignSwatch(kind: sign.kind).frame(width: 34, height: 18)
                        (Text(sign.name).fontWeight(.semibold) + Text(": " + sign.meaning))
                            .font(.callout).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .accessibilityIdentifier("signs")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("guidePage")
    }

    private var newsPage: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Guide.whatsNew) { release in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(release.version) \u{00B7} \(release.date)").font(.subheadline.weight(.semibold))
                        .foregroundStyle(hue(.news).ink(scheme))
                    ForEach(release.items, id: \.self) { item in
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text("\u{2013}").foregroundStyle(.secondary)
                            Text(item).fixedSize(horizontal: false, vertical: true)
                        }
                        .font(.callout)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("newsPage")
    }
}
