# AMS SimCard Menu 0.4.3 (build 10, 4 Dec 2026) - Specification

## Purpose

AMS SimCard Menu is a Mac-only menu bar app (no Dock icon) that keeps full control of a mobile SIM-card modem: a battery-powered 4G pocket modem ("4G Hostless Modem", Skyworth / SZXF firmware) that is on the Mac by cable and has its own Wi-Fi, at the address `192.168.188.1`. The app logs in to the modem's own page with the modem's password, reads its state, counts the data and the days of a prepaid package (a Vodafone Spain card: so many GB, valid 28 days), tells the owner when something needs him, and can switch the internet and the Wi-Fi, restart or turn off the modem, read and write its text messages and send balance codes.

Topping up online never worked for the owner, so he buys a new card every 28 days. The app counts the data and the days and walks him through the day the new card goes in.

Bundle id: `com.schabbauer.AMSSimCardMenu`. Apple Silicon, macOS 15 or later. Installed directly on the Mac with `Tools/install.sh`. The repository is public: no real figures, places, phone numbers or passwords are in it (the examples are invented).

## The menu bar item

ONE icon and nothing beside it: the hand-drawn SIM card mark (central icon library, mark `simCard`), 19 points wide, stroke 2.1, round ends. No number. Its colour is the message:

| Look | Colour (day / night) | Rule (`Attention.state`, in `Notices.swift`) |
|---|---|---|
| Blue | `#1266C8` / `#4DA3FF` | The modem answers, nothing needs you, and the mobile internet is up |
| Amber (golden yellow since 0.2) | `#9A7000` / `#FFC933` | The modem answers and at least one reason is true (below) |
| Grey | 45 % white by day, 66 % white by night | The modem does not answer, or the internet is off with no reason to name |

Reasons for amber, most pressing first, in the words shown:

1. The password is missing: "Type the modem's password in Settings". Or the modem refused it: "The modem did not accept the password".
2. The SIM card is not ready ("The SIM card is not ready"): the modem's state is anything but `modem_init_complete` (blank counts as ready).
3. Battery at 20 % or less and not charging: "Modem battery at N %".
4. Package: "The package is over: time for a new card" (days over); or "The package is used up" (100 % or more); or "N % of the package is used" (80 % or more).
5. Days: when the package is not over and 3 days or fewer are left: "The package ends in N days" / "1 day", or "Last day of this SIM card".

Grey words: "The modem does not answer" (no answer, or no reading yet) and "Mobile internet is off" (answers, no reason for amber, internet down). Amber wins over grey when the modem answers and a reason is true.

Resting the pointer on the item says, line by line (`Words.hover`): the reasons or the grey words; when the internet is up, the network and bars ("4G · 3 bars"); "Battery 78 %" (", charging" when it is); "Data left 41.2 GB" (or "Data used …" when no size is set); and "Day 16 of 28 · 3.4 GB a day". With nothing known the words are "AMS SimCard Menu". The item is redrawn only when its look changes; the words follow every reading.

A click opens the panel (a popover under the item). A right click or control-click shows the short menu: "Open the SimCard window", "Read the modem now", then (after a separator) "Settings…", then (after another separator) "Quit AMS SimCard Menu" (accessibility id `simCardMenuRightQuit`, calls `NSApp.terminate`; since 0.4.2, before: 3 entries). `StatusItemController.rightMenuTitles` lists the four titles in order.

## The panel

320 points wide. From top to bottom:

1. Header: the app tile (a flat blue tile with the white SIM card, corner 26 %), "AMS SimCard Menu", the version, and a gear button for Settings.
2. A note, only when the look is not blue. Grey: the reason in bold, and for a silent modem "Is it switched on, and on this Mac by cable or by its Wi-Fi?". Amber: each reason in bold amber on a pale amber ground, with an amber "Open Settings" button when the password is missing or wrong.
3. The data card (blue `#1266C8` by day, `#1D6FD1` by night, white words): "Data left" and the figure at 28 points ("41.2 GB") with "of 100 GB" beside it; a slim white bar (5 points) that shows what is LEFT (it shortens as data is used); the line "Day 16 of 28 · 3.4 GB a day". With no package size: "Data used" with the used figure and the line "No package size set. Set it under New card." When the days are over the card is red (`#C62828` / `#CF3A3A`) and the line says "The 28 days are over".
4. Four tiles in two rows, each a pale colour tile (mark, name, one figure, one small line). A click closes the panel and opens a page:
   - Signal (purple): "4G · 3 bars" (dash when nothing is known); small line: the operator's name, plus "roaming". Opens Graphs.
   - Battery (green): "78 %" (or "Charging" when no figure); small line "charging". Opens Graphs.
   - Speed down (pink): the speed down, small line "up …" (only while the internet is up). Opens Graphs.
   - Devices (orange): "3 connected"; small line "Wi-Fi is off" when it is. Opens Devices.
5. Four buttons (two by two, 38 points tall, mark + title + one small line). They are pale and dead (45 %) until the app is logged in and nothing is being done:
   - "Internet is on" / "Internet is off" (blue; full colour when on): small line "click to switch it off" / "on". Click switches the mobile internet and sets or clears "turned off by you".
   - "Wi-Fi is on" / "Wi-Fi is off" (orange; full colour when on): after a switch the app waits 4 seconds before reading again.
   - "Restart modem" (blue, pale): small line "takes about a minute". Asks first: "Restart the modem?" "The internet is away for about a minute, for every device on the modem." Buttons "Cancel" (Escape) and "Restart".
   - "Turn modem off" (red, pale): small line "on again by its own button". Asks first: "Turn the modem off?" "The internet stops for every device. You can only turn the modem on again with its own button." Buttons "Cancel" (Escape) and "Turn off" (red, full). It also sets "turned off by you".
6. A work line in blue while the app is busy: "Connecting…", "Disconnecting…", "Switching Wi-Fi…", "Restarting the modem…", "Turning the modem off…", "Logging in…". A problem line in amber when an order failed: "<what> did not work. The modem refused or did not answer."; "Not logged in to the modem."; "Type the modem's password in Settings first."; "The modem has not come back after the restart."
7. Two rows of three pale links with a mark: Messages (indigo; with the number of new messages, "Messages 2"), Balance code (indigo), New card (blue); Graphs (purple), Map (brown), Devices (orange). A click closes the panel and opens the SimCard window on that page.
8. A footer in 10-point grey: "Read 14:03:21 · modem 192.168.188.1" (or "Not read yet").

While the panel or the SimCard window is open the app reads every 5 seconds; otherwise every 15 seconds.

## The SimCard window

660 by 580 points. A strip of seven drawn buttons (the page in use is in full colour, the others pale), a page under it, and at the bottom a line (what the app is doing, or the problem), a "Settings" button (pale, gear) and a "Done" button (full blue; Escape). No title in the window's title bar. Opening it from the panel sets the page; Messages shows the unread count in its button.

### Graphs (blue strip button)

Five cards (the Data per hour card since 0.2, see "Hours"), each with a coloured heading with the figure beside it. Resting the pointer on a graph shows the reading at that point in the heading.

- Data used (blue): heading "Data used · 58.8 GB of 100 GB". One slim bar per day of the package; today's bar in full colour, past days paler, days to come as small pale stubs; a dashed line at an even share of the package for one day (size ÷ days), labelled "3.6 GB a day"; the day numbers 1, 7, 14, 21, 28 under it; the pointer on a bar shows that day and its data. When today has used more than a day may use (see "Today"), today's bar is amber and the heading says how much was used today and what a day may use. Bars grow from the day's counted bytes (the first day: counted minus what the counter already held when the package began, plus "Already used").
- Data per hour (blue): one slim bar per hour for the last 24 hours, labels 00, 06, 12, 18; the current hour in full colour, the hours before paler; the pointer shows the hour and its data. Hours are counted from the update to 0.2 on; older hours show nothing.
- Speed (pink): the last 15 minutes. Down: pink line, 1.6 wide, with a soft fill; up: a thin dark line. The top is rounded up to a round figure (100 kbit/s … 500 Mbit/s).
- Signal (purple): the last 6 hours. Line of the 4G signal strength in dBm from -125 to -75; dashed levels "good, above -105" and "weak, below -115". Heading: network, bars, dBm and a word (strong from -90, good from -105, weak from -115, else very weak). When no dBm was read the card shows the bars as a step line (0 to 5). Under it: "Move the modem and watch this line: higher is better."
- Battery (green): the last 24 hours, 0 to 100 %; stretches while charging get a pale green band with the word "charging".

A stretch without readings longer than 120 seconds (the Mac slept or the app was off) is a gap: the line stops and, when the gap is 80 points wide or more, the words "no readings" stand there. Empty: "Readings appear here after a few minutes." The time figures under the graphs are hours and minutes. The app keeps a reading at most every 15 seconds and the last 24 hours only, on this Mac.

### Map (brown)

- "Note places" off: the head card "Places", a sentence ("The app can note where the Mac is while it uses this modem, and show each place here with the days and the data used there. The Mac asks you once whether the app may use Location. Places stay on this Mac.") and the full-colour button "Note places from now on".
- On: the head card with the number of places, a map (250 points tall; Apple's maps) with a round brown pin per place, whose size grows with the square root of the data used there (12 to 30 points). The place the Mac is at now has a ring and the label "here now". "Show all" fits all places. Below, a list: name (brown, bold), "3 days · 4.2 GB", and the first and last day ("12 Mar – 14 Mar"). A click on a row centres the map there. "Rename" (an inline field, Cancel, Save) and "Forget" (asks: "Forget this place? Its days and data go from the map. The count of the package does not change.", Cancel, Forget in red). Empty: "No place noted yet. The first one appears a few minutes after the Mac knows where it is." An unnamed place is "Unnamed place" until Apple's maps give the town's name.
- The modem has no GPS. The Mac's own position is read about every 10 minutes (hundred-metre accuracy; readings with an error of 2 km or more are dropped). Positions within 500 metres of a known place count as that place (`PlaceRules.radius`). A reading books today's day on the place; the bytes counted afterwards are booked on the place the Mac is at.

### Messages (indigo)

Head card: "Text messages" and "none new" / "N new", and "Last read today 14:03" / "Reading…" / "Not read yet". Without a login: "Type the modem's password in Settings to read the messages." and "Open Settings". With a login: "Write a message" (opens the form: "To" with a number, "Text", Cancel, Send; the states "Sending…", "Sent", or the problem; "Type the number first." / "Type the text first.") and "Read again". Each message: the sender (or "Unknown sender"), the date, the text, an indigo "new" dot when unread (a message you wrote or drafted says "sent" or "draft"), and "Delete" which asks ("Delete this message? It cannot be brought back.", Cancel, Delete in red). Empty: "No text messages on this SIM card." The list is read from the modem's own message memory (`mem_store=1`), all kinds (received, sent, draft), newest first, up to 500; the app shows them as the modem lists them (a long message that the modem cuts into parts is joined by the modem itself). Without the modem's password the page can neither read nor write messages. It is read once a minute while logged in, and when the page opens.

### Balance code (indigo)

A sentence: "A balance code is a short code such as *134# that you send to the operator. The answer comes back here in a few seconds. It costs nothing." A field "Code, for example *134#" with "Send". Two ready-made pale buttons: "Balance *134#" and "Data left *131#", with the note "These two codes are what other Vodafone Spain customers report. Vodafone's own pages do not list them, so they may not work on your card." While waiting: "Waiting for the operator…" (up to 30 seconds, asked every second). The answer is shown in a box (text can be selected). When the operator waits for an answer: "The operator waits for your answer.", a field "Your reply", "Reply" and "End". When there is no answer: "The operator did not answer this code." The last 10 codes typed by hand are kept under "Sent before" (newest first, each once); a click sends one again. (The ready-made codes are not added to the list.)

### New card (blue)

- Head card: "This SIM card", "Day 16 of 28" with "ends Fri 26 Mar", "Used 58.8 GB · Left 41.2 GB", "3.4 GB a day until then" (or "The package is used up"). When the days are over (red): "The 28 days are over", "ended Fri 26 Mar".
- Under the head card, when the package was taken from one of Vodafone's texts: "Filled in from Vodafone's text of 12 Nov" and the plan's name, then up to four short lines of what the texts changed last (the app keeps 8, shows 4).
- Four tiles: PACKAGE SIZE ("100 GB" or "No amount"), STARTED ON ("Fri 12 Mar", "Day 1"), DAYS LEFT (a number, "today is the last day" or "over"), USED SO FAR (data and "58 % of the package"). The tiles' colours only tell them apart (blue, olive, plum, slate); they mean nothing. A fifth tile, Price (mustard): what the card cost and what one GB costs; a card without a price says "Not known" with a small button "Type it"; a typed price is never replaced by the texts. Under it, the list "Past cards" (slate blue): first and last day, price and price a GB, the GB used of its size with a slim bar, the plan's name, and a small button "Price" to type or change the price; and, when at least one has a price, "Last 3 cards" (price a month, 30.4 days to a month, and price a GB).
- "New card day, step by step": the six steps in `RefillFacts` (`App/Sources/Windows/NewCardView.swift`), numbered in blue circles joined by a line. Step 4 has the button "Open the modem's page" (opens `http://<modem address>` in the browser).
- "Start new package…" (full blue, SIM mark) and "Change this package…" (pale). The form has "Package size" (GB; 0 = no amount, only count), "Valid for" (days, 1 to 366), "First day" (start only), "Already used" (GB; "Only when the card was in use before today."; for a start also "The count for the old card stays in the Graphs of past days."), Cancel (Escape) and Save. Errors: "Package size: type a number of GB, or 0." / "Valid for: type a whole number of days, 1 or more." / "Already used: type a number of GB, or 0." Commas count as points.
- "If you want to try topping up after all": the five ways with their sources, the renewal sentence, "Open Balance code" and the honest closing sentence (all in `RefillFacts`).

### Devices (orange)

Head card "Connected devices" with the count. Without a login: "Type the modem's password in Settings to see the devices." and "Open Settings". "Read again". One row per device: orange mark, the name (or "No name"), the address on the modem's network, and "Show hardware address" / "Hide". Empty: "No devices are connected to the modem." Note: "The modem lists the devices on its Wi-Fi. This Mac, if it is connected by the cable, may or may not be in the list." Before the list is read, the count is the modem's own `sta_count`.

## Settings window

460 by 580 points. Header: the tile, "AMS SimCard Menu", the version. Three tabs: "Settings", "How it works", "What's new" (the one in use in full colour). At the bottom of every tab: "Version 0.4.3 (10)", the pale "Quit AMS SimCard Menu" and the full blue "Done" (Escape).

Settings tab, top to bottom (since 0.4 "The package" is first; before, it was third, after "The modem" and "Changed the modem or the SIM card?"):

- The package: one line (size, days, "Day 16 of 28 · 3.4 GB a day"; "No size set" without a size) and the button "Change it under New card", which closes Settings and opens the New card page.
- The modem: "Address" (default `192.168.188.1`) with "Find the modem" beside it (see "By hand, in Settings" under 0.3: it says "Found at 192.168.0.1" or "No modem found"); "Password" (a secure field; placeholder "kept in the keychain" once saved) with "Save" (shows "Saved" for 2 seconds); a line: "No password typed yet." / "The modem did not accept this password. Type it again." / "The modem does not answer." / "Logged in to the modem." / "Not logged in yet." / "Logging in…"; the note about the keychain and the five-wrong-tries lock; "Forget the password" (red, pale) once one is saved.
- Changed the modem or the SIM card?: two buttons, "New SIM card…" and "New modem…" (each asks "Are you sure?").
- Notices: seven switches (Modem battery low; Data nearly used, and used up; Mobile internet lost, and back; New text message; New card soon; Much data today; Your week on Sunday evening), all on at first, with the figures in a small line.
- Reconnect by itself: "Reconnect when the internet drops" (on at first), with the figures.
- When the modem hangs: "Restart the modem when it hangs" (off at first).
- PARAGON: "New card day as a task" (on at first; the data blue).
- Places: "Note places" (off at first), the Mac's Location state in words.
- The SIM card's network (only when logged in): "Allow roaming (using the card outside its own country)"; "Network" with "Automatic", "4G only", "3G only" (the full-colour one is the modem's choice now; changing it takes the internet away for a few seconds). Both are the modem's own settings, read when Settings opens.
- Open at login (on at first since 0.4.3; off before): the first start with no saved answer sets it on; puts the app in the Mac's login list and writes the keeper's start order; off removes both. While it is on, the keeper also opens the app again after an unexpected stop, not after Quit.

Only one copy of the app runs: the copy that started first stays, and opening the app again opens that copy's panel.

How it works tab (rebuilt in 0.4, see the 0.4 section): 17 parts, each with a picture of the real screen and 3 to 7 short one-sentence lines, then "Signs in this app". Since 0.4.1 every picture can be clicked to see it bigger (see the 0.4.1 section). The long detail is in this specification, not in the app. What's new: every version, newest first.

## Rules and their figures (Core, `Core/Sources/SimCardCore`)

### Counting (`Plan.swift`: `UsageCounter`, `DataPackage`, `PackageRules`)

- The app follows the modem's own running count: `monthly_rx_bytes + monthly_tx_bytes` ("month", survives a modem restart); when the modem gives none, the count of the current connection `realtime_rx_bytes + realtime_tx_bytes` ("session"). The count followed is remembered; when it changes kind, counting starts again from the next reading.
- Each reading takes a step: new count minus the last one seen. The first reading only remembers (nothing is counted). A smaller count means the modem started again from zero: the whole new count is the step. A step of 0 or of 200 GB (`glitch`) or more is not counted. The step is booked on the day of the reading (the Mac's time zone, "2026-11-27"). So data used while the Mac slept is booked on the day of the next reading.
- One GB = 1,073,741,824 bytes (1,024 MB).
- The app counts what the modem counts, from the first reading on. Data used before the app counted is not known until it is typed in "Already used". The count is the app's own; the operator's count may differ a little, and "Already used" corrects it.
- Package: `sizeGB` (0 = no amount), `days` (28 at first, 1 to 366), `startDay`, `countedBefore` (what the counter already held on the first day when the package began today), `extraBytes` ("Already used").
- Used = max(0, counted from the start day − countedBefore) + extraBytes. Left = max(0, size − used). Share = used ÷ size. Day number = days since the start day + 1 (at least 1). Days left = days − day number (0 on the last day, below 0 when over). Last day = start day + days − 1. A day's budget = left ÷ (days left + 1), shown while days left is 0 or more and the package is not used up.
- Words: data under 1,000 MB is "850 MB", from there "4.2 GB" (one decimal below 100 GB, whole above); a size "100 GB" or "37.5 GB"; a speed "850 kbit/s" / "2.1 Mbit/s" (below 10, one decimal) / "24 Mbit/s"; a time span "40 s", "3 min", "1 h 20 min". The network word: 5G (NR, 5G), 4G (LTE), 3G (UMTS, HSPA, WCDMA …), 2G (GSM, EDGE, GPRS), "No network" (no service, limited).
- "Start new package" (`startPackage`): the count is not reset; counting starts from the first day. `countedBefore` = what was counted on the first day when it is today, else 0. The notice memory for data and days is cleared.

### Notices (`Notices.swift`, `NoticeRules`)

All are told once; each has its own switch (`NoticeSwitches`, all on). They go to the Mac's notification centre with a title and one line (see `NoticeRules.words`).

- Battery: at 20 % or less and not charging. Ready again once the battery is at 25 % or more, or charging. The battery figure is the percent; with only the coarse level 0 to 4 the app uses level × 25.
- Data: at 80 % of the package ("Data nearly used", with the percent rounded down) and at 100 % ("Data used up"). Each once per package; back below 80 % clears the memory. No package size: no data notice.
- Internet lost: down for 60 seconds (`lostAfter`); "up" counts only when the modem answers and the internet is connected. Not counted: when the owner switched it off himself, and while the modem restarts or turns off. "Mobile internet is back" says how long it was away.
- New message: an unread received message not seen before; at most 3 at a time. The first look at the list only fills the memory and tells nothing.
- Card ends: when 3 days or fewer are left ("New card soon: The package ends in N days"), told once at the first reading in that range; again on the last day ("Last day of this SIM card"). Not when the package is over.

### Reconnecting (`Reconnect`)

The app sends the modem's "connect" order when all hold: the switch is on; the owner did not switch the internet off; the modem answers; the app is logged in; the SIM card is ready; the internet is not up and the modem is not busy changing; the app is not busy with a button; the internet has been down for 60 seconds; and the last try was at least 300 seconds ago.

### History (`History`)

One reading is kept at most every 15 seconds (`gap`), for the last 24 hours (`keep`): time, bars, 4G signal in dBm, battery, charging, speed down and up (bytes a second), connected. A stretch of more than 120 seconds without readings is a gap (`pause`).

### Places (`PlaceRules`)

500 metres (`radius`); great-circle distance. A place has a name, latitude, longitude, the days used there, and bytes.

### Bar place and one copy (`BarPlace`, `OneCopy`)

At first start the item is placed 213 points from the right edge (`home`). A saved place above 1,000 (`farLeft`), with the item out of sight for 10 seconds (`patience`), is put back at the home place. Only one copy runs: the one that started first stays (same start time: the smaller process number).

### Keeper (`Keeper`)

"Open at login" uses the keeper, a LaunchAgent `com.schabbauer.AMSSimCardMenu.keeper` (`RunAtLoad`, `KeepAlive` only after an unexpected stop, not after Quit; `LimitLoadToSessionType` Aqua). The switch also registers the app in the Mac's own login list (`SMAppService.mainApp`). A copy opened by hand gives way to the keeper while the switch is on and the app sits in an Applications folder; `--plain` never hands over. Since 0.4.3 the first start switches it on (an answer already saved, on or off, is kept).

## Colours

Each colour means one thing in the whole app. There is no teal anywhere. "Ink" is for words and marks on the window's own ground; "fill" is behind white words (cards, tiles, main buttons). A pale ground is the ink at 13 % by day, 22 % by night.

| Colour | Means | Ink day | Ink night | Fill day | Fill night |
|---|---|---|---|---|---|
| Blue (data) | data, the package, the internet; the app's own colour: main button, tile, Settings | `#1266C8` | `#4DA3FF` | `#1266C8` | `#1D6FD1` |
| Purple (signal) | signal | `#7C3AED` | `#C084FC` | `#7C3AED` | `#8B4BEA` |
| Green (battery) | the modem's battery | `#1E8E3E` | `#4ADE80` | `#1E8E3E` | `#23924A` |
| Pink (speed) | speed | `#C21E6E` | `#F472B6` | `#C21E6E` | `#CC3380` |
| Orange (devices) | connected devices, the Wi-Fi | `#C2570C` | `#FB923C` | `#D0600E` | `#D4691A` |
| Indigo (messages) | text messages and balance codes | `#4338CA` | `#A5B4FC` | `#4F46E5` | `#5B54E8` |
| Brown (places) | places | `#8D5A2B` | `#D9A877` | `#8D5A2B` | `#99653A` |
| Amber (needs you) | something needs you | `#9A7000` | `#FFC933` | `#A87B00` | `#B08400` |
| Red (danger) | turning off, deleting, forgetting, a package that is over | `#C62828` | `#FF7B72` | `#C62828` | `#CF3A3A` |
| Grey | off or not known | 45 % white | 66 % white | | |

Marks and other signs:

- The SIM card in the menu bar: blue, amber or grey (the three looks above).
- A button in full colour: the main thing to do on that screen, or a switch that is on (Internet is on, Wi-Fi is on, the network choice in use). A pale button: another thing to do, or a switch that is off. Buttons are never grey.
- The indigo dot with "new": an unread text message. The slim bar on the data card: how much of the package is left.
- A dashed line in a graph: a level to look at. A gap with "no readings": no readings for that time. A pale green band in the battery graph: charging.
- A brown pin: a place; its size grows with the data used there. A ring and "here now": the place the Mac is at.
- The coloured tiles on the New card page and the tabs in Settings only tell their parts apart; they mean nothing.

All marks are hand-drawn on the 24-point grid (one 1.9 stroke, round ends, no fill) from the central icon library (AMS-Icons): `simCard`, `signalBars`, `modemBattery`, `speedArrows`, `devices`, `textMessage`, `balanceCode`, `newCard`, `graphBars`, `mapPin`, `restart`, `powerOff`, `wifiWaves` and the control marks. The app icon is a flat blue tile with the white SIM card (made by `Tools/make-icon.py`).

## Where things are kept on this Mac

- `~/Library/Application Support/AMS SimCard Menu/state.json`: the package, the count by day, the places, what the notices have already told, and "turned off by you". Written when it changes. A file from an older version, with parts missing, still opens.
- `~/Library/Application Support/AMS SimCard Menu/history.json`: the readings of the last 24 hours, written every 5 minutes and when the app quits.
- The settings (UserDefaults, `com.schabbauer.AMSSimCardMenu`): `modemAddress`, `reconnectOn`, `placesOn`, `noticeSwitches`, `wantsOpenAtLogin`, `sentCodes` (the last 10 codes typed by hand) and the menu bar item's saved place.
- The modem's password: the Mac's keychain, a generic password with the service `com.schabbauer.AMSSimCardMenu.modem`. Nowhere else.
- The diary: `~/Library/Logs/AMS SimCard Menu/diary.log`, the newest 300 lines: times and steps (started, the modem answers or does not, logged in, an order and whether the modem took it, a notice told, a package started, "Balance code sent"). No password, no text of a message, no answer of an operator.
- The keeper's start order: `~/Library/LaunchAgents/com.schabbauer.AMSSimCardMenu.keeper.plist`, only while "Open at login" is on.

Nothing leaves the Mac except: the app's questions and orders to the modem at its own address (plain `http`); Apple's maps being asked for the town's name of a new place (only the place's position, and only when "Note places" is on); the speed test's talk with Cloudflare's public speed test (nothing about the user is sent, 10 to 30 MB of the package are used, only when the button is pressed); and, once, the Mac's own download of its Spanish language for the English lines (the translating itself happens on the Mac). The PARAGON line is written into PARAGON's own waiting list on this Mac; `now.json` stays in the app's own folder. The app keeps only short scrambled codes of the SIM card's and the modem's numbers, never the numbers.

## The modem's questions and orders (short; the full list is in `Docs/MODEM-API.md`)

The app talks to the modem's own page at `http://<address>`, with the header `Referer: http://<address>/index.html`.

- Reading: `GET /goform/goform_get_cmd_process?isTest=false&cmd=<fields>&multi_data=1`. Fields asked with every reading: `loginfo`, `modem_main_state`, `signalbar`, `network_type`, `network_provider`, `network_provider_spn`, `simcard_roam`, `ppp_status`, `battery_charging`, `battery_vol_percent`, `battery_pers`, `realtime_tx_bytes`, `realtime_rx_bytes`, `realtime_tx_thrpt`, `realtime_rx_thrpt`, `realtime_time`, `monthly_tx_bytes`, `monthly_rx_bytes`, `monthly_time`, `sta_count`, `wifi_cur_state`, `SSID1`, `lte_rsrp`, `rscp`, `detail_cell_rsrq`, `detail_cell_sinr`, `detail_cell_id`, `cr_version`.
- Also read: `sms_data_total` (messages), `station_list` (devices), `ussd_write_flag` and `ussd_data_info` (balance codes), `roam_setting_option`, `dial_mode`, `net_select` (the modem's own settings, read when Settings opens).
- Orders: `POST /goform/goform_set_cmd_process`, form-encoded `isTest=false&goformId=<name>&…`. Used: `LOGIN` (password as Base64), `CONNECT_NETWORK`, `DISCONNECT_NETWORK`, `SET_WIFI_INFO`, `REBOOT_DEVICE`, `TURN_OFF_DEVICE`, `SET_CONNECTION_MODE` (roaming; keeps the modem's own connect-by-itself setting), `SET_BEARER_PREFERENCE` (`NETWORK_auto`, `Only_LTE`, `Only_WCDMA`), `USSD_PROCESS` (send, reply, cancel), `SEND_SMS`, `DELETE_SMS`, `SET_MSG_READ`.
- Logging in: the app reads `loginfo`; when it is not `ok` and a password is kept, it logs in once and reads again. A refused password (`LOGIN` result 3 or 1) sets "wrong password" and the app does not try again until the password is changed in Settings. Five wrong tries lock the modem's login for 300 seconds.
- Counting works on `monthly_*` (or `realtime_*`); the connection is "up" when `ppp_status` ends in `_connected`; "busy" at `ppp_connecting` / `ppp_disconnecting`.
- Not used by the app: the modem's own data limit and calibration commands, the APN, network scan, factory reset, Wi-Fi filters and the other ids in the page scripts.

## Checks from outside (for whoever maintains it)

- `--snapshots <folder>`: pictures of every screen (the panel in nine states, the seven pages, Settings with its three tabs, the menu bar item in three looks, the tile) with invented values, by day and by night.
- `Tools/guide-pictures.py` (0.4): takes the pictures of the app's own picture mode (`--snapshots <folder>`), crops the parts out and writes `App/Resources/Guide/guide-<name>-day.png` and `guide-<name>-night.png` for How it works, with invented values. Run it again after a screen changes, then rebuild the app. Since 0.4.1 it runs the picture mode with `--scale 3` (`--snapshots <folder> --scale 3`), so the pictures are made at 3 pixels a point (before: 2) and stay sharp in the bigger view.
- `--scale <n>` (0.4.1): only with `--snapshots`; the pixels a point of the pictures (2 without it; the guide script uses 3).
- The picture mode also writes `guide-viewer-graphs-day.png`, `guide-viewer-graphs-night.png`, `guide-viewer-panel-day.png` and `guide-viewer-panel-night.png` (0.4.1): pictures of the "How it works" window of the bigger view, for checking it. They are not copied into the app.
- `--right-menu-items`: prints the titles of the right-click menu (four lines since 0.4.2: the last is "Quit AMS SimCard Menu"; the separators are not printed).
- `--check <host> --password <word>`: goes through every question and order against the pretend modem (`python3 Tools/fake-modem.py`, port 8188, password `test-password`); never touches the keychain, the real count or the real modem.
- `--read [--modem <host>]`: prints what the app reads from the modem right now. Changes nothing.
- `--refresh`: tells the running copy to read the modem now.
- `--open-at-login on|off|status`.
- `--modem <host> --store <folder> --password <word>`: a normal run against a pretend modem, with its own count and password for this run only.
- Notifications the running copy listens to: `com.schabbauer.AMSSimCardMenu.togglePanel`, `.openSettings` (object: a tab's title, or "end"), `.openWindow` (object: a page's title), `.showRightMenu`, `.refresh`.
- Accessibility identifiers: `panel`, `dataCard`, `dataFigure`, `dataBar`, `packageLine`, `tileSignal` … `tileDevices`, `internetButton`, `wifiButton`, `restartButton`, `turnOffButton`, `confirmBox`, `link-<page>`, `page-<page>`, `simCardMenuStatusItem` and one for each button and field on the pages.

## What is tested

Rule tests in `Core/Tests/SimCardCoreTests` (all values invented), run with `swift test --package-path Core`: the modem's questions and orders and how the answers are read (reading, login results, messages in hex, dates, balance-code flags, devices) and the rules above (counting, the package, the notices, the mark's state, reconnecting, places, the keeper's start order, the bar place, the one-copy rule). Screens are checked with `--snapshots` and with the pretend modem.

## 0.3 (build 6), 27 Nov 2026 — a graph in the data card, new SIM card or new modem found by itself

### The graph in the data card (panel)
Layout: the left column holds "Data left", the figure, "of 330 GB" and the day line ("Day 16 of 28 · 3.4 GB a day"); the graph is on the right beside the big figure; ONE forecast line sits under both. The slim white bar (5 points) is drawn only when there is no graph. All marks are white on the blue card:
- Size line: dashed, near the top, with the size written on it ("330 GB"). None when no size is set.
- Used line: white, with a soft fill under it. It starts at the beginning of the first day the app counted in this package (the earliest key of `UsageCounter.days` on or after `startDay`; days before it are not known, so the line starts there), at the level of `extraBytes`. Rule: `ForecastRule.make` → `UsageForecast` (Core/Forecast.swift). A white dot at its end = now.
- Pace line: dashed white from the dot, carried on to the last day, or to the size line when it reaches it first.
- Last-day line: dashed, upright, at the right edge = the end of the last day. Dates under the graph: first day left, last day right.
- Run-out mark: a golden yellow dot on the size line, a dashed yellow line down from it and a yellow date under it = the day the data runs out at the pace. Only when that comes before the end of the last day.
Pace = counted in this package ÷ max(time counted, 1 day). "Counted" excludes `extraBytes` ("Already used", also what a Vodafone "used N %" text adds): they are in the level, not in the pace. The one-day minimum stops the first hours from looking like a whole day.
Forecast line (`Words`): "At this pace: used up 14 Dec, 6 days early" (golden yellow; run-out before the last day), "At this pace: 210 GB left on 20 Dec" (white; the left figure at the last day), without a size "At this pace: about 120 GB by 20 Dec" (used at the last day). When everything is used: "The package is used up".
No graph (and no forecast line; the slim bar returns) while nothing was counted in this package, or when the package is over (the card is red).

### New SIM card, same modem
Codes: the app reads `ziccid` (the SIM card) and `imei` (the modem) with every reading and keeps only a short code: the first 12 hex characters of the SHA-256 of the field's text (`Identity.key`, Core/Swap.swift; compared by `SwapRule.check`, remembered as `SwapRule.Seen` in `state.json` under `seen`). A blank value, or one that is only zeros, is ignored. The first sighting is only remembered (no news). The codes are kept in `state.json`; the numbers themselves never are.
When the SIM code differs from the remembered one: the old package goes into `pastCards` (same rules as "Start new package" with another first day); a new package starts today with the last package's size and days (e.g. 330 GB, 28 days), the owner's pick; data used today before the swap is excluded (`countedBefore` = what the counter holds today); `extraBytes` = 0; the package is marked as started by a swap (`startedBySwap` = true, its `startDay` = today; `textDate` is kept from the old card so its older texts stay taken). The notice memory for data and days is cleared. News for the panel: blue note "New SIM card found at 12:30" with "A new package started today: 330 GB, as the last card." and the buttons "Change…" (opens the New card page with the "Change this package" form) and "OK" (hides the note).
Vodafone's welcome text (`PackageFromTexts`) then corrects the size and the last day. When the text's first day (last day minus 27) is earlier than the swap day (the package's `startDay`, marked `startedBySwap`), the first day stays the swap day (the data before it belongs to the old card), and `days` is set so that the last day equals Vodafone's last day. A new card from a text with a later first day works as before.

### New modem, same SIM card
When the modem code differs from the remembered one (and the SIM code is the same or absent): the count base is reset (the next reading only sets the new base; nothing from the new modem's past is counted, nothing counted twice); the per-device counts are reset (they start again); the message memory is reset to "first look only remembers", so no flood of "new message" notices. The package is unchanged. News: blue note "Different modem found at 12:30" with "The count goes on; nothing is counted twice." and "OK". When both codes change at once, the SIM rule runs and the modem rule too.
A new modem usually has its own password: typed in Settings as before; a password is tried once and never again by itself (unchanged).

### By hand, in Settings (the Modem part)
- A group "Changed the modem or the SIM card?" with two buttons, "New SIM card…" and "New modem…". Each first asks "Are you sure?" with "Cancel" and the action button, and does exactly the steps above (using the current reading's codes).
- "Find the modem" beside the address: looks at the routers (gateway addresses) of this Mac's network connections and asks each the modem's status question (`modem_main_state` + `signalbar`, 2 s limit each; the current address is asked first); the first that answers like this modem fills the address field. It says "Found at 192.168.0.1" or "No modem found". The same button is in the panel's grey note when the modem does not answer.

### Reopening
Opening the app again while it runs (Finder, Raycast, AMS Deck Mate's SIM key) opens the panel under the mark (the app's reopen handler). Before 0.3 nothing visible happened. (`applicationShouldHandleReopen` → `StatusItemController.show()`). Only one copy runs, as before.

### Guide and signs
How it works: the data card part is rewritten for the graph; new part "New SIM card or new modem" after "New card"; The panel, Vodafone's texts, New card, First start, Settings and the password part updated. Signs in this app: six new signs (dashed size line, white used line with its dot, dashed pace line, dashed upright last-day line, golden yellow dot and date, blue note in the panel). The golden yellow dot means "something needs you" like everywhere else; the blue note is the data blue = the app's own news. The slim bar sign now says "only when there is no graph".

### Not proven on the real modem yet (0.3)
Swapping the SIM card and swapping the modem were tested with rule tests and the pretend modem only. "Find the modem" was not tried on the owner's network.

## 0.4 (build 7), 27 Nov 2026 — The package first in Settings, a readable How it works

Two asks from the owner.

### 1. "The package" moved to the top of Settings
Before (0.3 and older): The modem, Changed the modem or the SIM card?, The package, Notices … Now: The package, The modem (address and "Find the modem", password and "Save", the logged-in line, "Forget the password"), Changed the modem or the SIM card?, Notices, Reconnect by itself, When the modem hangs, PARAGON, Places, The SIM card's network, Open at login. Nothing else in the tab changed. The full list is under "Settings window".

### 2. How it works rebuilt
Before: 27 parts of long paragraphs (the longest part had 14). Now: 17 parts. Each part has:
- a picture of the real screen, made by the app itself with invented values, in a day and a night version; the one that matches the Mac's look is shown;
- 3 to 7 short lines, one sentence each.
Some pictures carry small numbered circles (1, 2, 3 …); the lines below start with the same numbers.
"Signs in this app" stays at the end, with shorter meanings (the signs themselves are unchanged).
The long detail is no longer in the app: every detail of the old guide is in this specification (the menu bar, the panel, the data card and the graph, the tiles, the buttons, Messages, English texts, Balance code, Vodafone's texts, New card, New SIM card or new modem, Graphs, Map, Best spot and Speed test, Devices, Notices, Reconnecting, When the modem hangs, PARAGON, now.json, First start, Settings, what stays on this Mac, the bar place and the limits).
The pictures live in the app at `App/Resources/Guide/` as `guide-<name>-day.png` and `guide-<name>-night.png`, made by `Tools/guide-pictures.py` from the picture mode (`--snapshots <folder>`), which crops the parts out. A new screen look needs the script run again.

### First start (was in the old guide)
Open Settings (the gear in the panel) and type the modem's password once; the address is already there. The Mac may ask whether the app may send Notifications (Allow, or no notices come); it asks about Location only when "Note places" is switched on. The app then logs in by itself, now and whenever the modem asks again. Then the New card page: "Start new package…" once, to give the size and the first day ("Already used" if the card was in use before). From then on a new SIM card or a different modem is found by itself.

### English texts, more (was in the old guide)
The Mac does the translating with Apple's own translation; nothing is sent over the internet for it. The first time the Mac may ask to download its Spanish language; if English is not there yet, a line says so and "Try again" asks again. The Spanish text always stays, above the English line.

### Not proven yet (0.4)
The pictures were made with the app's own picture mode and invented values; they were not compared with the real modem's screens.

## 0.4.2 (build 9), 30 Nov 2026 — Quit in the right-click menu

The owner asked that every menu bar app's right-click menu ends in a separator and "Quit <app name>". Before: 3 entries (Open the SimCard window, Read the modem now, Settings…) with one separator before Settings; Quit was only in Settings. Now: Open the SimCard window, Read the modem now, separator, Settings…, separator, Quit AMS SimCard Menu. Quit calls `NSApp.terminate(nil)`, the same as the Quit in Settings (a polite stop: exit 0, the keeper does not open the app again). Guide: the first part's last line names the four entries. What's new: new 0.4.2 entry. No Core change, no new test.

## 0.4.1 (build 8), 27 Nov 2026 — Click a guide picture to see it bigger

One ask from the owner (he said yes to it).

Before: the pictures in Settings > How it works were small and could not be clicked; small words in them were hard to read. Now: every picture of the real screen can be clicked.
- Each picture carries a small capsule in its bottom-right corner with the words "Click to see it bigger" (black with white words by day, white with black words by night). The pointer turns into a pointing hand over the picture.
- A click opens a window "How it works" with that part: its title, the picture 1.5 times as big as the real screen (smaller when the Mac's screen is too small for that, never smaller than half), its numbered circles at the same places, and the part's short lines under it.
- A blue "Done" button closes the window; Escape does too.
- Opening another picture replaces the content of the window: there is only one such window.
- The guide pictures are now made at 3 pixels a point (before: 2), so the bigger view stays sharp. `Tools/guide-pictures.py` runs the picture mode with the new option `--scale 3`; the picture mode itself stays at 2 without it.
- The picture mode also writes `guide-viewer-graphs-day/night.png` and `guide-viewer-panel-day/night.png`, pictures of the new window, for checking.
Nothing else changed.

## Not proven on the real modem yet

(Updated in 0.2: see "Not proven on the real modem yet (0.2)" at the end of the 0.2 section. The battery lines below are out of date: see the 0.2 section.)

The modem's page scripts were read, but these things were not yet tried on the real modem and the real SIM card:

- Reading text messages, and the date format; writing and sending one (the order, and how the app waits for the result); letters outside the basic alphabet (the app writes emoji as two 4-digit units, the modem's own page writes one 5-digit number that it cannot read back); long messages and the 160 / 70 letter limit (not modelled); deleting; marking as read. Tag 3 (a sent message that likely failed) is treated as sent.
- Balance codes: the real answer format, the reply menu (`ussd_action` is assumed to be 3GPP: 1 = a reply is wanted), and whether `*134#` and `*131#` work on Vodafone Spain at all.
- The Wi-Fi switch (the modem's page also sends `m_ssid_enable` when switching on; the app does not), roaming and the choice of network (the page blocks a change while connected, so the app switches the internet off, sends the choice and switches it on again), and the connect-by-itself setting.
- The list of devices (`station_list` may or may not hold the Mac when it is on the cable; the exact format of the named-devices list).
- The battery: whether the modem gives a percentage or only the coarse level 0 to 4 (the app shows level × 25 then), and whether the level 0 means empty.
- The signal: whether `signalbar` has a top of 5 (assumed).
- The count: that `monthly_*` keeps counting while the Mac sleeps and survives a restart of the modem (the app follows it either way), and how the modem's count compares with Vodafone's own count (the app's count may differ a little; "Already used" corrects it).
- The first login against the real modem, and the lock after five wrong tries (the lock time of 300 seconds is read from the page scripts).
- The Location and Notifications questions of the Mac, and the names Apple's maps give to places.
- The six steps and the five top-up ways on the New card page: they come from Vodafone's own pages and other customers' guides. None was tried with the owner's card.

## Version history

- 0.4.3 (10), 4 Dec 2026: "Open at login" is on from the first start (was off; the app did not open after a restart). A saved answer is kept.
- 0.1.1 (2), 27 Nov 2026: first version. Everything above.
- 0.4 (7), 27 Nov 2026: The package first in Settings; How it works rebuilt (17 parts, a picture and short lines each).
- 0.4.2 (9), 30 Nov 2026: The right-click menu ends in a separator and "Quit AMS SimCard Menu" (was 3 entries, now 5 lines with 2 separators). How it works names it in the first part.
- 0.4.1 (8), 27 Nov 2026: Every picture in How it works can be clicked to see it bigger (window at 1.5 times, Done / Escape); guide pictures at 3 pixels a point (`--scale 3`).

## 0.1.1 (build 2), 27 Nov 2026 — first look at the real modem

- Proven on the real modem with the password: login (result "0"), `loginfo` "ok", the counts (`monthly_*` and `realtime_*` grew by the same 4.46 MB in the same minute), signal (`lte_rsrp` −113, `signalbar` 2), `simcard_roam` "Home", 45 text messages read (32 unread), `roam_setting_option` "on", `dial_mode` "auto_dial", `net_select` "NETWORK_auto", `wifi_cur_state` "1".
- The modem gives NO battery level: `battery_vol_percent`, `battery_pers` and every other battery field are blank; only `battery_charging` "1". The Battery tile shows "Charging" with "the modem gives no level"; the battery graph stays empty; the battery-low notice cannot come.
- `station_list` listed one device twice (same hardware address, two addresses). `ConnectedDevice.parse` now keeps one row per hardware address, with the address that has dots, and an empty name stays empty ("No name" on the page). The Devices tile counts that list once it is read (read once a minute with the messages), else `sta_count`.
- Still not tried on the real modem: the four buttons, writing / deleting / marking messages, balance codes, changing Roaming or the network.

## 0.1.2 (build 3), 27 Nov 2026 — a smaller, lighter mark

- His ask: "a tad smaller with less padding and the lines lighter". The menu bar picture (`StatusItemController.image`) is now only as wide as the card: card 13.5 pt tall (`markHeight`, was ~15), picture 11 × 18 pt (was 19 × 18), line 1.3 pt (`lineWidth`, was 2.1 grid units ≈ 1.66 pt). The card's box on the grid (x 6–19, y 2.5–21.5) is centred in the picture. The Mac adds its own spacing around every item.
- The signs swatches draw the card at 17 pt with a 1.83 grid line, which is the same 1.3 pt.

## 0.1.3 (build 4), 27 Nov 2026 — charging in the menu bar

- His ask: "Could you also show if the item is charging?" While `battery_charging` is "1" (and the modem answers), the menu bar draws `AppMark.simCardCharging` (AMS-Icons 70d8680, "SIM charging"): the same card with a lightning bolt where the chip is. `MarkLook` is now a tone (fine / needsYou / off) plus `charging`; the colour rules did not change. The pointer words add "Modem charging" when the modem gives no level (`Words.hover`). New sign "Lightning bolt in the SIM card". 40 rule tests.

## 0.2 (build 5), 27 Nov 2026 — texts, cards, hours, best spot

His 15 picks (of 16 offered; "Night switch" was not picked). The course (his pick 16) is made apart and is not described here. The SimCard window now has seven pages: Graphs, Map, Messages, Balance code, New card, Devices, Best spot (`Section.spot`; Signal purple). Best spot has no panel link: the Signal tile opens it (was: Graphs).

### Vodafone's texts (`OperatorTexts.swift`, `PackageFromTexts` in the same file)

An incoming text is the operator's when its sender starts with "vodafone" (any case). `OperatorTexts.read` knows five forms (case-insensitive; the figures here are invented):
- `Tienes 100GB y minutos ilimitados hasta 20/12/2026` → package: size 100 GB (comma or point as decimal), last day 2026-12-20.
- `Has consumido el 90% de GB de tu tarifa` (also `Has consumido 100% …`) → used 90 % (capped at 100).
- `Has realizado una recarga de 15.00 E el 18/12/2026 …` (E, € or EUR) → top-up 15.00 on 2026-12-18.
- `Tu tarifa se renovara el 07/01/2027 00:00 Ten listos 15E de saldo` (also "renovará") → renews on that day, optional euros.
- `Tu tarifa de prepago es Vodafone Prepago L` → plan name (up to a point, comma or " y tu").
Anything else gives nil. A date needs day 1–31, month 1–12, year above 2000.

`PackageFromTexts.apply(messages, package, counter)` runs when the messages are read (`AppModel.takeOperatorTexts`: every 60 s with the messages, and when Messages opens). Steps:
1. The newest package text whose date is newer than `package.textDate`. The first day is the last day minus 27 days (`packageDays` 28). If that start is later than the current `startDay` AND the current package has a size or was already filled in from a text: a NEW CARD. The old package becomes a `PastCard` (first day, last day = the older of its own last day and the day before the new start, size, used bytes, cost, plan); the new package is `DataPackage(size, 28 days, start)` and `dataTold` and `cardTold` start fresh. If the start is later but the package is only the app's own guess (size 0 and never filled in): the guess is REPLACED (same card, now known: size, 28 days, start, `countedBefore` 0, extra bytes, cost and plan kept) and no past card is made. If the start is the same: only the size or days are corrected. `textDate` is set, so a text is taken once.
2. The price, when `cost` is nil: the top-ups dated from 3 days before the first day (`topUpWindow` 3) up to the first day, inclusive, added up.
3. The plan's name, when nil: the newest plan text, if its message day is not earlier than 3 days before the first day.
4. Used: the newest used text dated on or after the first day, newer than `usedTextDate`, with a package size: said = percent × size. If said is more than the count (`PackageRules.state`), `extraBytes` grows by the difference; never less. `usedTextDate` is set either way.
`AppModel` also keeps the last 8 lines of what the texts changed (`textNotes`, with time) for New card, and writes each to the diary. A `PastCard` with the same first day is replaced.

### Past cards and price (`PastCard`, `Price`)
`Kept.pastCards` (newest first, no limit). A card also goes in the list when "Start new package" is pressed with another first day (if the old one had data or a size); last day = the older of its own last day and the day before the new first day (not before its start). `Price.perGB` = cost / size (nil without both); `perMonth` = cost / days × 30.4; words "15.00 €". A price can be typed in the form (optional field) and on each past card (`setCost`). The summary line over the last 3 cards that have a price: average price → per month (average span of those cards in days), and total cost / total GB. Price tile colour: mustard `Hue(day 0x7A6008, night 0xE3C75A)` (wine red was too close to the danger red; changed at the sign check); past cards slate blue 0x2F5D8A.

### Devices (`Devices.swift`)
The modem's `station_list` is a history of connections: one row per join, the rows of devices on the modem now carry the newest `timestamp`. `DeviceRows.live` keeps the rows within 90 seconds of the newest time, one per hardware address (the one with more data if the same moment twice); rows with no time are all taken. Row bytes: `rx`/`tx` text ("123.89 MB") read with 1 KB = 1,024. `DeviceCounter` (kept 35 days): per device the last count seen; a first look only starts counting (nothing booked); a smaller count = new connection, all of it is new; a step of 200 GB or more is left out; booked on the day of the reading. "Data today" ranks the devices of today. Panel tile, Devices page and the count use the live list.

### Hours (`UsageCounter.hours`)
Bytes counted in each hour, key "yyyy-MM-dd HH", booked with every reading next to the day. 48 hours are kept (pruned when more than 50 keys). Graphs show the last 24 hours (the current hour full colour, labels 00 06 12 18; scale at least 50 MB). Files from 0.1 have no hours and open.

### Today (`TodayRule`)
Budget = (left + used today) / (days left + 1), i.e. what a day could use when the day began; nil without a size or when the package is over. Over = used today > budget (budget above 0). Effects: `Attention.state` adds the reason "… used today; … a day would last" (amber mark; not when the package is over or used up); today's bar in "Data used" is amber (`Palette.needsYou`); `NoticeRules.checkDay` tells "Much data today" once a day (`memory.todayTold`); switch `noticeSwitches.today`.

### Week (`WeekRule`)
`due`: Sunday and from 19:00 on (`WeekRule.hour`), and not told in this week (`weekKey`, weeks from Monday, ISO-style, `memory.weekTold`). `summary`: the 7 days up to and including today: total and busiest day. The notice "Your week of data" is told when the total is above 0: total, busiest weekday and bytes, days left of the card (or "ends today"). The week is marked told even when the switch (`noticeSwitches.week`) is off or the total is 0.

### When the modem hangs (`HangRule`)
Points (time, session down, session up, connected) are kept for 210 s. Stuck: the points of the last 195 s span at least 165 s, all connected, counts did not fall, up grew by 30,000 bytes or more and down by less than 3,000. Restart: only when `restartWhenStuck` is on, the app is logged in, no other work is going on, and the last such restart was at least 1,800 s ago. It writes the diary, posts "Modem restarted" (no switch of its own) and calls the normal restart.

### PARAGON (`ParagonTask`)
Due when `paragonOn`, the package is not over, days left ≤ 2 (`daysBefore`), and `memory.paragonTold` is not this package's first day. Only when PARAGON's shared folder exists on the Mac (otherwise nothing is made and the day is not marked). The app appends ONE line to `capture-outbox.jsonl` in that folder (creates the file if missing); never reads, changes or empties it. The line is PARAGON's `CaptureItem` as JSON: `id` (UUID), `text` ("Buy a new Vodafone SIM card (this one ends Sun 20 Dec)", the operator name from the modem's reading, date as "EEE d MMM" in English), `target` inbox, `asTask` true, `createdAt` (ISO 8601); a line break at the end. Check hook: `--paragon-outbox <path>` uses another file.

### `now.json` for Deck Mate (`NowFile`)
Written atomically with every reading to the app's own folder (`~/Library/Application Support/AMS SimCard Menu/now.json`; for checks the `--store` folder). Fields (format 1; do not rename without changing Deck Mate): `format` 1, `time` (ISO 8601), `version`, `tone` ("fine" | "needsYou" | "off" = the mark), `charging` (true only while the modem answers and charges), `dataLeft` (bytes, nil without a size), `dataWords` ("41.2 GB"; the data used when no size), `daysLeft` (nil when over), `signalBars` (nil when the modem does not answer). Only this side is built; Deck Mate's key comes in a Deck Mate release.

### Speed test (`SpeedTest`, `SpeedFigure`)
Cloudflare's public speed test, nothing about the user sent. Down: `https://speed.cloudflare.com/__down?bytes=25000000`, counted for up to 8 s (stops earlier when the 25 MB are in). Up: 2 MB posts to `/__up` for up to 4 s. Result: down and up in bits a second (shown as bytes a second with `Words.speed`), bytes used (about 10 to 30 MB), time. No answer → "The speed test did not get through". Timeouts: 10 s a request, 12 s all.

### English texts (Messages page)
Apple's Translation (macOS 15), Spanish → English, on this Mac. Shown for incoming operator texts and incoming texts the language recogniser takes for Spanish; one batch for those not yet translated, an indigo "English" label and the line under the text. If it is not available (language not downloaded) a note and "Try again". Translations are not kept between starts.

### Best spot (`BestSpotView`)
While the page is open (`spotOpen`) a timer reads `signalbar`, `lte_rsrp`, `rscp`, `detail_cell_sinr`, `network_type`, `ppp_status`, `loginfo` every 1 s; the last 60 s are kept. Trend: mean of the last 5 s against the mean of 5 to 15 s ago; above +2 dBm "Better" (purple arrow up), below −2 "Worse" (grey arrow down), else "About the same"; nothing until both have readings. The line scale is at least 20 dB tall from −110 up; a dot on the best reading. Places keep `signalSum` and `signalCount` (reading added when a place is known; average = rounded), shown as a purple dBm figure on the pin and "signal −105 dBm good" in the list. The speed test sits on the same page.

### Battery (from the real modem)
Off its charger the modem gives no percentage, only a coarse level 0 to 4 (`battery_pers` "2", `battery_vol_percent` blank); on the charger nothing at all. `ModemReading.batteryCoarse`, `batteryLow` (20 % or less, or level 0 or 1), `batteryFine` (25 % or more, or level 2 or more; true when nothing is given). `Words.battery`: "78 %" or "2 of 4 bars". The Battery tile, pointer words, graph heading, the amber reason and the notice use it. Before: a coarse level was turned into a made-up percentage (level × 25, so "50 %"). The graph still draws the coarse level as `batteryShown`.

### Settings, notices, keys
New settings (UserDefaults): `restartWhenStuck` (off at first), `paragonOn` (on at first). `noticeSwitches` gained `today` and `week` (on; a saved 0.1 value without them opens with them on). `NoticeMemory` gained `todayTold`, `weekTold`, `paragonTold`; `Kept` gained `pastCards`, `deviceCounter`, `textNotes`; `DataPackage` gained `cost`, `plan`, `textDate`, `usedTextDate`; `Place` gained `signalSum`, `signalCount`; `UsageCounter` gained `hours`. All are read tolerantly, so a 0.1 file opens. Settings blocks: Notices (7 switches), Reconnect by itself, When the modem hangs, PARAGON (the data blue (Palette.data; the slate grey first chosen shared grey with "off", changed at the sign check).

### Checks from outside (new)
`--texts [--modem <host>]`: reads the messages from the modem, prints how many operator texts were read and what they would change in the saved package; saves nothing. `--paragon-outbox <path>`: the PARAGON waiting list for this run.

### Tests
56 rule tests in `Core/Tests/SimCardCoreTests` (0.1.3 had 40; 16 are new in `Round2Tests.swift`: operator texts, a new card from a text, the first-day guess replaced, used text raises only, used text of an older card, price, hours, today, week, hang, devices and live rows, device counter, signal at a place, PARAGON task, tolerant reading, speed figure). Screens: `--snapshots` with invented values.

### Not proven on the real modem yet (0.2)
Proven on the real modem (read only): the operator's text forms above, the figures the app takes from them, the device history list, the coarse battery level, and the count against the modem's own count (a few MB apart over several GB). NOT tried for real: the four buttons, writing, deleting and marking texts, balance codes and their menus, changing Roaming or the network, the speed test, the English translation, the PARAGON line (PARAGON's side reading it), the restart when the modem hangs, and `now.json` read by Deck Mate (not built yet). The 0.1 list above still holds for the rest.


### Sign check before 0.2 (27 Nov 2026)
- "Needs you" was amber `#B45309`, nearly the devices' orange `#C2570C` by day: now golden yellow `#9A7000` / night `#FFC933` (fills `#A87B00` / `#B08400`). The menu bar mark, the notes in the panel and every amber word follow.
- The Price tile was wine red, too close to the danger red: now mustard `#7A6008`. The five tiles on the New card page (blue, olive, plum, slate, mustard) only tell the tiles apart; one sign says so.
- The PARAGON block in Settings was slate grey, which also means "off": now the data blue.

## 0.4.3 (build 10), 4 Dec 2026 — Open at login on by default

The owner found the app did not open at computer start. Cause: `LoginItem.checkAtStart` saved "what is set now" (off) on the first start. Now: with no saved answer it saves on and writes the keeper's start order; the Mac login list entry is registered in the same start by the existing check. A saved answer is never changed. Guide: no part changed. What's new: 0.4.3 entry. No Core change, no new test.
