<img src=".github/readme-icon.png" width="128" alt="Timezone app icon">

# Timezone

Timezone is a macOS menu bar app that shows the time in several time zones at a glance.
A slider answers the question "What time is it there when it is X here?".

## Features

- All locations are visible at once. The popover never scrolls.
- The time slider moves over the current day. Each location shows its time at the slider value. On release, the times return to the current time.
- Each location shows its time in a day pill with a sun or in a night pill with a moon.
- The list sorts the locations west to east automatically.
- The search finds time zones in the system time zone list. You give each location a custom name.
- The clock uses the 12-hour or the 24-hour format.
- The app can open at login.

## Install

[Download Timezone 1.0](https://github.com/jonikanerva/timezone/releases/download/v1.0/timezone-1.0.zip).
All releases are at https://github.com/jonikanerva/timezone/releases.

1. Download the zip with the link above.
2. Double-click the zip to open it.
   Finder makes `Timezone.app`.
3. Move `Timezone.app` to the Applications folder.
4. Open the app.
   On the first open, macOS asks you to confirm that the app comes from the Internet.
   Click Open.
   The app shows as a globe icon in the menu bar.
   The app has no Dock icon and no window.

The app has a Developer ID signature, and Apple notarizes it.

## Requirements

- macOS 27 or later.
- A Mac with Apple silicon.

## Privacy

- All data stays on the device.
- The app uses no network.
- The app has no analytics and no telemetry.
- The app runs in the App Sandbox.

## Build from source

You need:

- macOS 27 or later.
- Xcode 27.2 (build 27B52).
- [mise](https://mise.jdx.dev) (`brew install mise`). The checks use mise to run gitleaks.

Steps:

1. Run `make setup`. The command checks the tools.
2. Run `make build`. The command builds the app.
   The Debug build of the app is `build/DerivedData/Build/Products/Debug/Timezone.app`.
3. Run `make install`. The command builds the app and puts `Timezone.app` in `/Applications`.
   The build has an ad hoc signature, so it runs only on this Mac.
   Quit the app before you run the command again.

Maintainers make releases with the steps in [RELEASE.md](RELEASE.md).

## Licence

Timezone uses the MIT License.
See [LICENSE](LICENSE).
