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

## Release

A release is a zip file on GitHub Releases.
The zip holds the app with a Developer ID signature and a stapled notarization ticket.
`make release` makes the zip.
The command does not tag, push, or publish anything.

`make release-dry-run` runs the same build steps with an ad hoc signature and without notarization.
Use it to test the build path.
Its zip is not distributable.

### One-time steps

Do these steps once on the Mac that makes releases.
You need a membership in the Apple Developer Program.

1. Create the certificate.
   Open Xcode > Settings > Accounts.
   Select your Apple ID and your team, then click Manage Certificates.
   Click + and select "Developer ID Application".
2. Create an app-specific password.
   Sign in at [account.apple.com](https://account.apple.com).
   Open Sign-In and Security > App-Specific Passwords and create a password.
   Name it, for example, "timezone notary".
   Keep the password for step 4.
3. Find your team identifier.
   Sign in at [developer.apple.com/account](https://developer.apple.com/account) and open Membership details.
   The Team ID has 10 letters and digits.
   After step 1, `security find-identity -v -p codesigning` also shows it in parentheses at the end of the line "Developer ID Application: ...".
4. Save the notarization credentials in the keychain.
   Replace `<Apple ID>` with the email address of your developer account.
   Replace `<team identifier>` with the Team ID from step 3.

   ```sh
   xcrun notarytool store-credentials timezone-notary --apple-id <Apple ID> --team-id <team identifier>
   ```

   The command asks for the password.
   Type the app-specific password from step 2.
5. Make a backup of the certificate and its private key.
   Open Xcode > Settings > Accounts, select your team, and click Manage Certificates.
   Control-click the "Developer ID Application" certificate and select Export Certificate.
   Give a strong password, and save the `.p12` file and its password in a safe place, for example a password manager.
   Without the private key, the certificate cannot sign.

When `make release` runs, macOS can ask for your login keychain password for `codesign` or `notarytool`.
Type your macOS login password and click Always Allow.

### Make a release

1. Set the new version in Xcode > target timezone > General > Version, and merge the change to `main`.
2. Switch to `main` with a clean working tree:

   ```sh
   git switch main
   git pull --ff-only
   ```

3. Make the zip:

   ```sh
   make release TEAM_ID=<team identifier>
   ```

   If you used a profile name other than `timezone-notary` in one-time step 4, add `NOTARY_PROFILE=<name>`.
   Each failure shows the cause and the command that fixes it.
   On success, the command shows the path of the zip (`build/release/timezone-<version>.zip`) and its SHA-256.
   The zip gets this name only after all checks pass.
4. Publish the zip.
   `make release` does not do this step.
   At the end, `make release` prints these commands with the version, the commit, and the SHA-256 filled in:

   ```sh
   git tag -s v<version> -m "timezone <version>" <commit>
   git push origin v<version>
   gh release create v<version> build/release/timezone-<version>.zip --verify-tag \
     --title "timezone <version>" --notes "SHA-256: <SHA-256>"
   ```

5. Check the release.
   Download the zip from GitHub Releases on another user account or another Mac.
   Open the app.
   macOS shows only the question that the app was downloaded from the Internet, with an Open button.
   macOS must not show a "cannot be opened" or "Apple could not verify" message.
   Finder > Get Info on the app must show the new version.

## Credits

Timezone is a new implementation.
[Hovrly](https://github.com/tarutin/hovrly) by Alexey Tarutin (Treasy, OU) is the inspiration for Timezone.
This repository contains no Hovrly source files.

## Licence

timezone uses the MIT License.
See [LICENSE](LICENSE).
