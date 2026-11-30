import AppKit
import Combine
import SwiftUI
import SimCardCore

/// The item in the menu bar: the hand-drawn SIM card and nothing beside it (his pick 1, 27 Nov 2026), and the
/// panel under it. Blue = the internet is up, amber = something needs you, grey = off or no answer.
final class StatusItemController: NSObject, NSPopoverDelegate {
    private var item: NSStatusItem!
    private var placeTimer: Timer?
    /// Since when the item has been out of sight (nil while it is seen).
    private var unseenSince: Date?
    private var repairing = false
    private let popover = NSPopover()
    private let model: AppModel
    private var bag = Set<AnyCancellable>()
    private var drawnLook: MarkLook?
    /// The app that had the keyboard when the panel opened; it gets it back when the panel closes.
    private var previousApp: NSRunningApplication?
    private var outsideClicks: Any?
    private let openSettingsAction: () -> Void

    static let autosaveName = "simCardMenu"
    static let placeKey = "NSStatusItem Preferred Position \(autosaveName)"

    init(model: AppModel, openSettings: @escaping () -> Void) {
        self.model = model
        self.openSettingsAction = openSettings
        super.init()
        popover.behavior = .transient
        popover.delegate = self
        let host = NSHostingController(rootView: PanelView(model: model, openSettings: { [weak self] in
            self?.popover.performClose(nil)
            openSettings()
        }, close: { [weak self] in
            self?.popover.performClose(nil)
        }))
        // The panel grows and shrinks with its sessions and stays under the menu bar.
        host.sizingOptions = [.preferredContentSize]
        // The panel opens without coming to the front, so its very first click must already count
        // (by default a first click only wakes a window up).
        if let viewClass = object_getClass(host.view) {
            let always: @convention(block) (AnyObject, NSEvent?) -> Bool = { _, _ in true }
            class_replaceMethod(viewClass, #selector(NSView.acceptsFirstMouse(for:)), imp_implementationWithBlock(always), "B@:@")
        }
        popover.contentViewController = host
        // The very first start: a place in sight, not behind the notch where a new item would land.
        if UserDefaults.standard.object(forKey: Self.placeKey) == nil {
            UserDefaults.standard.set(BarPlace.home, forKey: Self.placeKey)
        }
        makeItem()
        let placeTimer = Timer(timeInterval: 5, repeats: true) { [weak self] _ in self?.keepInSight() }
        placeTimer.tolerance = 1
        RunLoop.main.add(placeTimer, forMode: .common)
        self.placeTimer = placeTimer
        // Every redraw of a menu bar item costs the Mac a little, so it is drawn only when it turns from
        // green to grey or back; the words under the pointer follow every reading.
        model.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.redraw(force: false) }
            .store(in: &bag)
        redraw(force: true)
        // Lets a check from outside open the panel, so the real thing can be photographed.
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(toggle),
                                                            name: Notification.Name("com.schabbauer.AMSSimCardMenu.togglePanel"), object: nil)
    }

    private func makeItem() {
        // The new item gets its name before the old one (after a repair) is let go:
        // letting go of an old item whose name is not in use any more makes the Mac forget the saved place.
        let fresh = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        fresh.autosaveName = Self.autosaveName
        item = fresh
        if let button = item.button {
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageOnly
            button.setAccessibilityIdentifier("simCardMenuStatusItem")
        }
    }

    /// The Mac can move the item's saved place to the far left of the bar, where it is out of sight
    /// (behind the notch or in AMS Tidy Bar's hidden part). After 10 seconds unseen it goes back.
    private func keepInSight() {
        guard !repairing else { return }
        guard !popover.isShown else { unseenSince = nil; return }
        let visible = item.button?.window?.occlusionState.contains(.visible) == true
        if visible { unseenSince = nil } else if unseenSince == nil { unseenSince = Date() }
        let saved = (UserDefaults.standard.object(forKey: Self.placeKey) as? NSNumber)?.doubleValue
        let unseen = unseenSince.map { Date().timeIntervalSince($0) } ?? 0
        guard BarPlace.needsRepair(saved: saved, visible: visible, unseenSeconds: unseen) else { return }
        Diary.note("The menu bar item was out of sight (saved place \(Int(saved ?? 0))); putting it back")
        NSStatusBar.system.removeStatusItem(item)
        repairing = true
        unseenSince = nil
        // The Mac forgets a removed item's place a moment after removing it; write the place after that.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self else { return }
            // Let go of the old item first: that is when the Mac forgets its place.
            autoreleasepool { self.item = nil }
            UserDefaults.standard.set(BarPlace.home, forKey: Self.placeKey)
            self.makeItem()
            self.repairing = false
            self.redraw(force: true)
        }
    }

    /// A left click opens the panel; a right click or control-click shows the short menu.
    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            if popover.isShown { popover.performClose(nil) }
            item.menu = makeMenu()
            item.button?.performClick(nil)
            item.menu = nil
        } else {
            toggle()
        }
    }

    /// For checks: the right-click menu, closed again by itself after four seconds.
    func showMenuForCheck() {
        let menu = makeMenu()
        let close = Timer(timeInterval: 4, repeats: false) { _ in menu.cancelTracking() }
        RunLoop.main.add(close, forMode: .common)
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    /// Titles of the right-click menu, in order (a separator between the second and the third, and another before the last).
    static let rightMenuTitles = ["Open the SimCard window", "Read the modem now", "Settings\u{2026}", "Quit AMS SimCard Menu"]

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        let t = Self.rightMenuTitles
        let open = NSMenuItem(title: t[0], action: #selector(rightOpen), keyEquivalent: "")
        open.setAccessibilityIdentifier("simCardMenuRightOpen")
        let refresh = NSMenuItem(title: t[1], action: #selector(rightRefresh), keyEquivalent: "")
        refresh.setAccessibilityIdentifier("simCardMenuRightRefresh")
        let settings = NSMenuItem(title: t[2], action: #selector(rightSettings), keyEquivalent: "")
        settings.setAccessibilityIdentifier("simCardMenuRightSettings")
        // 0.4.2: every menu bar app's right-click menu ends in a separator and Quit.
        let quit = NSMenuItem(title: t[3], action: #selector(rightQuit), keyEquivalent: "")
        quit.setAccessibilityIdentifier("simCardMenuRightQuit")
        for entry in [open, refresh, .separator(), settings, .separator(), quit] {
            entry.target = self
            menu.addItem(entry)
        }
        return menu
    }

    @objc private func rightOpen() { model.showWindow(.graphs) }
    @objc private func rightRefresh() { model.readNow() }
    @objc private func rightSettings() { openSettingsAction() }
    @objc private func rightQuit() { NSApp.terminate(nil) }

    /// Opens the panel if it is not open (0.3: the app opened again, e.g. by Deck Mate's SIM key).
    func show() {
        if !popover.isShown { toggle() }
    }

    /// Opens or closes the panel. The panel does not come to the front: the app you work in keeps the keyboard.
    @objc func toggle() {
        if popover.isShown {
            popover.performClose(nil)
        } else if let button = item.button, button.window != nil {
            let front = NSWorkspace.shared.frontmostApplication
            previousApp = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : front
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            model.panelOpen = popover.isShown
            guard popover.isShown, outsideClicks == nil else { return }
            // Not in front, the panel does not hear about clicks elsewhere by itself.
            outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                self?.popover.performClose(nil)
            }
        }
    }

    func popoverDidClose(_ notification: Notification) {
        model.panelOpen = false
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
        // A click in the panel brought this app to the front: hand the keyboard back, unless Settings is open.
        let ownWindowOpen = NSApp.windows.contains { $0.isVisible && $0.styleMask.contains(.titled) }
        if NSApp.isActive, !ownWindowOpen { previousApp?.activate() }
        previousApp = nil
    }

    private func redraw(force: Bool) {
        guard let button = item?.button else { return }
        let words = model.hoverWords
        if button.toolTip != words { button.toolTip = words }
        button.setAccessibilityLabel(words.replacingOccurrences(of: "\n", with: ". "))
        let look = MarkLook(model.mark, charging: model.reachable && model.reading?.charging == true)
        guard force || drawnLook != look else { return }
        drawnLook = look
        button.image = Self.image(look)
    }

    /// The SIM card for the menu bar. Its colour settles when the Mac draws it, so one picture is right by day
    /// and by night.
    /// 0.1.2 (his ask "a tad smaller with less padding and the lines lighter"): the card is 13.5 points tall
    /// (was 15), the picture is only as wide as the card (11 points, was 19), and the line is 1.3 points (was 1.66).
    static let markHeight: CGFloat = 13.5
    static let lineWidth: CGFloat = 1.3
    /// The card's outline on the 24-point grid of the drawing: x 6 to 19, y 2.5 to 21.5.
    private static let cardBox = CGRect(x: 6, y: 2.5, width: 13, height: 19)

    static var imageSize: NSSize {
        let scale = markHeight / cardBox.height
        return NSSize(width: (cardBox.width * scale + lineWidth + 0.5).rounded(.up), height: 18)
    }

    static func image(_ look: MarkLook) -> NSImage {
        let size = imageSize
        let image = NSImage(size: size, flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let colour: NSColor
            switch look.tone {
            case .fine: colour = Palette.data.nsInk
            case .needsYou: colour = Palette.needsYou.nsInk
            case .off: colour = Palette.greyNS
            }
            let scale = markHeight / cardBox.height
            // The grid placed so the card's middle sits in the middle of the picture (y points up here).
            let grid = CGRect(x: rect.midX - cardBox.midX * scale, y: rect.midY - (24 - cardBox.midY) * scale,
                              width: 24 * scale, height: 24 * scale)
            // While the modem charges, a lightning bolt stands where the chip is (0.1.3, his ask).
            (look.charging ? Mark.simCharging : Mark.simCard).draw(in: grid, color: colour, context: context, stroke: lineWidth / scale)
            return true
        }
        image.isTemplate = false
        return image
    }
}

/// The looks of the mark in the menu bar: blue, amber or grey, each with the chip or, while the modem charges,
/// with a lightning bolt.
struct MarkLook: Equatable {
    enum Tone: Equatable { case fine, needsYou, off }
    var tone: Tone
    var charging = false

    static let fine = MarkLook(tone: .fine)
    static let needsYou = MarkLook(tone: .needsYou)
    static let off = MarkLook(tone: .off)

    init(tone: Tone, charging: Bool = false) {
        self.tone = tone
        self.charging = charging
    }

    init(_ state: MarkState, charging: Bool) {
        switch state {
        case .fine: tone = .fine
        case .needsYou: tone = .needsYou
        case .off: tone = .off
        }
        self.charging = charging
    }
}
