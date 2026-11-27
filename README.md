# AMS SimCard Menu

AMS SimCard Menu is a small Mac menu bar app that keeps full control of a mobile SIM-card modem: a battery-powered 4G pocket modem that is on the Mac by cable and has its own Wi-Fi. It is made for one person who buys a new prepaid card every 28 days and wants to see, at a glance, whether the internet is up, how much data is left and how many days the card still has.

One small hand-drawn SIM card sits in the menu bar. Blue: the mobile internet is up and nothing needs you. Amber: something needs you (the battery is low, 80 % of the package is used, the package ends in 3 days or less, the password is missing or wrong, the SIM card is not ready). Grey: no mobile internet, or the modem does not answer. A click opens a panel with the data left, the signal, the battery, the speed, the devices, and buttons for the internet, the Wi-Fi, a restart and turning the modem off. A window has six pages: Graphs, Map of the places where the Mac used the modem, Messages, Balance code, New card (the 28-day countdown and the steps for the day a new card goes in) and Devices.

All values in this repository are invented.

It is a personal app for an Apple Silicon Mac, macOS 15 or later. Use it at your own risk.

## What it needs

- The modem, on the Mac by cable or on its Wi-Fi, at its own address (by default `192.168.188.1`).
- The modem's password, typed once in Settings. It is kept in the Mac's keychain, and the app sends it only to the modem.

## Build and install

```
xcodegen generate
xcodebuild -scheme "AMS SimCard Menu" -configuration Release -derivedDataPath build build
Tools/install.sh
```

## Pictures

All values in these pictures are invented.

![The panel by day](Docs/pictures/panel-fine-day.png) ![The panel by night](Docs/pictures/panel-fine-night.png)

![The Graphs page](Docs/pictures/window-graphs-day.png)

![The mark in the menu bar: blue, amber, grey](Docs/pictures/menubar-day.png)

## Rule tests

```
swift test --package-path Core
```

`python3 Tools/fake-modem.py` is a pretend modem with invented values, for checks without the real one.

The full specification is in `Docs/SPEC.md`; what the modem's own page answers is in `Docs/MODEM-API.md`.

This repository contains no personal data: no real passwords, phone numbers, places or figures.
