# timezone

Timezone is a menu bar app for macOS.
The app shows the time in several locations at a glance.
A slider shows the time in each location at a different time of your day.

## Requirements

- macOS 27 or later.

## Status

The app is in development.
No release is available yet.

## Build from source

You need:

- macOS 27 or later.
- Xcode 27.2 (build 27B52).
- [mise](https://mise.jdx.dev) (`brew install mise`). The checks use mise to run gitleaks.

Steps:

1. Run `make setup`. The command checks the tools.
2. Run `make test-all`. The command runs all checks and tests.
3. Open `timezone.xcodeproj` in Xcode.
4. Select the scheme `timezone` and click Run.
   The build makes the app `Timezone.app`.

## Credits

Timezone is a new implementation.
[Hovrly](https://github.com/tarutin/hovrly) by Alexey Tarutin (Treasy, OU) is the inspiration for Timezone.
This repository contains no Hovrly source files.

## Licence

timezone uses the MIT License.
See [LICENSE](LICENSE).
