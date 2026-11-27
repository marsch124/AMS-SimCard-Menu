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
    @State private var costText = ""
    @State private var hint: String?
    /// The past card whose price is being typed (its first day), and the text typed.
    @State private var pricing: String?
    @State private var priceText = ""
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
                Color.clear.frame(maxHeight: .infinity).overlay(alignment: .top) {
                    page.fixedSize(horizontal: false, vertical: true)
                }.clipped()
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(hue.ink(scheme).opacity(scheme == .dark ? 0.08 : 0.05))
        .onAppear(perform: takeAsk)
        .onChange(of: model.askChange) { _, _ in takeAsk() }
    }

    private var state: PackageState { model.packageState }

    private var page: some View {
        VStack(alignment: .leading, spacing: 12) {
            head
            fromTexts
            tiles
            steps
            packageButtons
            if form != nil { formView }
            pastCardsSection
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
            priceTile
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Mustard: only for what a card cost (0.2). Kept clear of the danger red and of the amber "needs you".
    private let clay = Hue(day: 0x7A6008, night: 0xE3C75A, fill: 0x7A6008, fillNight: 0x8C7012)

    private var priceTile: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("PRICE").font(.caption2.weight(.semibold)).foregroundStyle(clay.ink(scheme))
            if let cost = model.package.cost {
                Text(Price.words(cost)).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                if let each = Price.perGB(cost: cost, sizeGB: model.package.sizeGB) {
                    Text("\(Price.words(each)) a GB").font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                }
            } else {
                Text("Not known").font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                Button { open(.change) } label: {
                    Text("Type it").font(.caption2.weight(.medium)).foregroundStyle(clay.ink(scheme))
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(clay.pale(scheme), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("tilePriceType")
            }
        }
        .padding(.horizontal, 9).padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: 56, maxHeight: .infinity, alignment: .topLeading)
        .background(clay.pale(scheme), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityIdentifier("tilePrice")
    }

    // MARK: Filled in from Vodafone's texts

    @ViewBuilder private var fromTexts: some View {
        if let date = model.package.textDate {
            VStack(alignment: .leading, spacing: 3) {
                let plan = model.package.plan.map { " \u{00B7} \($0)" } ?? ""
                Text("Filled in from Vodafone\u{2019}s text of \(Self.day(date, weekday: false))\(plan)")
                    .font(.caption.weight(.medium)).foregroundStyle(hue.ink(scheme))
                    .accessibilityIdentifier("cardFromTexts")
                if !model.textNotes.isEmpty {
                    Text("What the texts changed").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(Array(model.textNotes.prefix(4).enumerated()), id: \.offset) { _, note in
                        Text(note).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .accessibilityIdentifier("cardTextNotes")
        }
    }

    private func tile(_ name: String, _ value: String, _ note: String?, _ h: Hue, _ id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.caption2.weight(.semibold)).foregroundStyle(h.ink(scheme))
            Text(value).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
            if let note { Text(note).font(.caption2).foregroundStyle(.secondary).lineLimit(2) }
        }
        .padding(.horizontal, 9).padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: 56, maxHeight: .infinity, alignment: .topLeading)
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

    /// The panel's "Change…" after a new SIM card was found opens the form straight away.
    private func takeAsk() {
        guard model.askChange else { return }
        model.askChange = false
        open(.change)
    }

    private func open(_ kind: FormKind) {
        sizeText = gbText(model.package.sizeGB)
        daysText = kind == .start ? "28" : "\(model.package.days)"
        firstDay = Date()
        usedText = kind == .start ? "0" : gbText(Double(model.package.extraBytes) / DataPackage.bytesPerGB)
        costText = kind == .start ? "" : (model.package.cost.map { String(format: "%.2f", $0) } ?? "")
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
            field("Price", unit: "\u{20AC} (optional)") {
                TextField("15", text: $costText).accessibilityIdentifier("cardPrice")
            }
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
        let costTrim = costText.trimmingCharacters(in: .whitespaces)
        var cost: Double?
        if !costTrim.isEmpty {
            guard let value = number(costTrim) else { hint = "Price: type a number of euros, or leave it empty."; return }
            cost = value
        }
        if form == .start {
            model.startPackage(sizeGB: size, days: days, startDay: DayKey.of(firstDay), alreadyUsedGB: used, cost: cost)
        } else {
            model.editPackage(sizeGB: size, days: days, alreadyUsedGB: used, cost: cost)
        }
        hint = nil
        form = nil
    }

    // MARK: Past cards

    private func range(_ card: PastCard) -> String {
        "\(Self.day(DayKey.date(card.startDay), weekday: false)) \u{2013} \(Self.day(DayKey.date(card.lastDay), weekday: false))"
    }

    private var summaryLine: String? {
        let last = Array(model.pastCards.prefix(3))
        let priced = last.filter { ($0.cost ?? 0) > 0 }
        guard !priced.isEmpty else { return nil }
        let average = priced.compactMap(\.cost).reduce(0, +) / Double(priced.count)
        let spanDays = priced.map { card -> Int in
            guard let a = DayKey.date(card.startDay), let b = DayKey.date(card.lastDay) else { return PackageFromTexts.packageDays }
            return max(1, (Calendar.current.dateComponents([.day], from: a, to: b).day ?? 0) + 1)
        }
        let days = Int((Double(spanDays.reduce(0, +)) / Double(spanDays.count)).rounded())
        var parts: [String] = []
        if let month = Price.perMonth(cost: average, days: days) { parts.append("\(Price.words(month)) a month on average") }
        let totalGB = priced.reduce(0) { $0 + $1.sizeGB }
        if let each = Price.perGB(cost: priced.compactMap(\.cost).reduce(0, +), sizeGB: totalGB) { parts.append("\(Price.words(each)) a GB") }
        guard !parts.isEmpty else { return nil }
        return "Last \(last.count) cards: " + parts.joined(separator: " \u{00B7} ")
    }

    private var pastCardsSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Past cards").font(.headline).foregroundStyle(slate.ink(scheme))
            if model.pastCards.isEmpty {
                Text("No past cards yet. When this card ends and the next one begins, it is kept here.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("pastCardsEmpty")
            } else {
                ForEach(model.pastCards) { pastRow($0) }
                if let line = summaryLine {
                    Text(line).font(.callout.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("pastCardsSummary")
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(slate.pale(scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityIdentifier("pastCards")
    }

    private func pastRow(_ card: PastCard) -> some View {
        let used = Double(card.usedBytes) / DataPackage.bytesPerGB
        let share = card.sizeGB > 0 ? min(used / card.sizeGB, 1) : 0
        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(range(card)).font(.callout.weight(.semibold))
                if let cost = card.cost {
                    Text(Price.words(cost) + (Price.perGB(cost: cost, sizeGB: card.sizeGB).map { " \u{00B7} \(Price.words($0)) a GB" } ?? ""))
                        .font(.callout)
                }
                Spacer(minLength: 0)
                if pricing != card.startDay {
                    Button { pricing = card.startDay; priceText = card.cost.map { String(format: "%.2f", $0) } ?? "" } label: {
                        Text("Price").font(.caption.weight(.medium)).foregroundStyle(clay.ink(scheme))
                            .padding(.horizontal, 8).padding(.vertical, 2)
                            .background(clay.pale(scheme), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityIdentifier("pastPrice-\(card.startDay)")
                }
            }
            Text(card.sizeGB > 0
                 ? "\(String(format: "%.1f", used)) GB of \(Words.size(card.sizeGB))"
                 : "\(Words.data(card.usedBytes)) used")
                .font(.callout)
            if card.sizeGB > 0 {
                ZStack(alignment: .leading) {
                    Capsule().fill(slate.ink(scheme).opacity(0.18))
                    GeometryReader { g in Capsule().fill(slate.card(scheme)).frame(width: g.size.width * share) }
                }
                .frame(height: 5)
            }
            if let plan = card.plan { Text(plan).font(.caption).foregroundStyle(.secondary) }
            if pricing == card.startDay {
                HStack(spacing: 8) {
                    Text("Price").font(.callout)
                    TextField("15", text: $priceText).textFieldStyle(.roundedBorder).frame(width: 80)
                        .accessibilityIdentifier("pastPriceField")
                    Text("\u{20AC}").font(.caption).foregroundStyle(.secondary)
                    AppButton(title: "Cancel", hue: slate, full: false, id: "pastPriceCancel") { pricing = nil }
                        .keyboardShortcut(.cancelAction)
                    AppButton(title: "Save", hue: slate, id: "pastPriceSave") {
                        let trim = priceText.trimmingCharacters(in: .whitespaces)
                        model.setCost(trim.isEmpty ? nil : number(trim), forPastCard: card.startDay)
                        pricing = nil
                    }
                }
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(scheme == .dark ? Color.white.opacity(0.07) : Color.white, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityIdentifier("pastCard-\(card.startDay)")
    }

    /// "15.00 € on 19 Dec 2025, 5.00 € and 10.00 € on 23 Nov 2026": the top-ups Vodafone's texts show, built
    /// from the messages themselves; nil when there are none.
    private var topUpsSeen: String? {
        var items: [(euros: Double, day: String)] = []
        for item in OperatorTexts.all(model.messages) {
            if case .topUp(let euros, let day) = item.says { items.append((euros, day)) }
            if items.count == 4 { break }
        }
        guard !items.isEmpty else { return nil }
        var order: [String] = []
        for item in items.reversed() where !order.contains(item.day) { order.append(item.day) }
        let groups = order.map { day -> String in
            let amounts = items.reversed().filter { $0.day == day }.map { Price.words($0.euros) }
            let joined = amounts.count > 1 ? amounts.dropLast().joined(separator: ", ") + " and " + amounts.last! : amounts[0]
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US")
            f.dateFormat = "d MMM yyyy"
            return joined + " on " + (DayKey.date(day).map { f.string(from: $0) } ?? day)
        }
        return "Vodafone\u{2019}s texts on this card show top-ups that went through: " + groups.joined(separator: ", ") + "."
    }

    // MARK: Topping up

    private var topUp: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(RefillFacts.topUpTitle).font(.headline).foregroundStyle(Palette.messages.ink(scheme))
            if let seen = topUpsSeen {
                Text(seen).font(.callout.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("cardTopUpsSeen")
            }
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
