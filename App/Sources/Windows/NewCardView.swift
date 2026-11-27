import AppKit
import SwiftUI
import SimCardCore

/// Every sentence of the "new card" page, in one place, so the guide can quote the same words.
enum RefillFacts {
    static let stepsTitle = "New card day, step by step"
    static let step1 = "Buy the new card in a Vodafone shop. Take your passport: Spanish shops register a prepaid card to a person."
    static let step2 = "Turn the modem off (the Turn off button in the panel, or its own button) and swap the SIM card."
    static let step3 = "Turn the modem on with its own button and wait until the mark in the menu bar is blue. That can take two minutes."
    static let step4Before = "If the mark stays grey: open the modem\u{2019}s own page"
    static let step4After = "and look whether it asks for the card\u{2019}s PIN (it is on the card\u{2019}s holder)."
    static let step5 = "Still no internet? On the modem\u{2019}s page, under network settings, the access point name for Vodafone Spain is reported as ac.vodafone.es for modems (airtelwap.es for phones). This comes from other customers\u{2019} guides, not from Vodafone."
    static let step6 = "Press Start new package below, so the count starts again."
    static let openModemPage = "Open the modem\u{2019}s page"

    /// The six steps as whole sentences (step 4 joined).
    static let steps: [String] = [step1, step2, step3, step4Before + " " + step4After, step5, step6]

    static let oldCardStays = "The count for the old card stays in the Graphs of past days."
    static let alreadyUsedNote = "Only when the card was in use before today."

    static let topUpTitle = "If you want to try topping up after all"
    /// The ways, most promising first: what, and where the fact comes from.
    static let ways: [(way: String, source: String)] = [
        ("Pay cash in a Vodafone shop, with the card\u{2019}s phone number. No bank card is involved.", "Vodafone\u{2019}s own page."),
        ("Petrol stations, tobacconists (estancos) and big supermarkets that show the Vodafone top-up sign.", "Vodafone\u{2019}s own page."),
        ("By phone: call 22132 from a phone with this card.", "Vodafone\u{2019}s own page."),
        ("Online at vodafone.es/recargas: this is the way that failed for you. Foreign bank cards are often refused.", "Your own experience; other travellers report the same."),
        ("Other websites sell Vodafone Spain top-ups for foreign cards. Some customers report lost payments.", "Customer reviews."),
    ]
    static let renews = "With enough money on the card, Vodafone says the 28-day package renews by itself. After paying, check with the balance code."
    static let honest = "None of this was tried with your card. Buying a new card is the way that is known to work for you."
}

/// The New card page: where this card stands, what to do on the day a new one goes in, and the package form.
struct NewCardView: View {
    @ObservedObject var model: AppModel
    var scrolls = true

    private enum FormKind { case start, change }

    @State private var form: FormKind?
    @State private var sizeText = ""
    @State private var daysText = "28"
    @State private var firstDay = Date()
    @State private var usedText = "0"
    @State private var hint: String?
    @Environment(\.colorScheme) private var scheme

    private let hue = Palette.data
    // Card colours only tell the tiles apart; none of them is a colour that means something in the app.
    private let olive = Hue(day: 0x5B7B1F, night: 0xA3C65A, fill: 0x5B7B1F, fillNight: 0x6A8B27)
    private let plum = Hue(day: 0x8A3FA8, night: 0xD39BEA, fill: 0x8A3FA8, fillNight: 0x9A4FB8)
    private let slate = Hue(day: 0x2F5D8A, night: 0x8DBCE8, fill: 0x3A5F86, fillNight: 0x46709B)

    var body: some View {
        Group {
            if scrolls {
                ScrollView { page.padding(.trailing, 6) }
            } else {
                page.frame(maxHeight: .infinity, alignment: .top).clipped()
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(hue.ink(scheme).opacity(scheme == .dark ? 0.08 : 0.05))
    }

    private var state: PackageState { model.packageState }

    private var page: some View {
        VStack(alignment: .leading, spacing: 12) {
            head
            tiles
            steps
            packageButtons
            if form != nil { formView }
            topUp
        }
    }

    // MARK: Words for dates

    private static func day(_ date: Date?, weekday: Bool = true) -> String {
        guard let date else { return "\u{2013}" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = weekday ? "EEE d MMM" : "d MMM"
        return f.string(from: date)
    }

    // MARK: Head

    private var head: some View {
        let over = state.over
        let fill: Color = over ? Palette.danger.card(scheme) : hue.card(scheme)
        return VStack(alignment: .leading, spacing: 4) {
            Text("This SIM card").font(.caption.weight(.semibold)).opacity(0.9)
            if over {
                Text("The \(state.days) days are over").font(.title2.weight(.semibold))
                    .accessibilityIdentifier("cardOver")
                if state.lastDay != nil {
                    Text("ended \(Self.day(state.lastDay))").font(.callout).opacity(0.95)
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("Day \(state.dayNumber) of \(state.days)").font(.title2.weight(.semibold))
                        .accessibilityIdentifier("cardDay")
                    if state.lastDay != nil {
                        Text("ends \(Self.day(state.lastDay))").font(.callout)
                    }
                }
            }
            Text(dataLine).font(.callout)
            if !over, model.sizeSet {
                if let budget = state.budgetPerDay, !state.usedUp {
                    Text("\(Words.data(budget)) a day until then").font(.callout.weight(.medium))
                        .accessibilityIdentifier("cardBudget")
                } else if state.usedUp {
                    Text("The package is used up").font(.callout.weight(.medium))
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var dataLine: String {
        if model.sizeSet, let left = state.leftBytes {
            return "Used \(Words.data(state.usedBytes)) \u{00B7} Left \(Words.data(left))"
        }
        return "Used \(Words.data(state.usedBytes)) \u{00B7} no amount set, only counting"
    }

    // MARK: Tiles

    private var tiles: some View {
        HStack(spacing: 8) {
            tile("PACKAGE SIZE", model.sizeSet ? Words.size(model.package.sizeGB) : "No amount", nil, hue, "tileSize")
            tile("STARTED ON", Self.day(DayKey.date(model.package.startDay)), "", olive, "tileStarted")
            tile("DAYS LEFT", "\(max(state.daysLeft, 0))", state.daysLeft == 0 ? "today is the last day" : (state.over ? "over" : nil), plum, "tileDaysLeft")
            tile("USED SO FAR", Words.data(state.usedBytes),
                 state.share.map { "\(Int(($0 * 100).rounded())) % of the package" }, slate, "tileUsed")
        }
    }

    private func tile(_ name: String, _ value: String, _ note: String?, _ h: Hue, _ id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.caption2.weight(.semibold)).foregroundStyle(h.ink(scheme))
            Text(value).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
            if let note { Text(note).font(.caption2).foregroundStyle(.secondary).lineLimit(2) }
        }
        .padding(.horizontal, 9).padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .topLeading)
        .background(h.pale(scheme), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    // MARK: Steps

    private var steps: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(RefillFacts.stepsTitle).font(.headline).foregroundStyle(hue.ink(scheme))
                .padding(.bottom, 6)
            ForEach(0..<RefillFacts.steps.count, id: \.self) { index in
                stepRow(index)
            }
        }
    }

    private func stepRow(_ index: Int) -> some View {
        let last = index == RefillFacts.steps.count - 1
        return HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 0) {
                Text("\(index + 1)").font(.caption.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 20, height: 20)
                    .background(hue.card(scheme), in: Circle())
                if !last {
                    Rectangle().fill(hue.ink(scheme).opacity(0.3)).frame(width: 2).frame(maxHeight: .infinity)
                }
            }
            VStack(alignment: .leading, spacing: 5) {
                if index == 3 {
                    Text(RefillFacts.step4Before).font(.callout).fixedSize(horizontal: false, vertical: true)
                    AppButton(title: RefillFacts.openModemPage, hue: hue, full: false, id: "cardOpenModemPage") {
                        if let url = URL(string: "http://\(model.modemAddress)") { NSWorkspace.shared.open(url) }
                    }
                    Text(RefillFacts.step4After).font(.callout).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(RefillFacts.steps[index]).font(.callout).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, last ? 0 : 9)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("cardStep\(index + 1)")
    }

    // MARK: Package buttons and form

    private var packageButtons: some View {
        HStack(spacing: 8) {
            if form != .start {
                AppButton(title: "Start new package\u{2026}", hue: hue, mark: .newCard, id: "cardStartPackage") { open(.start) }
            }
            if form != .change {
                AppButton(title: "Change this package\u{2026}", hue: hue, full: false, id: "cardChangePackage") { open(.change) }
            }
        }
    }

    private func gbText(_ value: Double) -> String {
        value == value.rounded() ? "\(Int(value))" : String(format: "%.1f", value)
    }

    private func open(_ kind: FormKind) {
        sizeText = gbText(model.package.sizeGB)
        daysText = kind == .start ? "28" : "\(model.package.days)"
        firstDay = Date()
        usedText = kind == .start ? "0" : gbText(Double(model.package.extraBytes) / DataPackage.bytesPerGB)
        hint = nil
        form = kind
    }

    private func number(_ text: String) -> Double? {
        let clean = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(clean), value >= 0 else { return nil }
        return value
    }

    private var formView: some View {
        let starting = form == .start
        return VStack(alignment: .leading, spacing: 7) {
            Text(starting ? "Start new package" : "Change this package")
                .font(.callout.weight(.semibold)).foregroundStyle(hue.ink(scheme))
            field("Package size", unit: "GB (0 = no amount, only count)") {
                TextField("100", text: $sizeText).accessibilityIdentifier("cardSize")
            }
            field("Valid for", unit: "days") {
                TextField("28", text: $daysText).accessibilityIdentifier("cardDays")
            }
            if starting {
                field("First day", unit: "") {
                    DatePicker("", selection: $firstDay, displayedComponents: .date)
                        .labelsHidden().datePickerStyle(.field)
                        .accessibilityIdentifier("cardFirstDay")
                }
            }
            field("Already used", unit: "GB") {
                TextField("0", text: $usedText).accessibilityIdentifier("cardUsed")
            }
            Text(RefillFacts.alreadyUsedNote).font(.caption).foregroundStyle(.secondary)
            if starting {
                Text(RefillFacts.oldCardStays).font(.caption).foregroundStyle(.secondary)
            }
            if let hint {
                Text(hint).font(.caption).foregroundStyle(Palette.needsYou.ink(scheme))
                    .accessibilityIdentifier("cardFormHint")
            }
            HStack(spacing: 8) {
                AppButton(title: "Cancel", hue: hue, full: false, id: "cardCancel") { form = nil; hint = nil }
                    .keyboardShortcut(.cancelAction)
                AppButton(title: "Save", hue: hue, id: "cardSave") { save() }
            }
        }
        .padding(10)
        .background(hue.pale(scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func field<Content: View>(_ name: String, unit: String, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 8) {
            Text(name).font(.callout).frame(width: 90, alignment: .leading)
            content().textFieldStyle(.roundedBorder).frame(width: 110)
            if !unit.isEmpty { Text(unit).font(.caption).foregroundStyle(.secondary) }
        }
    }

    private func save() {
        guard let size = number(sizeText) else { hint = "Package size: type a number of GB, or 0."; return }
        guard let days = Int(daysText.trimmingCharacters(in: .whitespaces)), days >= 1 else {
            hint = "Valid for: type a whole number of days, 1 or more."; return
        }
        guard let used = number(usedText) else { hint = "Already used: type a number of GB, or 0."; return }
        if form == .start {
            model.startPackage(sizeGB: size, days: days, startDay: DayKey.of(firstDay), alreadyUsedGB: used)
        } else {
            model.editPackage(sizeGB: size, days: days, alreadyUsedGB: used)
        }
        hint = nil
        form = nil
    }

    // MARK: Topping up

    private var topUp: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(RefillFacts.topUpTitle).font(.headline).foregroundStyle(Palette.messages.ink(scheme))
            ForEach(0..<RefillFacts.ways.count, id: \.self) { index in
                let item = RefillFacts.ways[index]
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.way).font(.callout).fixedSize(horizontal: false, vertical: true)
                    Text(item.source).font(.caption).foregroundStyle(.secondary)
                }
            }
            Text(RefillFacts.renews).font(.callout).fixedSize(horizontal: false, vertical: true)
            AppButton(title: "Open Balance code", hue: Palette.messages, full: false, id: "cardOpenCode") { model.showWindow(.code) }
            Text(RefillFacts.honest).font(.callout.weight(.medium)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.messages.pale(scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
