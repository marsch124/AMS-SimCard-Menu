import SwiftUI
import SimCardCore

/// The Balance code page: send a short operator code such as *134# and read the answer here.
struct BalanceCodeView: View {
    @ObservedObject var model: AppModel
    var scrolls = true

    @State private var code = ""
    @State private var reply = ""
    @State private var hint: String?
    @State private var sentBefore: [String] = BalanceCodeView.loadSent()
    @Environment(\.colorScheme) private var scheme

    private let hue = Palette.messages
    private static let key = "sentCodes"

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

    private var page: some View {
        VStack(alignment: .leading, spacing: 10) {
            head
            Text("A balance code is a short code such as *134# that you send to the operator. The answer comes back here in a few seconds. It costs nothing.")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            sendRow
            readyMade
            if let hint {
                Text(hint).font(.caption).foregroundStyle(Palette.needsYou.ink(scheme))
            }
            if model.codeBusy {
                Text("Waiting for the operator\u{2026}").font(.callout.weight(.medium))
                    .foregroundStyle(hue.ink(scheme))
                    .accessibilityIdentifier("codeBusy")
            }
            if let answer = model.codeAnswer {
                Text(answer).font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(10)
                    .background(scheme == .dark ? Color.white.opacity(0.07) : Color.white, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(hue.ink(scheme).opacity(0.4), lineWidth: 1))
                    .accessibilityIdentifier("codeAnswer")
            }
            if model.codeNeedsReply { replyRow }
            if let problem = model.codeProblem {
                Text(problem).font(.callout).foregroundStyle(Palette.needsYou.ink(scheme))
                    .accessibilityIdentifier("codeProblem")
            }
            if !sentBefore.isEmpty { before }
        }
    }

    private var head: some View {
        HStack(spacing: 8) {
            MarkView(mark: .code, size: 18)
            Text("Balance code").font(.headline)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(hue.card(scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var sendRow: some View {
        HStack(spacing: 8) {
            TextField("Code, for example *134#", text: $code)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 260)
                .accessibilityIdentifier("codeField")
                .onSubmit { sendTyped() }
            AppButton(title: "Send", hue: hue, id: "codeSend") { sendTyped() }
        }
    }

    private var readyMade: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                AppButton(title: "Balance *134#", hue: hue, full: false, id: "codeBalance") { sendReady("*134#") }
                AppButton(title: "Data left *131#", hue: hue, full: false, id: "codeDataLeft") { sendReady("*131#") }
            }
            Text("These two codes are what other Vodafone Spain customers report. Vodafone\u{2019}s own pages do not list them, so they may not work on your card.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var replyRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("The operator waits for your answer.").font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                TextField("Your reply", text: $reply)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 260)
                    .accessibilityIdentifier("codeReplyField")
                    .onSubmit { sendReply() }
                AppButton(title: "Reply", hue: hue, id: "codeReply") { sendReply() }
                AppButton(title: "End", hue: hue, full: false, id: "codeEnd") { model.endCode() }
            }
        }
    }

    private var before: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Sent before").font(.caption.weight(.semibold)).foregroundStyle(hue.ink(scheme))
            HStack(spacing: 6) {
                ForEach(sentBefore.prefix(10), id: \.self) { old in
                    AppButton(title: old, hue: hue, full: false, id: "codeBefore-\(old)") {
                        code = old
                        send(old, remember: true)
                    }
                }
            }
        }
    }

    // MARK: Doing

    private func sendTyped() {
        let typed = code.trimmingCharacters(in: .whitespaces)
        if typed.isEmpty { hint = "Type a code first."; return }
        send(typed, remember: true)
    }

    private func sendReady(_ ready: String) {
        code = ready
        send(ready, remember: false)
    }

    private func send(_ value: String, remember: Bool) {
        hint = nil
        if remember { Self.remember(value, in: &sentBefore) }
        model.sendCode(value)
    }

    private func sendReply() {
        let typed = reply.trimmingCharacters(in: .whitespaces)
        if typed.isEmpty { hint = "Type your reply first."; return }
        hint = nil
        model.replyCode(typed)
        reply = ""
    }

    private static func loadSent() -> [String] {
        UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    /// The last 10 codes he typed himself, newest first, each once.
    private static func remember(_ value: String, in list: inout [String]) {
        list.removeAll { $0 == value }
        list.insert(value, at: 0)
        list = Array(list.prefix(10))
        UserDefaults.standard.set(list, forKey: key)
    }
}
