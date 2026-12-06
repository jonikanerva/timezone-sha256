# STACK.md — timezone (Swift 6, AppKit and SwiftUI, Xcode)

Technology, commands, and evidence. Use with `DOCTRINE.md` and `CLAUDE.md`.

## 0. Project shape

- **Shape:** one native macOS menu bar app. Project `timezone.xcodeproj`
  (Xcode 27 `project.xcproj` format), app target `timezone`, shared scheme
  `timezone`. The local Swift package `Packages/TimezoneCore` holds the logic.
- **Product:** the app product is `Timezone.app` (`PRODUCT_NAME =
  Timezone`). `PRODUCT_MODULE_NAME = timezone` keeps the Swift module name
  of the target lower-case. The bundle identifier is
  `com.calmdonut.timezone`.
- **App icon:** the Icon Composer document `timezone/AppIcon.icon` is the
  icon source. `swift scripts/make-icon.swift` writes its `icon.json` and
  `Assets/mark.png`. The build makes all icon sizes from the document.
- **Tests:** the unit-test target `TimezoneTests` compiles the files in
  `Packages/TimezoneCore/Tests/TimezoneCoreTests`. Xcode does not expose
  package test targets in this project, so the project target runs them.
  `swift test` runs the same files in the package.
- **Project risk:** one user, the owner. A failure shows a wrong time or
  loses the location list, which the user can add again. No network.
- **High-class surfaces:**
  - The stored settings format: the code that encodes and decodes the
    location list.
  - `timezone/timezone.entitlements` and the signing build settings of the
    `timezone` target (`CODE_SIGN_*`, `ENABLE_APP_SANDBOX`,
    `ENABLE_HARDENED_RUNTIME`).
  - The release path (§15).
  - The check gates: `Makefile` and `.swift-format`.
- Every other surface has the light class.
- **Critical path:** the main actor, one display frame. The app uses
  `TimezoneCore` for the panel logic. `TimezoneCore` imports no AppKit and no
  SwiftUI.
- **App type:** agent app (`INFOPLIST_KEY_LSUIElement = YES`). No Dock icon,
  no window at launch. An AppKit life cycle (`@main` with
  `NSApplication.run()`) starts the app. The app has no SwiftUI `App`.
- **App category:** Utilities
  (`INFOPLIST_KEY_LSApplicationCategoryType = public.app-category.utilities`).

## 1. Language and runtime

- **Toolchain:** Xcode 27.2 (build 27B52), Swift 6.4.2, macOS 27.2 SDK,
  `swift-format` 6.4.4 from the Xcode toolchain.
- **Language mode:** `SWIFT_VERSION = 6.0`, `SWIFT_STRICT_CONCURRENCY =
  complete`, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` in the app target.
  The package uses tools version 6.4 and `swiftLanguageModes: [.v6]`.
- **Warnings:** `make build` and `make test` set
  `SWIFT_TREAT_WARNINGS_AS_ERRORS=YES`. The package treats all warnings as
  errors. `BuildProject` in Xcode reports warnings but does not fail on them.
- **Minimum runtime:** macOS 27.0 (`MACOSX_DEPLOYMENT_TARGET = 27.0`,
  package platform `.macOS(.v27)`). `SUPPORTED_PLATFORMS = macosx`.
- **Package manager:** SwiftPM. Zero external (third-party) packages, so no
  `Package.resolved`. The only package is the local `Packages/TimezoneCore`.
- **Environment:** `make setup` checks the Xcode version and build,
  `swift-format`, `mise`, and `gitleaks` 8.30.1 (run through `mise x`).

## 2. Frameworks

| Concern    | Framework                                    | State                                     |
| ---------- | -------------------------------------------- | ----------------------------------------- |
| Menu bar   | AppKit `NSStatusItem`, `NSPopover`           | In use (status item, popover)             |
| Views      | SwiftUI in `NSHostingController`             | In use (popover content)                  |
| State      | Observation (`@Observable`)                  | In use (`PanelModel`)                     |
| Storage    | `UserDefaults` (§5)                          | In use (settings)                         |
| Logging    | `os.Logger`                                  | In use (status item, panel)               |
| Logic      | `TimezoneCore`, Foundation only              | In use (panel rules, settings, search)    |
| Login item | ServiceManagement `SMAppService.mainApp`     | In use (open at login switch)             |
| Text       | String Catalog, English only                 | In use (`timezone/Localizable.xcstrings`) |
| Tests      | Swift Testing (`@Test`, `@Suite`, `#expect`) | In use                                    |
| Formatting | `swift-format`, repo `.swift-format`         | In use, 4-space indentation, no SwiftLint |

**Text:** `timezone/Localizable.xcstrings` holds every user-visible string of
the app: `Text` literals and `String(localized:)` values for AppKit titles and
labels. `timezone/timezone-InfoPlist.xcstrings` holds the bundle name. A
build in Xcode (`BuildProject`) adds new strings to the catalogs. The `make`
targets do not change the catalogs. Text that `TimezoneCore` makes,
for example default location names and time texts, is not in a catalog. No
`.strings` files.

**Status item:** the item opens only through
`NSStatusItem.expandedInterfaceDelegate` (macOS 27). The button has no target
and no action, and the item has no `NSMenu`. `PopoverPresenter` is the only
type that knows `NSPopover`. While a session is open, `NSEvent` monitors
watch mouse-down events (global and local) and the Escape key (local). A
click outside the popover or on the item cancels the session at once. The
Escape key first cancels a rename, then clears the search field, and only
then cancels the session (`EscapeAction`). The global
mouse monitor needs no Accessibility permission. The popover asks for
activation with `NSApp.activate()` and gives activation back to the
previous app when it closes. A main menu with the standard Edit items makes
the Edit key equivalents work in an agent app.

**Panel:** `PanelView` in an `NSHostingController` with
`sizingOptions = .preferredContentSize`, fixed width 320 pt. The popover
height follows the content and never scrolls. One main-actor `@Observable`
`PanelModel` owns the settings, the displayed instant, and the text field
state. The app layer injects the time source and the user's time zone.

## 3. Build and verify commands

| Variable      | Command                | What it runs                                                             |
| ------------- | ---------------------- | ------------------------------------------------------------------------ |
| `$FORMAT_CMD` | `make format`          | `swift-format format --in-place` on `timezone/`, `Packages/`, `scripts/` |
| `$LINT_CMD`   | `make lint`            | `swift-format lint --strict` on the same paths                           |
| `$BUILD_CMD`  | `make build`           | `xcodebuild build`, scheme `timezone`, warnings as errors                |
| `$TEST_CMD`   | `make test`            | `xcodebuild test`, scheme `timezone`, at least one test                  |
| `$VERIFY_CMD` | `make test-all`        | lint, build, entitlements check, test, `gitleaks git`                    |
| (release)     | `make release`         | Developer ID package in `build/release/` (§15)                           |
| (release)     | `make release-dry-run` | the release build path, ad hoc signed, not distributable (§15)           |
| (install)     | `make install`         | the dry-run release build, copied to `/Applications` (§15)               |

**Test count:** `make test` reads the test result summary. The target fails
when the run has zero tests or zero passed tests.

**Entitlements check:** `make entitlements` checks two things. The source
file `timezone/timezone.entitlements` must hold only
`com.apple.security.app-sandbox`. The signed Debug app from `make build` must
hold exactly one entitlement with a true value:
`com.apple.security.app-sandbox`. The check ignores
`com.apple.security.get-task-allow`, because Xcode adds it to Debug builds.
The second check also finds entitlements that come from capability build
settings, for example `ENABLE_OUTGOING_NETWORK_CONNECTIONS`. Run the check
after `make build` and before `make test`, because the test build adds
temporary keys to the Debug app. `make test-all` uses this order.

**Fast check:** `make light` runs `make lint` and `swift test` in
`Packages/TimezoneCore`. It does not build the app.

In Xcode, `BuildProject` and `RunAllTests` run the scheme `timezone`. The
`Makefile` writes output to `build/` and runs heavy commands with `nice -n 19`.

**Sandbox gap:** in the Claude Code sandbox, `make setup`, `make lint`,
`gitleaks`, and the entitlements check (after `make build`) pass.
`make format` fails (it cannot
save files). `make build`, `make test`, and `make light` fail (package
resolution, the module cache, and the nested `sandbox-exec` of SwiftPM are
blocked). Run these four targets outside the sandbox. Outside the sandbox
all targets pass. In the sandbox, `nice` prints
`setpriority: Operation not permitted` and runs at normal priority.

**Freshness and vulnerability checks:** compare Xcode 27.2 (27B52) with
the latest stable Xcode release and with Apple security releases. Zero
external packages, so no package scanner is needed. Add one with the first
external package.

## 4. Performance budgets

UI frame: 16.7 ms at 60 Hz. Cold start, memory, and bundle size: not
measured yet.

## 5. Persistence shape

- **Storage:** preferences in `UserDefaults`: the location list and the
  24-hour switch. `VISION.md` lists the stored data.
- **Format:** one versioned JSON value (`SettingsStore`, version 1) under the
  key `com.calmdonut.timezone.settings`. On a decode failure, the store keeps
  the stored data in a backup key and the panel shows an error. A failed save
  also shows an error.
- **Default:** on a new installation, the 24-hour switch follows
  `Locale.current.hourCycle`, which includes the choice in System Settings.
- **Forbidden:** any data that leaves the device.

## 6. Approved dependencies

None. A new package needs the P2 assessment in its PR and an entry here.

## 7. Reject list

- `ObservableObject`, `@StateObject`, `@ObservedObject`, `@Published`.
- `@unchecked Sendable`, `nonisolated(unsafe)`, `@preconcurrency` without an
  inline reason. `DispatchQueue.main.async` to silence an isolation error.
- `print()` in shipped code. Force unwrap and `try!` outside tests. Manual
  UTC offset arithmetic (§10).
- AppKit or SwiftUI imports in `TimezoneCore`.

## 8. Logging and privacy

`os.Logger` with subsystem `com.calmdonut.timezone`, one category per
area; location names use `.private`. No crash reporter,
analytics, or telemetry. `timezone/PrivacyInfo.xcprivacy` declares the
`UserDefaults` required-reason API with the reason `CA92.1` (data that only
the app reads and writes), no tracking, and no collected data.

## 9. Background and lifecycle

No background work, no helper. While the popover is open, one task wakes at
each whole-minute boundary (`MinuteTick`) and updates the time. No task runs
while the popover is closed.

**Login item:** the open at login switch uses `SMAppService.mainApp`. The
system status is the only source of truth. The settings do not store the
state. The panel reads the status when the popover opens and after each
change. On registers, off unregisters. `LoginItemState` in `TimezoneCore` maps
the status to the switch value and the text under the switch: an approval
text for "requires approval", and an error text when the status after a
change differs from the requested value. A revision counter rebuilds the
switch after each attempt. VoiceOver announces a new text. `LoginItemClient` in the app target
is the only type that imports ServiceManagement.

## 10. Time and time zones

- `Date` is an instant. `TimeZone` and `Calendar` convert it for display.
- Store a location as an IANA time zone identifier and a custom name.
- Never compute UTC offsets by hand. Tests inject the current time and the
  time zone, and cover a daylight saving change.

## 11. Design and accessibility

- Apple Human Interface Guidelines for macOS. System controls only. Each
  control has an accessibility label. The keyboard opens and closes the
  popover. No UI automation: the manual check list in §14 replaces it.

## 12. Best practices source

Apple developer documentation and the Xcode `DocumentationSearch` tool.

## 13. Scoped exceptions

None.

## 14. Applicability and evidence

- P1, P6: acceptance criteria and check results in the PR.
- P3, P5, P6: `make test-all` (lint, zero-warning build, entitlements
  check of the source file and the signed app, Swift Testing with at least
  one test, `gitleaks git` over committed history).
- **Gaps:** no CI (local checks are the gate), no UI automation (manual
  check list below), no package scanner while zero external packages exist.

**Manual check list** (macOS 27.2, run when a change touches the UI):

1. The app launches.
2. A click on the item opens the popover. A click on the item, elsewhere in
   the menu bar, or anywhere outside the popover closes it, and so does the
   Escape key. The next click on the item opens it again. The keyboard opens
   and closes it.
3. No text field has focus when the popover opens. The chevron opens the
   settings section, and the search field then has focus. Search, add,
   rename, remove, the slider, the 24-hour switch, and Quit work. The
   popover grows and shrinks with the content. Escape cancels a rename, then
   clears the search, then closes the popover. Escape during input method
   typing goes to the text field.
4. Open at login: switch on, and the app shows in System Settings > General >
   Login Items. Switch off, and the app goes away from that list. After the
   popover opens again, the switch shows the state in System Settings. A
   failed change shows the error text, and the switch shows the real state.
5. VoiceOver reads a label for each control, and reads the visible switch
   texts only once. With Keyboard navigation on in System Settings, Tab
   reaches the slider, each name and remove button, the chevron, and, in the
   open section, the search field, both switches, and Quit. Light and dark
   appearance.

## 15. Release, recovery, and maintenance

- **Signing in development:** "Sign to Run Locally" (`CODE_SIGN_IDENTITY =
  -`, `CODE_SIGN_STYLE = Manual`), no team. App Sandbox is on.
  `ENABLE_HARDENED_RUNTIME = YES`. Xcode drops the hardened runtime for ad
  hoc Debug builds. The Release archive keeps the runtime flag.
- **Release command:** `make release TEAM_ID=<team identifier>` runs
  `scripts/release.sh release`. `NOTARY_PROFILE` names the `notarytool`
  keychain profile (default `timezone-notary`). The team identifier and the
  credentials never go into the repository. RELEASE.md lists the one-time
  owner steps.
- **Steps:** preflight (Xcode pin, team identifier format, a valid
  "Developer ID Application" identity for the team, the keychain profile
  with `notarytool history`, a clean tree on `main`, `HEAD` equal to
  `origin/main` after `git fetch origin main`, `MARKETING_VERSION`, no tag
  for the version) → Release archive with Developer ID signing,
  `ENABLE_HARDENED_RUNTIME=YES`, and `--timestamp` → copy the app out of
  the archive → signature check → zip → `notarytool submit --wait
  --timeout 1h`, status must be `Accepted` → `stapler staple`, at most 3
  tries → zip `timezone-<version>.zip.tmp` → check the app in that zip
  again, `stapler validate`, `spctl --assess --type execute` (source
  "Notarized Developer ID") → rename to
  `build/release/timezone-<version>.zip` → path and SHA-256. A failed run
  leaves no file with the final name.
- **Signature check:** `codesign --verify --deep --strict`, the hardened
  runtime flag, the Developer ID authority and team, a secure timestamp,
  signed entitlements exactly `{"com.apple.security.app-sandbox": true}`
  (no `get-task-allow`), bundle identifier `com.calmdonut.timezone`, the
  version.
- **Zip:** `ditto -c -k --norsrc --noextattr --noacl --keepParent`. Without
  these options, local metadata (`com.apple.provenance`) adds `._` files.
  The script fails when the zip holds `._` files.
- **Failure:** each step stops the run with the cause and the fix command.
  A missing team identifier, certificate, or keychain profile stops the
  run in preflight, before the build. After a notarization timeout, the
  script prints the `notarytool wait` command. A rerun builds and
  notarizes again.
- **Dry run:** `make release-dry-run` runs the same archive, copy,
  signature check, zip, zip check, and rename with an ad hoc signature.
  It makes no network call: it skips the team, the identity, the profile,
  the `main` and `origin/main` checks, notarization, stapling, and
  Gatekeeper. A dirty tree gives a warning. The zip
  `timezone-<version>-dryrun-NOT-DISTRIBUTABLE.zip` is not distributable.
  Run both release targets outside the Claude Code sandbox, as `make
  build`.
- **Local install:** `make install` runs the dry-run release build and
  copies `Timezone.app` to `INSTALL_DIR` (default `/Applications`). The
  copy replaces an earlier copy there. The app has an ad hoc signature, runs
  only on this Mac, and is not distributable. The command refuses when the
  app runs from the destination. Run it outside the Claude Code sandbox, as
  `make build`.
- **Proven by the release run of version 1.0 on 2026-12-06 (Xcode
  27.2):** `make release` passes all steps in one run. Preflight passes,
  including the identity, the keychain profile, and the `origin/main`
  check. The keychain profile of this run holds an App Store Connect API
  key. The signature check finds a valid signature, the hardened runtime
  flag, the Developer ID authority and team, a secure timestamp, only the
  app sandbox entitlement, and bundle identifier `com.calmdonut.timezone`
  with version 1.0. Notarization returns `Accepted`. `stapler staple`
  passes on the first try. `stapler validate` and `spctl` (source
  "Notarized Developer ID") accept the app. The zip holds only
  `Timezone.app` and no `._` files. The app is arm64 only. The publish
  commands pass. The zip from GitHub Releases has the same SHA-256 as the
  local zip, and `stapler validate` and `spctl` accept its app.
- **Proven on 2026-12-06:** the app from the GitHub Releases zip of
  version 1.0 opens and works on the owner's Mac. The `.p12` export of the
  Developer ID certificate and its private key from Keychain Access works.
- **Proven on 2026-12-05 (Xcode 27.2):** the dry run passes. The archived
  app is arm64 only, has the hardened runtime flag, and holds only the app
  sandbox entitlement. The zip holds only `Timezone.app`. A failed zip
  check leaves no file with the final name. Without a
  Developer ID certificate, `make release TEAM_ID=...` stops in preflight
  with a non-zero exit code and starts no build.
- **Unproven:** the notarization timeout path, the stapling retry path,
  the keychain access prompt, and the import of the `.p12` backup on a new
  Mac.
- **Publish:** manual, after `make release` succeeds: a signed tag
  `v<version>`, `git push origin v<version>`, and `gh release create
  v<version> <zip> --verify-tag`. RELEASE.md lists the commands. The
  release command does not tag, push, or publish.
- **After-release checks:** download the zip from GitHub Releases on
  another user account or another Mac. On first open, macOS shows only
  the "downloaded from the Internet" question with an Open button, and no
  "cannot be opened" or "Apple could not verify" message. Finder > Get
  Info shows the new version.
- **Recovery:** to replace a bad release, publish a new version on GitHub
  Releases. The app has no in-app updater. Users download the new zip.
  The owner keeps a `.p12` backup of the Developer ID
  certificate and its private key (RELEASE.md, one-time step 5). On a new
  Mac, import that file. Without the private key, create a new Developer
  ID certificate.
- **Data migration:** version 1.0 stores the settings in format version 1
  (§5). A change of the stored settings format needs a migration from
  format version 1.
- **Dependencies:** adopt a new stable Xcode release after `make test-all`
  passes on it. Update the pins in §1 and in `Makefile`.
- **Infrastructure:** GitHub Releases hosts the zip. The Apple notary
  service notarizes it. The app itself uses no service.
