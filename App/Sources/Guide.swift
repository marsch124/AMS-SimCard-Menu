import Foundation

/// A part of How it works: a picture of the real screen (or the drawn menu bar marks) and a few short lines.
struct GuideSection: Identifiable {
    let id = UUID()
    let title: String
    /// "panel" shows guide-panel-day.png by day and guide-panel-night.png by night.
    var picture: String? = nil
    /// Numbered circles on the picture, at a place in the picture's own points.
    var marks: [GuideMark] = []
    /// The four menu bar marks, drawn, with a word under each.
    var menuBarMarks = false
    let lines: [GuideLine]
}
struct GuideMark { let n: Int; let x: CGFloat; let y: CGFloat; init(_ n: Int, _ x: CGFloat, _ y: CGFloat) { self.n = n; self.x = x; self.y = y } }
/// One line of a part; with a number when it belongs to a numbered circle on the picture.
struct GuideLine: Identifiable { let id = UUID(); let n: Int?; let text: String }
struct Release: Identifiable { let id = UUID(); let version: String; let date: String; let items: [String] }
/// What is drawn next to a sign's meaning.
enum SignKind { case simBlue, simAmber, simGrey, simCharging, arrowBetter, arrowWorse, mustard, blue, purple, green, pink, orange, indigo, brown, amber, red, grey, dotNew, slimBar, levelLine, graphGap, buttonFull, buttonPale, mapPin, mapRing, guideNumber }
struct GuideSign: Identifiable { let id = UUID(); let kind: SignKind; let name: String; let meaning: String }

enum Guide {
    // 0.4, his ask: "No human can read this stuff". Each part is a picture of the real screen
    // (invented values, made by Tools/guide-pictures.py) and a few lines of one sentence each.
    // Every detail that left the guide is in Docs/SPEC.md.
    static let howItWorks: [GuideSection] = [
        GuideSection(title: "The SIM card in the menu bar", menuBarMarks: true, lines: [
            L("Your pocket modem lives in the menu bar as a small SIM card. Its colour is the message."),
            L("Blue: the mobile internet is up and nothing needs you."),
            L("Golden yellow: something needs you. Rest the pointer on it to read what."),
            L("Grey: no mobile internet, or the modem does not answer."),
            L("A lightning bolt in the card: the modem is charging."),
            L("Click it for the panel. Right-click it for a short menu: open the window, read the modem, Settings, Quit."),
        ]),
        GuideSection(title: "The panel", picture: "panel",
                     marks: [GuideMark(1, 12, 44), GuideMark(2, 12, 175), GuideMark(3, 12, 299), GuideMark(4, 12, 389), GuideMark(5, 274, 24)],
                     lines: [
            N(1, "The data card: what is left of your package, and how the days go."),
            N(2, "Four tiles: signal, battery, speed and devices. Click one to see more."),
            N(3, "Four buttons: internet, Wi-Fi, restart and turn off. Restart and turn off ask first."),
            N(4, "The pages of the SimCard window: messages, codes, new card, graphs, map, devices."),
            N(5, "The gear opens Settings."),
        ]),
        GuideSection(title: "The data card", picture: "datacard",
                     marks: [GuideMark(1, 124, 44), GuideMark(2, 1, 84), GuideMark(3, 200, 68), GuideMark(4, 250, 50), GuideMark(5, 258, 13), GuideMark(6, 226, 106)],
                     lines: [
            N(1, "Data left, and the size of your package."),
            N(2, "The day of the package, and what you may use each day so it lasts."),
            N(3, "The white line is what you used so far. The dot is now."),
            N(4, "The dashed line is your pace so far, carried on to the last day."),
            N(5, "A golden yellow date: at this pace the data runs out that day, before the card ends."),
            N(6, "The same in words."),
        ]),
        GuideSection(title: "When something needs you", picture: "needsyou", lines: [
            L("A golden yellow line at the top of the panel says what, in words."),
            L("The battery is low: 1 bar of 4 or less, or 20 % or less."),
            L("80 % of the package is used, or the card ends in 3 days or less."),
            L("Today used more than a day may, so the rest would not last."),
            L("The modem\u{2019}s password is missing or wrong, or the SIM card is not ready."),
        ]),
        GuideSection(title: "New card every 28 days", picture: "newcard", lines: [
            L("The New card page counts the 28 days of your card: used, left, and what a day may use."),
            L("Further down: \u{201C}New card day, step by step\u{201D}, from the shop to the internet."),
            L("\u{201C}Start new package\u{2026}\u{201D} starts the count again. \u{201C}Change this package\u{2026}\u{201D} fixes size, days, used or price."),
            L("Past cards: every old card, with what it cost and what one GB cost."),
            L("At the end: the other ways to top up, each with where the fact comes from."),
        ]),
        GuideSection(title: "A new SIM card or a new modem", picture: "newsim", lines: [
            L("The app notices a new SIM card or a new modem by itself, and says so in a blue note."),
            L("New SIM card: the old card goes to Past cards, and a new package starts with the last card\u{2019}s size."),
            L("New modem: the count goes on, and nothing is counted twice."),
            L("\u{201C}Change\u{2026}\u{201D} sets the size by hand. \u{201C}OK\u{201D} hides the note."),
            L("If it ever missed one: Settings, \u{201C}Changed the modem or the SIM card?\u{201D}."),
        ]),
        GuideSection(title: "Messages and Vodafone\u{2019}s texts", picture: "messages", lines: [
            L("The text messages in the modem. A new one has an indigo dot."),
            L("A Spanish text gets an English line under it, translated on this Mac."),
            L("Vodafone\u{2019}s texts fill in your package by themselves: size, last day, share used, price."),
            L("From those texts the count only goes up, never down."),
            L("\u{201C}Write a message\u{201D} sends a text. \u{201C}Delete\u{201D} asks first."),
            L("The Balance code page sends a code such as *134# and shows the answer."),
        ]),
        GuideSection(title: "Graphs", picture: "graphs", lines: [
            L("Data used: one bar a day. The dashed line is an even share for one day."),
            L("Today\u{2019}s bar turns golden yellow when today used too much."),
            L("Data per hour: the last 24 hours."),
            L("Speed: the last 15 minutes. Signal: 6 hours, higher is better. Battery: 24 hours."),
            L("A gap with \u{201C}no readings\u{201D}: the Mac slept or the app was off."),
        ]),
        GuideSection(title: "Map", picture: "map", lines: [
            L("Where the Mac used the modem, only while \u{201C}Note places\u{201D} is on in Settings."),
            L("The bigger the brown pin, the more data used there."),
            L("The purple figure is the average signal at that place."),
            L("A ring around a pin is where the Mac is now. Places stay on this Mac."),
        ]),
        GuideSection(title: "Best spot and speed test", picture: "bestspot", lines: [
            L("Open it with the Signal tile. It reads the signal every second."),
            L("Move the modem slowly, and wait a few seconds in each spot."),
            L("\u{201C}Better\u{201D} or \u{201C}Worse\u{201D} compares the last 5 seconds with the 10 before."),
            L("The best reading of the last minute says where to put the modem back."),
            L("\u{201C}Test the speed\u{201D} uses 10 to 30 MB, so it only runs when you press it."),
        ]),
        GuideSection(title: "Devices", picture: "devices", lines: [
            L("What is on the modem right now, each device once."),
            L("Data today: what each device used today, the biggest first."),
            L("\u{201C}Show hardware address\u{201D} shows a device\u{2019}s long address."),
        ]),
        GuideSection(title: "Notices", lines: [
            L("The Mac tells you once, each time something happens:"),
            L("the battery is low, or the data is 80 % and 100 % used;"),
            L("the internet was lost for a minute, and when it is back;"),
            L("a new text message came;"),
            L("the card ends in 3 days or less, and on its last day;"),
            L("much data today, and your week on Sunday from 19:00."),
            L("Each kind has its own switch in Settings."),
        ]),
        GuideSection(title: "By itself", lines: [
            L("It reconnects when the internet has been gone for a minute, at most every 5 minutes."),
            L("It can restart a hanging modem, at most once in 30 minutes. Off at first."),
            L("Two days before the card ends, the task \u{201C}Buy a new SIM card\u{201D} goes into PARAGON\u{2019}s Inbox."),
            L("It writes a small file for the SIM key of AMS Deck Mate."),
        ]),
        GuideSection(title: "Settings", lines: [
            L("The package comes first: its line, and a button to change it on New card."),
            L("The modem: its address with \u{201C}Find the modem\u{201D}, its password, and whether the app is logged in."),
            L("Switches: notices, reconnect, restart when it hangs, PARAGON, note places."),
            L("The SIM card\u{2019}s network: roaming, and 4G or 3G."),
            L("Open at login keeps the app running, and brings it back if it stops."),
        ]),
        GuideSection(title: "First start", lines: [
            L("Type the modem\u{2019}s password in Settings once."),
            L("Say Allow when the Mac asks about notifications."),
            L("Vodafone\u{2019}s text fills in your package. Or press \u{201C}Start new package\u{2026}\u{201D} on New card."),
        ]),
        GuideSection(title: "What stays on this Mac", lines: [
            L("The modem\u{2019}s password is in the Mac\u{2019}s keychain. The app sends it only to the modem."),
            L("The count, the cards, the places and the readings stay on this Mac."),
            L("Only three things go out: a town\u{2019}s name from Apple\u{2019}s maps, the speed test, and the Spanish language once."),
            L("The SIM card\u{2019}s and the modem\u{2019}s numbers are kept only as a short scrambled code."),
        ]),
        GuideSection(title: "Good to know", lines: [
            L("Five wrong passwords lock the modem\u{2019}s login for five minutes, so the app tries each password once."),
            L("\u{201C}Turn modem off\u{201D} cannot be undone from the Mac. Only the modem\u{2019}s own button turns it on."),
            L("Your modem gives its battery only as 0 to 4 bars, and nothing while it charges."),
            L("Not tried on your real modem yet: the four buttons, sending texts, codes, the speed test, a SIM swap."),
        ]),
    ]

    private static func L(_ text: String) -> GuideLine { GuideLine(n: nil, text: text) }
    private static func N(_ n: Int, _ text: String) -> GuideLine { GuideLine(n: n, text: text) }

    static let signs: [GuideSign] = [
        GuideSign(kind: .simBlue, name: "Blue SIM card in the menu bar", meaning: "The mobile internet is up and nothing needs you."),
        GuideSign(kind: .simAmber, name: "Golden yellow SIM card in the menu bar", meaning: "Something needs you. Rest the pointer on it to read what."),
        GuideSign(kind: .simGrey, name: "Grey SIM card in the menu bar", meaning: "No mobile internet, or the modem does not answer."),
        GuideSign(kind: .simCharging, name: "Lightning bolt in the SIM card", meaning: "The modem is charging. The card keeps its colour: blue, golden yellow or grey."),
        GuideSign(kind: .blue, name: "Blue", meaning: "Data, the package and the internet. The main button and the app's own tile are blue too."),
        GuideSign(kind: .purple, name: "Purple", meaning: "Signal."),
        GuideSign(kind: .green, name: "Green", meaning: "The modem's battery."),
        GuideSign(kind: .pink, name: "Pink", meaning: "Speed."),
        GuideSign(kind: .orange, name: "Orange", meaning: "Devices connected to the modem, and the Wi-Fi."),
        GuideSign(kind: .indigo, name: "Indigo", meaning: "Text messages and balance codes."),
        GuideSign(kind: .brown, name: "Brown", meaning: "Places."),
        GuideSign(kind: .amber, name: "Golden yellow (amber)", meaning: "Something needs you."),
        GuideSign(kind: .red, name: "Red", meaning: "Turning off, deleting, forgetting, or a package that is over."),
        GuideSign(kind: .grey, name: "Grey", meaning: "Off, or not known."),
        GuideSign(kind: .dotNew, name: "Indigo dot with \"new\"", meaning: "A text message you have not read yet."),
        GuideSign(kind: .slimBar, name: "Slim bar on the data card", meaning: "Only when there is no graph: how much of the package is left. It gets shorter as you use data."),
        GuideSign(kind: .levelLine, name: "Dashed line with a size on the data card", meaning: "The size of the package, for example 330 GB. No line when no size is typed."),
        GuideSign(kind: .slimBar, name: "White line with a dot on the data card", meaning: "The data used so far, from where the app began counting. The dot at its end is now."),
        GuideSign(kind: .levelLine, name: "Dashed white line from the dot", meaning: "The pace so far, carried on to the last day or to the size line."),
        GuideSign(kind: .levelLine, name: "Dashed upright line at the right edge", meaning: "The end of the last day of the package."),
        GuideSign(kind: .amber, name: "Golden yellow dot and date on the data card", meaning: "At this pace the data runs out that day, before the card ends."),
        GuideSign(kind: .blue, name: "Blue note in the panel", meaning: "News about the card or the modem: a new SIM card or a different modem was found. Press OK to hide it."),
        GuideSign(kind: .levelLine, name: "Dashed line in a graph", meaning: "A level to look at: an even share of the package for one day, or \"good\" and \"weak\" for the signal."),
        GuideSign(kind: .graphGap, name: "Gap and \"no readings\" in a graph", meaning: "The app had no readings for that time: the Mac slept or the app was off."),
        GuideSign(kind: .buttonFull, name: "A button in full colour", meaning: "The main thing to do, or a switch that is on (Internet is on, Wi-Fi is on)."),
        GuideSign(kind: .buttonPale, name: "A pale button", meaning: "Another thing to do, or a switch that is off."),
        GuideSign(kind: .mapPin, name: "Brown pin on the map", meaning: "A place where the Mac used the modem. The more data, the bigger the pin."),
        GuideSign(kind: .mapRing, name: "Ring around a pin", meaning: "The place the Mac is at now (\"here now\")."),
        GuideSign(kind: .amber, name: "Golden yellow bar in \"Data used\"", meaning: "Today used more than a day may, so the rest would not last."),
        GuideSign(kind: .purple, name: "Purple dBm figure on the map", meaning: "The average signal at that place, for example \u{2212}105 dBm."),
        GuideSign(kind: .arrowBetter, name: "\"Better\" with an arrow up (purple)", meaning: "In Best spot: the signal of the last 5 seconds is more than 2 dBm higher than before."),
        GuideSign(kind: .arrowWorse, name: "\"Worse\" with an arrow down (grey)", meaning: "In Best spot: the signal of the last 5 seconds is more than 2 dBm lower than before."),
        GuideSign(kind: .grey, name: "\"About the same\" (grey words, no arrow)", meaning: "In Best spot: the signal moved by 2 dBm or less."),
        GuideSign(kind: .indigo, name: "The indigo word \"English\"", meaning: "The line under a Spanish text is its translation, made on this Mac."),
        GuideSign(kind: .mustard, name: "The tiles on the New card page", meaning: "Their colours only tell the tiles apart. They mean nothing more."),
        GuideSign(kind: .orange, name: "Slim orange bar in \"Data today\"", meaning: "How much data a device used today, against the device that used most."),
        GuideSign(kind: .guideNumber, name: "Numbered circle in How it works", meaning: "Points to the line with the same number under the picture."),
    ]

    static let whatsNew: [Release] = [
        Release(version: "0.4.3", date: "4 Dec 2026", items: [
            "Open at login is now ON from the first start. Before: it started off, so the app did not open when the Mac started unless you switched it on in Settings (it had not started for you after a restart). Now: it is on by itself the first time this version opens, the app opens at every start and the keeper brings it back if it stops.",
            "If you switch it off in Settings, it stays off. Nothing else changed.",
        ]),
        Release(version: "0.4.2", date: "30 Nov 2026", items: [
            "Quit is now in the right-click menu of the SIM card. Before: the menu had 3 entries (Open the SimCard window, Read the modem now, Settings\u{2026}) and you could only quit from Settings. Now: it has 5 lines: Open the SimCard window, Read the modem now, a thin line, Settings\u{2026}, a thin line and Quit AMS SimCard Menu.",
            "It works like in the other menu bar apps: the same last line, the same word. Quit in Settings stays.",
        ]),
        Release(version: "0.4.1", date: "27 Nov 2026", items: [
            "Click a picture in How it works to see it bigger. Before: the pictures were as big as the page allowed (the window pages at about two thirds of their real size). Now: a click opens a window with that part, the picture 1.5 times as big as the real screen, its numbered circles and its lines.",
            "Each picture says so itself: a small capsule \"Click to see it bigger\" in its corner, and the pointer turns into a hand over it.",
            "The window has a blue Done button; Escape closes it too. A click on another picture shows that one instead.",
            "The pictures are drawn sharper (3 pixels a point, were 2), so the bigger view stays crisp. When the Mac's screen is too small for 1.5 times, the picture shrinks to fit, never under half.",
        ]),
        Release(version: "0.4", date: "27 Nov 2026", items: [
            "Settings: \"The package\" is now at the top, above \"The modem\", as you asked. Before: it was third, under the modem and the SIM card buttons.",
            "How it works is rebuilt so it can be read. Before: 27 parts of long paragraphs, one of them 14 paragraphs long. Now: 17 short parts, each with a few lines of one sentence.",
            "10 parts show a picture of the real screen: the panel, the data card, the golden yellow line, the New card page, the new SIM note, Messages, Graphs, Map, Best spot and Devices. Each picture has a day and a night version and follows the Mac's look. The pictures use invented values, never yours.",
            "The panel and the data card pictures carry numbered circles. The line with the same number under the picture says what it is.",
            "The first part draws the four looks of the SIM card in the menu bar, with a word under each: All fine, Needs you, No internet, Charging.",
            "Signs in this app: shorter meanings, and one new sign, the numbered circle.",
            "Every detail that left How it works is in the app's written specification.",
        ]),
        Release(version: "0.3", date: "27 Nov 2026", items: [
            "A small graph in the blue data card, on the right beside the big figure. Before: the figure, a slim white bar that shrank as data was used, and the line \"Day 16 of 28 \u{00B7} 3.4 GB a day\". Now: the figure, \"of 330 GB\" and the day line on the left, the graph on the right, and one line under both. The slim bar stays only when there is no graph.",
            "In the graph, all white on the blue: a dashed line near the top with the package size written on it (none when no size is set); a white line with a soft fill for the data used so far, starting where the app began counting, with a white dot at its end for now; a dashed white line from the dot for the pace so far, carried on to the last day or to the size line; a dashed upright line at the right edge for the end of the last day; the first day on the left under the graph and the last day on the right.",
            "A golden yellow dot on the size line, a dashed yellow line down from it and a yellow date under it show the day the data runs out at the pace so far. They only show when that day comes before the last day.",
            "A line under the card says where the data is heading. Before: nothing about it. Now: \"At this pace: used up 14 Dec, 6 days early\" (golden yellow), or \"At this pace: 210 GB left on 20 Dec\", or, with no package size, \"At this pace: about 120 GB by 20 Dec\". When everything is used: \"The package is used up\".",
            "The pace is what the app counted in this package divided by the time it has counted, at least one day, so the first hours do not look like a whole day. Data typed in as \"Already used\", or added from Vodafone's \"used 90 %\" text, is in the level but not in the pace.",
            "No graph while the app has counted nothing in this package, or when the 28 days are over (the card is red then).",
            "A new SIM card in the same modem is found by itself. Before: you pressed Start new package. Now: the old package goes into Past cards, and a new package starts today with the size and days of the last card, for example 330 GB and 28 days. Data used today before the swap stays with the old card. The app keeps only a short scrambled code of the card's number on this Mac, never the number.",
            "A blue note at the top of the panel for a new card: \"New SIM card found at 12:30\" and \"A new package started today: 330 GB, as the last card.\" with \"Change\u{2026}\" (opens New card with the form to set the size by hand) and \"OK\" (hides the note).",
            "Vodafone's welcome text for the new card corrects the size and the last day by itself. If Vodafone's first day is earlier than the swap day, the app keeps the swap day as the first day, because the data before it belongs to the old card, and takes Vodafone's last day.",
            "A different modem with the same SIM card is found by itself. Before: the count could jump or be counted twice. Now: the count goes on from the new modem's own count; nothing from its past is counted and nothing is counted twice. The package stays as it is, the data per device starts again, and the new modem's text messages are only remembered, so there is no flood of \"new message\" notices. A blue note says \"Different modem found at 12:30\" and \"The count goes on; nothing is counted twice.\" with \"OK\".",
            "By hand, in Settings, under The modem: a new group \"Changed the modem or the SIM card?\" with the buttons \"New SIM card\u{2026}\" and \"New modem\u{2026}\". Each first asks \"Are you sure?\" with Cancel and the action button, and does the same as the finding by itself.",
            "A button \"Find the modem\" next to the modem's address in Settings. Before: you had to know the new address. Now: it looks at this Mac's network connections for a router that answers like this modem and fills in its address, saying \"Found at 192.168.0.1\" or \"No modem found\". The same button is in the panel's grey note when the modem does not answer.",
            "A new modem usually has its own password: type it in Settings as before. The app still tries a password once and never again by itself.",
            "Opening the app again while it runs (from AMS Deck Mate's SIM key, Raycast or Finder) now opens the panel under the mark. Before: nothing visible happened.",
            "How it works: The data card is rewritten for the graph, there is a new part \"New SIM card or new modem\", and the parts The panel, Vodafone's texts, New card, First start, Settings and The password and what stays on this Mac are updated. Signs in this app has six new signs. Not tried on the real modem: swapping the SIM card and the modem.",
        ]),
        Release(version: "0.2", date: "27 Nov 2026", items: [
            "Colours checked so each means one thing. \"Something needs you\" is now a golden yellow: before, its amber was nearly the orange of the devices by day. The menu bar mark is golden yellow when something needs you.",
            "The Price tile on the New card page is mustard, not red, so it cannot be taken for the red of turning off or deleting. The PARAGON block in Settings is blue, not grey, because grey means off.",
            "Vodafone's own text messages now fill in your package. Before: you typed the size, the first day and the price. Now: the app reads the Spanish texts (size and last day, share used, top-ups, renewal, plan) and fills them in; a line on New card says what it changed.",
            "A new card is found from Vodafone's text: a card that begins later than the current one closes the old card and starts the count again. Before: you pressed Start new package. The app's own first-day guess is replaced by what Vodafone says, not kept as a card.",
            "The count can only go up from the texts. Before: \"Already used\" was typed by hand. Now: when Vodafone says 90 % is used and the app counted less, the difference is added; when the app counted more, nothing changes.",
            "Past cards: every card that is over stays in a list with its days, size, used GB, price and plan. Before: the old count only stayed in the graphs.",
            "What a card costs: a Price tile on New card (price and price per GB), a Price field in the form, and a small Price button on each past card. Before: no price anywhere. Now: the top-ups in Vodafone's texts from 3 days before the first day count as the price, unless you typed one. Under past cards: the price a month and a GB over the last 3 priced cards.",
            "Too much today: when today has used more than a day may use so the package lasts, the menu bar mark is amber, the panel says so, today's bar in Data used is amber, and the notice \"Much data today\" comes once a day. Before: only the whole package was watched.",
            "Data today for each device on the Devices page, with a slim orange bar for each. The app counts it from the modem's count of each device, kept 35 days; a device seen for the first time starts counting from then.",
            "Devices: the modem's list is a history of connections, so a device that joined several times was listed several times. Before: 4 rows for 3 devices. Now: only the devices on the modem now (the newest time, within 90 seconds), each once, so the panel and the page say 3.",
            "Data per hour: a new card in Graphs with the last 24 hours as slim bars, the current hour in full colour. The app keeps 48 hours; it starts counting hours at this update.",
            "Your week: on Sunday from 19:00 a notice with the data of the last 7 days, the busiest day and the days the card has left, once a week. It has its own switch.",
            "Best spot: a new page that reads the signal every second and keeps the last minute, with Better, Worse or About the same (limit: 2 dBm, last 5 seconds against the 10 before), a line, and the best reading with its time. Before: the signal changed every 5 or 15 seconds, too slow to move the modem by.",
            "The Signal tile in the panel now opens Best spot. Before: it opened the Graphs.",
            "Signal on the map: each place keeps the average signal read there, shown as a small purple dBm figure by the pin and in the list.",
            "Restart the modem when it hangs: when it says connected but for 3 minutes things go out (30 KB or more) and less than 3 KB comes back, the app restarts it, at most once in 30 minutes, and tells you. Off at first, with its own switch in Settings.",
            "Speed test: a button on the Best spot page that measures down and up in about 12 seconds with Cloudflare's public speed test, and says how much data it used (10 to 30 MB). Nothing about you is sent.",
            "English texts: Vodafone's texts and other texts that read as Spanish show an English line under them, translated on this Mac by Apple's translation. The first time the Mac may ask to download Spanish.",
            "PARAGON: two days before the card ends, one task \"Buy a new Vodafone SIM card (this one ends \u{2026})\" is added to PARAGON's waiting list for its Inbox, once for each card. On at first, with a switch in a grey PARAGON block in Settings. The app never touches a PARAGON note.",
            "For Deck Mate: every reading writes now.json (mark colour, charging, data left, days left, signal bars). Only the SimCard side is ready; the key itself comes in a Deck Mate release.",
            "Battery: found on your real modem, off its charger it gives no percentage, only a level from 0 to 4. Before: a made-up \"50 %\" for level 2. Now: \"2 of 4 bars\" in the Battery tile, the pointer words, the graph heading and the notice. Low is 20 % or less, or 1 bar or none; fine again at 25 % or 2 bars. On the charger the modem gives nothing, and the tile says \"the modem gives no level\".",
            "Checked on your real modem: the app's count matched the modem's own count to within a few MB over several GB.",
            "How it works has seven new parts (Vodafone's texts, English texts, Best spot, Speed test, When the modem hangs, PARAGON, For Deck Mate) and nine new signs. The SimCard window now has seven pages. Not tried for real yet: the speed test, the translation, the PARAGON task and the restart when it hangs.",
        ]),
        Release(version: "0.1.3", date: "27 Nov 2026", items: [
            "The SIM card in the menu bar shows when the modem is charging, as you asked: a small lightning bolt stands in the card where the chip is.",
            "Before: the menu bar did not show charging; only the Battery tile in the panel said it. Now: the bolt is there while the modem charges, and the chip comes back when it runs on its battery.",
            "The colour of the card still means the same: blue, amber or grey. The bolt only adds \"charging\".",
            "Resting the pointer on the mark now says \"Modem charging\" too. Before: nothing about the battery, because your modem gives no level.",
            "The lightning bolt is in your icon library as \"SIM charging\", and under Signs in this app.",
        ]),
        Release(version: "0.1.2", date: "27 Nov 2026", items: [
            "The SIM card in the menu bar is a tad smaller, with less room around it and a lighter line, as you asked.",
            "Before: the card was 15 points tall in a picture 19 points wide, with a line of 1.7 points. Now: 13.5 points tall in a picture 11 points wide, with a line of 1.3 points.",
            "So the item takes about 8 points less room in the menu bar. Its colours did not change: blue, amber, grey.",
            "The three SIM cards under Signs in this app are drawn the same new way.",
        ]),
        Release(version: "0.1.1", date: "27 Nov 2026", items: [
            "The first look at your real modem, with your password. Logging in, the count, the signal, the speed, the text messages and the devices all work on it.",
            "Devices: your modem listed one iPhone twice, once for each of its addresses. Before: the panel said 3 connected and the Devices page said 4. Now: each device is shown once, so both say 3.",
            "The Devices tile in the panel now takes its number from the same list as the Devices page, read once a minute.",
            "Battery: your modem gives no battery level, only whether it is charging. Before: the tile said just \"Charging\". Now: it also says \"the modem gives no level\". How it works says that the battery graph stays empty and the battery-low notice cannot come with this modem.",
            "A device without a name now says \"No name\" on the Devices page, as meant. Before: \"Unknown\".",
            "How it works › Good to know now says what was tried on your real modem and what only on a pretend modem.",
        ]),
        Release(version: "0.1", date: "27 Nov 2026", items: [
            "New app: AMS SimCard Menu, a Mac menu bar app with no Dock icon. It keeps full control of your mobile SIM-card modem and counts the data and the days of your package.",
            "The menu bar shows the hand-drawn SIM card and nothing else, no number. Blue: the mobile internet is up and nothing needs you. Amber: something needs you. Grey: no mobile internet, or the modem does not answer.",
            "Rest the pointer on the mark and it says it in words. A click opens the panel. A right click gives a short menu.",
            "The panel has a blue data card, for example \"Data left 41.2 GB of 100 GB\", with a slim bar and the line \"Day 16 of 28 \u{00B7} 3.4 GB a day\".",
            "The app counts the data by following the modem's own running count, also while the Mac sleeps: the difference is booked on the day it next reads. One GB is 1,024 MB.",
            "Four colour tiles: Signal (purple), Battery (green), Speed (pink) and Devices (orange). A click opens the Graphs or the Devices page.",
            "Four buttons: Internet on or off, Wi-Fi on or off, Restart modem and Turn modem off. Restart and Turn off ask first.",
            "Two rows of links in the panel: Messages (with the number of new ones), Balance code, New card, Graphs, Map and Devices.",
            "The SimCard window has six pages: Graphs, Map, Messages, Balance code, New card and Devices.",
            "Graphs: data used for each day of the package, the speed of the last 15 minutes, the signal of the last 6 hours and the battery of the last 24 hours. Where there are no readings, the line stops and says so.",
            "Map: the places where the Mac used the modem, with the days and the GB at each place. The modem has no GPS: the Mac notes its own position, and only when \"Note places\" is on.",
            "Messages: read, write and delete the text messages of the modem. New ones show an indigo dot.",
            "Balance code: send a short code such as *134# and read the operator's answer here. Codes you sent stay for one-click sending again.",
            "New card: the countdown of the 28 days, \"New card day, step by step\", \"Start new package\u{2026}\", and the honest list of top-up ways, each with where it comes from.",
            "Devices: what is connected to the modem right now.",
            "Notices, each with its own switch in Settings, all on at first: modem battery at 20 % and not charging; 80 % and 100 % of the package used; mobile internet lost for a minute, and when it is back; a new text message; the package ends in 3 days or less, and on the last day.",
            "Reconnect by itself: when the internet has been down for 60 seconds and you did not switch it off yourself, the app asks the modem to connect, at most every 5 minutes.",
            "Settings has three tabs (Settings, How it works, What's new): the modem's address and password, the package, the notice switches, Reconnect by itself, Note places, Roaming, Network and Open at login with the keeper.",
            "The modem's password is kept in the Mac's keychain. The app talks only to the modem. Five wrong passwords lock the modem's login for five minutes, so the app never tries a refused password again by itself.",
            "The colour is blue. Every other colour means one thing: purple signal, green battery, pink speed, orange devices, indigo messages and codes, brown places, amber needs you, red turn off, delete or over, grey off or not known. How it works has \"Signs in this app\".",
        ]),
    ]
}
