import NaturalLanguage
import SwiftUI
import SimCardCore
#if canImport(Translation)
import Translation
#endif

/// The Messages page: the SIM card's text messages, newest first, and a small form to write one.
struct MessagesView: View {
    @ObservedObject var model: AppModel
    var scrolls = true

    private enum SendState: Equatable { case none, sending, sent, problem(String) }

    @State private var writing = false
    @State private var number = ""
    @State private var text = ""
    @State private var sendState: SendState = .none
    @State private var hint: String?
    @State private var confirming: String?
    @State private var englishFailed = false
    #if canImport(Translation)
    @State private var translationConfig: TranslationSession.Configuration?
    #endif
    @Environment(\.colorScheme) private var scheme

    private let hue = Palette.messages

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
        .onAppear { model.loadMessages(); startEnglish() }
        .onChange(of: pendingKey) { _, _ in startEnglish() }
        #if canImport(Translation)
        .translationTask(translationConfig) { session in
            let pending = pendingEnglish
            guard !pending.isEmpty else { return }
            do {
                let requests = pending.map { TranslationSession.Request(sourceText: $0.text, clientIdentifier: $0.id) }
                let responses = try await session.translations(from: requests)
                for response in responses {
                    if let id = response.clientIdentifier { model.translations[id] = response.targetText }
                }
                englishFailed = false
            } catch {
                englishFailed = true
            }
        }
        #endif
    }

    // MARK: English texts (translated on this Mac)

    /// A text that should also be shown in English: the operator's, or one that reads as Spanish.
    private func wantsEnglish(_ m: TextMessage) -> Bool {
        guard m.incoming, !m.text.isEmpty else { return false }
        if OperatorTexts.isOperator(m.number) { return true }
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(m.text)
        return recognizer.dominantLanguage == .spanish
    }

    private var pendingEnglish: [TextMessage] {
        model.messages.filter { wantsEnglish($0) && model.translations[$0.id] == nil }
    }

    private var pendingKey: String { pendingEnglish.map(\.id).joined(separator: ",") }

    /// Asks for the translation of the texts that have none yet (one batch).
    private func startEnglish() {
        #if canImport(Translation)
        guard model.live, !pendingEnglish.isEmpty else { return }
        if translationConfig == nil {
            translationConfig = TranslationSession.Configuration(source: Locale.Language(identifier: "es"),
                                                                 target: Locale.Language(identifier: "en"))
        } else {
            translationConfig?.invalidate()
        }
        #endif
    }

    private var englishNote: some View {
        HStack(spacing: 8) {
            Text("English is not available yet: the Mac may ask to download the Spanish language once.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            AppButton(title: "Try again", hue: hue, full: false, id: "messagesEnglishRetry") {
                englishFailed = false
                startEnglish()
            }
        }
        .accessibilityIdentifier("messagesEnglishNote")
    }

    private var loggedIn: Bool { model.reading?.loggedIn == true }

    private var page: some View {
        VStack(alignment: .leading, spacing: 10) {
            head
            if !loggedIn {
                notLoggedIn
            } else {
                if englishFailed { englishNote }
                actions
                if writing { form }
                if model.messages.isEmpty {
                    Text("No text messages on this SIM card.")
                        .font(.callout).foregroundStyle(.secondary)
                        .accessibilityIdentifier("messagesEmpty")
                } else {
                    VStack(spacing: 6) {
                        ForEach(model.messages) { row($0) }
                    }
                }
            }
        }
    }

    // MARK: Head

    private var head: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Text messages").font(.headline)
                Text(model.unread == 0 ? "none new" : "\(model.unread) new")
                    .font(.headline)
                    .padding(.horizontal, 7).padding(.vertical, 1)
                    .background(Color.white.opacity(0.22), in: Capsule())
                    .accessibilityIdentifier("messagesUnread")
            }
            Text(readLine).font(.caption).opacity(0.9)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(hue.card(scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var readLine: String {
        if model.messagesBusy { return "Reading\u{2026}" }
        guard let at = model.messagesReadAt else { return "Not read yet" }
        return "Last read " + Self.time(at)
    }

    private static func time(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = Calendar.current.isDateInToday(date) ? "'today' HH:mm" : "EEE d MMM HH:mm"
        return f.string(from: date)
    }

    private static func when(_ date: Date?) -> String {
        guard let date else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "EEE d MMM HH:mm"
        return f.string(from: date)
    }

    // MARK: Not logged in

    private var notLoggedIn: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Type the modem\u{2019}s password in Settings to read the messages.").font(.callout)
            AppButton(title: "Open Settings", hue: hue, id: "messagesOpenSettings") { model.showSettings() }
        }
    }

    // MARK: Buttons

    private var actions: some View {
        HStack(spacing: 8) {
            if !writing {
                AppButton(title: "Write a message", hue: hue, id: "messagesWrite") {
                    sendState = .none; hint = nil; writing = true
                }
            }
            AppButton(title: "Read again", hue: hue, full: false, id: "messagesReadAgain") { model.loadMessages() }
        }
    }

    // MARK: Write a message

    private var form: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Write a message").font(.callout.weight(.semibold)).foregroundStyle(hue.ink(scheme))
            HStack(spacing: 8) {
                Text("To").font(.callout).frame(width: 34, alignment: .leading)
                TextField("Number, for example +34 600 000 000", text: $number)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("messagesTo")
            }
            HStack(alignment: .top, spacing: 8) {
                Text("Text").font(.callout).frame(width: 34, alignment: .leading).padding(.top, 4)
                TextField("The message", text: $text, axis: .vertical)
                    .lineLimit(3...6)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("messagesText")
            }
            Text(countLine).font(.caption).foregroundStyle(.secondary)
                .accessibilityIdentifier("messagesCount")
            if let hint {
                Text(hint).font(.caption).foregroundStyle(Palette.needsYou.ink(scheme))
            }
            switch sendState {
            case .sent:
                Text("Sent").font(.callout.weight(.medium)).foregroundStyle(hue.ink(scheme))
                    .accessibilityIdentifier("messagesSent")
            case .problem(let line):
                Text(line).font(.callout).foregroundStyle(Palette.needsYou.ink(scheme))
                    .accessibilityIdentifier("messagesSendProblem")
            case .sending:
                Text("Sending\u{2026}").font(.callout).foregroundStyle(.secondary)
            case .none:
                EmptyView()
            }
            HStack(spacing: 8) {
                AppButton(title: sendState == .sent ? "Done" : "Cancel", hue: hue, full: false, id: "messagesCancel") {
                    writing = false; hint = nil; sendState = .none
                    number = ""; text = ""
                }
                .keyboardShortcut(.cancelAction)
                AppButton(title: "Send", hue: hue, id: "messagesSend") { send() }
            }
        }
        .padding(10)
        .background(hue.pale(scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    /// "42 characters · 1 message" (160 per message for plain letters, 70 with other letters; longer ones are
    /// sent in parts of 153 or 67).
    private var countLine: String {
        let count = text.count
        let plain = Messages.isGSM7(text)
        let single = plain ? 160 : 70
        let part = plain ? 153 : 67
        let parts = count == 0 ? 0 : (count <= single ? 1 : (count + part - 1) / part)
        let kind = plain ? "plain letters" : "has other letters, so 70 to a message"
        return "\(count) characters \u{00B7} \(parts) \(parts == 1 ? "message" : "messages") \u{00B7} \(kind)"
    }

    private func send() {
        let to = number.trimmingCharacters(in: .whitespaces)
        if to.isEmpty { hint = "Type the number first."; return }
        if text.isEmpty { hint = "Type the text first."; return }
        guard sendState != .sending else { return }
        hint = nil
        sendState = .sending
        model.sendMessage(to: to, text: text) { done in
            DispatchQueue.main.async {
                if done { sendState = .sent; text = "" }
                else { sendState = .problem(model.problem ?? "The modem did not take the message.") }
            }
        }
    }

    // MARK: One message

    private func row(_ m: TextMessage) -> some View {
        let isNew = m.incoming && m.unread
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(m.number.isEmpty ? "Unknown sender" : m.number).font(.callout.weight(.semibold))
                Text(Self.when(m.date)).font(.caption).foregroundStyle(.secondary)
                if isNew {
                    HStack(spacing: 4) {
                        Circle().fill(hue.ink(scheme)).frame(width: 8, height: 8)
                        Text("new").font(.caption.weight(.semibold)).foregroundStyle(hue.ink(scheme))
                    }
                    .accessibilityElement(children: .combine)
                } else if !m.incoming {
                    Text(m.isDraft ? "draft" : "sent").font(.caption).foregroundStyle(.secondary)
                }
            }
            if let english = model.translations[m.id], wantsEnglish(m) {
                Text(m.text).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                (Text("English ").font(.caption.weight(.semibold)).foregroundColor(hue.ink(scheme)) + Text(english).font(.callout))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("messageEnglish-\(m.id)")
            } else {
                Text(m.text).font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            if confirming == m.id {
                HStack(spacing: 8) {
                    Text("Delete this message? It cannot be brought back.").font(.caption)
                        .foregroundStyle(Palette.danger.ink(scheme))
                    AppButton(title: "Cancel", hue: hue, full: false, id: "messageDeleteCancel-\(m.id)") { confirming = nil }
                        .keyboardShortcut(.cancelAction)
                    AppButton(title: "Delete", hue: Palette.danger, id: "messageDeleteYes-\(m.id)") {
                        confirming = nil
                        model.deleteMessages([m.id])
                    }
                }
            } else {
                Button { confirming = m.id } label: {
                    Text("Delete").font(.caption.weight(.medium)).foregroundStyle(Palette.danger.ink(scheme))
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(Palette.danger.pale(scheme), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .buttonStyle(PressStyle())
                .accessibilityIdentifier("messageDelete-\(m.id)")
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(scheme == .dark ? Color.white.opacity(0.07) : Color.white, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(isNew ? hue.ink(scheme).opacity(0.5) : Color.clear, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture { if isNew { model.markRead([m.id]) } }
        .accessibilityIdentifier("message-\(m.id)")
    }
}
