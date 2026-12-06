# Release

A release is a zip file on GitHub Releases.
The zip holds the app with a Developer ID signature and a stapled notarization ticket.
`make release` makes the zip.
The command does not tag, push, or publish anything.

`make release-dry-run` runs the same build steps with an ad hoc signature and without notarization.
Use it to test the build path.
Its zip is not distributable.

## One-time steps

Do these steps once on the Mac that makes releases.
You need a membership in the Apple Developer Program.

1. Create the certificate.
   Open Xcode > Settings > Apple Accounts.
   Select your Apple Account and your team, then click Manage Certificates.
   Click + and select "Developer ID Application".

   Xcode can refuse with the message "This operation can only be performed by the Account Holder".
   Xcode can show this message also to the Account Holder.
   Then use the browser route:

   - In Keychain Access, select Keychain Access > Certificate Assistant > Request a Certificate From a Certificate Authority.
   - In User Email Address, type the email address of your Apple Account.
     In Common Name, type your name.
     Leave CA Email Address empty.
     Select "Saved to disk" and save the `.certSigningRequest` file.
   - Open [developer.apple.com/account/resources/certificates/add](https://developer.apple.com/account/resources/certificates/add).
     Select "Developer ID Application" and the G2 Sub-CA.
     Upload the `.certSigningRequest` file.
   - Download the `.cer` file.
     Double-click the `.cer` file.
     Keychain Access adds the certificate to the login keychain.
   - Run `security find-identity -v -p codesigning`.
     The output must show the line `Developer ID Application: <name> (<team identifier>)`.
2. Create the notarization credentials.
   `notarytool` accepts two kinds of credentials.
   Select one option.
   The app-specific password belongs to your personal Apple Account and is not specific to this app.
   The API key belongs to the developer team.

   - Option A, an app-specific password:
     Sign in at [account.apple.com](https://account.apple.com).
     Open Sign-In and Security > App-Specific Passwords and create a password.
     Name it, for example, "timezone notary".
   - Option B, an App Store Connect API team key:
     Open App Store Connect > Users and Access > Integrations > App Store Connect API > Team Keys.
     Create a key with the role Developer.
     Download the `.p8` file.
     You can download the `.p8` file only once.
     Write down the key ID and the issuer ID.

   Keep the credentials for step 4.
3. Find your team identifier.
   Sign in at [developer.apple.com/account](https://developer.apple.com/account) and open Membership details.
   The Team ID has 10 letters and digits.
   After step 1, `security find-identity -v -p codesigning` also shows it in parentheses at the end of the line "Developer ID Application: ...".
4. Save the notarization credentials in the keychain.
   `make release` works with both options, because the command uses only the keychain profile name.

   For option A, replace `<Apple Account email>` with the email address of your Apple Account.
   Replace `<team identifier>` with the Team ID from step 3.

   ```sh
   xcrun notarytool store-credentials timezone-notary --apple-id <Apple Account email> --team-id <team identifier>
   ```

   The command asks for the password.
   Type the app-specific password from step 2.

   For option B, replace `<path to the .p8 file>`, `<key ID>`, and `<issuer ID>` with the values from step 2.

   ```sh
   xcrun notarytool store-credentials timezone-notary --key <path to the .p8 file> --key-id <key ID> --issuer <issuer ID>
   ```

5. Make a backup of the certificate and its private key.
   Open Xcode > Settings > Apple Accounts, select your team, and click Manage Certificates.
   Control-click the "Developer ID Application" certificate and select Export Certificate.
   If Xcode does not show the certificate, open Keychain Access > login > My Certificates, Control-click the "Developer ID Application" certificate, and select Export.
   Give a strong password, and save the `.p12` file and its password in a safe place, for example a password manager.
   Without the private key, the certificate cannot sign.
   For option B, keep the `.p8` file in the same place as the `.p12` file.

When `make release` runs, macOS can ask for your login keychain password for `codesign` or `notarytool`.
Type your macOS login password and click Always Allow.

## Make a release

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
   git tag -s v<version> -m "Timezone <version>" <commit>
   git push origin v<version>
   gh release create v<version> build/release/timezone-<version>.zip --verify-tag \
     --title "Timezone <version>" --notes "SHA-256: <SHA-256>"
   ```

5. Check the release.
   Download the zip from GitHub Releases on another user account or another Mac.
   Open the app.
   macOS shows only the question that the app was downloaded from the Internet, with an Open button.
   macOS must not show a "cannot be opened" or "Apple could not verify" message.
   Finder > Get Info on the app must show the new version.
6. Update the download link in `README.md`.
   Set the link text to `Download Timezone <version>`.
   Set the link to `https://github.com/jonikanerva/timezone/releases/download/v<version>/timezone-<version>.zip`.
   Merge the change to `main`.
