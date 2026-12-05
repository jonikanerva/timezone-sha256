#!/bin/bash
# Builds the release package of timezone. STACK.md §15 describes the release
# path.
#
# Usage:
#   scripts/release.sh release   Developer ID signing, notarization, stapled
#                                ticket. Needs TEAM_ID and NOTARY_PROFILE.
#                                Runs "git fetch origin main" and needs HEAD
#                                to be origin/main.
#   scripts/release.sh dry-run   Ad hoc signing, no notarization. The package
#                                is NOT distributable. Makes no network call:
#                                it skips the fetch, the branch check, and
#                                the notary service.
#
# The Makefile sets XCODE_VERSION and XCODE_BUILD. Run "make release" or
# "make release-dry-run" instead of this script.
#
# The script does not tag, push, or publish anything.

set -euo pipefail

MODE="${1:-}"
TEAM_ID="${TEAM_ID:-}"
NOTARY_PROFILE="${NOTARY_PROFILE:-timezone-notary}"
XCODE_VERSION="${XCODE_VERSION:-}"
XCODE_BUILD="${XCODE_BUILD:-}"

PROJECT="timezone.xcodeproj"
SCHEME="timezone"
TARGET="timezone"
BUNDLE_ID="com.calmdonut.timezone"
# The product name of the target. The zip name follows the repository name.
APP_NAME="Timezone.app"
EXPECTED_ENTITLEMENTS='{"com.apple.security.app-sandbox":true}'
SIGNING_IDENTITY="Developer ID Application"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build/release"
LOGS="$OUT/logs"
ARCHIVE="$OUT/timezone.xcarchive"
APP_DIR="$OUT/app"
APP="$APP_DIR/$APP_NAME"
CHECK_DIR="$OUT/check"

step() { printf '\n==> %s\n' "$*"; }
info() { printf '    %s\n' "$*"; }

# fail <message> <fix command or instruction>
fail() {
    printf '\nerror: %s\n' "$1" >&2
    if [[ -n "${2:-}" ]]; then
        printf 'fix:   %s\n' "$2" >&2
    fi
    exit 1
}

# make_zip <app> <zip>: the --norsrc, --noextattr, and --noacl options keep
# local metadata (for example com.apple.provenance) out of the package. With
# that metadata, ditto adds "._" files. The unzip command then puts them into
# the bundle, and codesign reports "a sealed resource is missing or invalid". The stapled ticket is a normal
# file in the bundle, so the package keeps it.
make_zip() {
    ditto -c -k --norsrc --noextattr --noacl --keepParent "$1" "$2" ||
        fail "cannot make the zip $2" "check the free disk space and run again"
}

# show_log <file>: prints the end of a log file after a failed command.
show_log() {
    printf '\n--- last lines of %s ---\n' "$1" >&2
    tail -n 30 "$1" >&2 || true
    printf -- '--- end of log ---\n' >&2
}

case "$MODE" in
    release | dry-run) ;;
    *) fail "unknown mode: '$MODE'" "make release TEAM_ID=<team identifier>  or  make release-dry-run" ;;
esac

cd "$ROOT"

# ---------------------------------------------------------------- preflight

step "Preflight ($MODE)"

if [[ -z "$XCODE_VERSION" || -z "$XCODE_BUILD" ]]; then
    fail "XCODE_VERSION and XCODE_BUILD are not set" "run the script through make: make release or make release-dry-run"
fi
actual_xcode="$(xcodebuild -version 2>&1 || true)"
if [[ "$actual_xcode" != "$XCODE_VERSION"$'\n'"$XCODE_BUILD" ]]; then
    fail "need $XCODE_VERSION ($XCODE_BUILD), found: ${actual_xcode//$'\n'/ }" \
        "install that Xcode and run: sudo xcode-select -s /Applications/Xcode.app"
fi
info "Xcode: $XCODE_VERSION ($XCODE_BUILD)"

for tool in codesign ditto plutil shasum spctl; do
    command -v "$tool" >/dev/null || fail "$tool is missing" "install the Xcode command line tools: xcode-select --install"
done

if [[ "$MODE" == release ]]; then
    if [[ -z "$TEAM_ID" ]]; then
        fail "TEAM_ID is not set" \
            "make release TEAM_ID=<team identifier>  (README.md, section Release, shows where to find the team identifier)"
    fi
    if [[ ! "$TEAM_ID" =~ ^[A-Z0-9]{10}$ ]]; then
        fail "TEAM_ID must be 10 capital letters or digits, found: '$TEAM_ID'" \
            "copy the Team ID from https://developer.apple.com/account (Membership details)"
    fi
    info "team identifier: $TEAM_ID"

    identities="$(security find-identity -v -p codesigning 2>&1 || true)"
    if ! grep -F "\"$SIGNING_IDENTITY: " <<<"$identities" | grep -F "($TEAM_ID)\"" >/dev/null; then
        fail "no valid \"$SIGNING_IDENTITY\" certificate for team $TEAM_ID is in the keychain" \
            "create it in Xcode > Settings > Accounts > Manage Certificates > + > Developer ID Application, then check: security find-identity -v -p codesigning"
    fi
    info "signing identity: $SIGNING_IDENTITY ($TEAM_ID)"

    mkdir -p "$LOGS"
    # notarytool history contacts the notary service. It proves that the
    # keychain profile exists and that the credentials are valid.
    if ! xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" --output-format json \
        >"$LOGS/notary-profile.log" 2>&1; then
        show_log "$LOGS/notary-profile.log"
        fail "the notarytool keychain profile '$NOTARY_PROFILE' is missing or its credentials do not work" \
            "xcrun notarytool store-credentials $NOTARY_PROFILE  (README.md, section Release, one-time step 4)"
    fi
    info "notary profile: $NOTARY_PROFILE"
fi

dirty="$(git status --porcelain)"
if [[ -n "$dirty" ]]; then
    if [[ "$MODE" == release ]]; then
        printf '%s\n' "$dirty" >&2
        fail "the git working tree has changes; a release must come from a committed state" \
            "commit or remove the changes, then check: git status"
    fi
    info "warning: the git working tree has changes (allowed in a dry run)"
fi
branch="$(git rev-parse --abbrev-ref HEAD)"
if [[ "$MODE" == release ]]; then
    if [[ "$branch" != main ]]; then
        fail "a release must come from the main branch, found: $branch" "git switch main && git pull --ff-only"
    fi
    git fetch --quiet origin main ||
        fail "cannot fetch main from origin" "check the network connection, then run: git fetch origin main"
    if [[ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]]; then
        fail "the local main is not the same commit as origin/main" \
            "git pull --ff-only, or merge the local commits through a pull request first"
    fi
fi
commit="$(git rev-parse HEAD)"
info "commit: $commit ($branch)"

version="$( (xcodebuild -project "$PROJECT" -target "$TARGET" -configuration Release -showBuildSettings 2>/dev/null || true) |
    awk '$1 == "MARKETING_VERSION" && !found { print $3; found = 1 }')"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]; then
    fail "cannot read a valid MARKETING_VERSION for target $TARGET, found: '$version'" \
        "set MARKETING_VERSION (Xcode > target timezone > General > Version), for example 1.0"
fi
if [[ "$MODE" == release ]] && git rev-parse -q --verify "refs/tags/v$version" >/dev/null; then
    fail "the tag v$version already exists; each release needs a new version" \
        "raise MARKETING_VERSION in Xcode > target timezone > General > Version, commit, and run again"
fi
info "version: $version"

if [[ "$MODE" == release ]]; then
    FINAL_ZIP="$OUT/timezone-$version.zip"
else
    FINAL_ZIP="$OUT/timezone-$version-dryrun-NOT-DISTRIBUTABLE.zip"
fi
# The package gets its final name only after the last check passes. A failed
# run leaves only the .tmp file.
TMP_ZIP="$FINAL_ZIP.tmp"

# ------------------------------------------------------------------ archive

step "Release archive"

# The output folder belongs to this script only.
rm -rf "$OUT"
mkdir -p "$LOGS"

signing_settings=(
    CODE_SIGN_STYLE=Manual
    CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO
    ENABLE_HARDENED_RUNTIME=YES
    SWIFT_TREAT_WARNINGS_AS_ERRORS=YES
    GCC_TREAT_WARNINGS_AS_ERRORS=YES
)
if [[ "$MODE" == release ]]; then
    signing_settings+=(
        "CODE_SIGN_IDENTITY=$SIGNING_IDENTITY"
        "DEVELOPMENT_TEAM=$TEAM_ID"
        "OTHER_CODE_SIGN_FLAGS=--timestamp"
    )
else
    signing_settings+=("CODE_SIGN_IDENTITY=-")
fi

info "log: $LOGS/archive.log"
if ! nice -n 19 xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
    -destination 'generic/platform=macOS' -derivedDataPath "$OUT/DerivedData" \
    -archivePath "$ARCHIVE" "${signing_settings[@]}" archive >"$LOGS/archive.log" 2>&1; then
    show_log "$LOGS/archive.log"
    fail "xcodebuild archive failed" "read $LOGS/archive.log, fix the cause, and run again"
fi
info "archive: $ARCHIVE"

step "Copy the app out of the archive"

if [[ ! -d "$ARCHIVE/Products/Applications/$APP_NAME" ]]; then
    fail "the archive holds no Products/Applications/$APP_NAME" \
        "check that the target timezone has SKIP_INSTALL = NO, then run again"
fi
mkdir -p "$APP_DIR"
ditto "$ARCHIVE/Products/Applications/$APP_NAME" "$APP" ||
    fail "cannot copy the app out of the archive" "check the free disk space and run again"
info "app: $APP"

# ------------------------------------------------------------ verification

# verify_signature <app>: checks the signature, the hardened runtime, the
# entitlements, the bundle identifier, and the version.
verify_signature() {
    local app="$1"
    local details="$LOGS/codesign-details.txt"
    local entitlements="$LOGS/entitlements.plist"

    if ! codesign --verify --deep --strict --verbose=2 "$app" >"$LOGS/codesign-verify.log" 2>&1; then
        show_log "$LOGS/codesign-verify.log"
        fail "codesign --verify --deep --strict failed for $app" "read $LOGS/codesign-verify.log"
    fi
    info "codesign --verify --deep --strict: valid"

    codesign -d --verbose=4 "$app" >"$details" 2>&1 ||
        fail "cannot read the signature details of $app" "codesign -dv --verbose=4 \"$app\""

    if ! grep -Eq '^CodeDirectory .*flags=0x[0-9a-f]+\(.*runtime.*\)' "$details"; then
        fail "the signature has no hardened runtime flag" \
            "check ENABLE_HARDENED_RUNTIME = YES for target timezone; details: $details"
    fi
    info "hardened runtime: present"

    if [[ "$MODE" == release ]]; then
        grep -Eq "^Authority=$SIGNING_IDENTITY: .*\($TEAM_ID\)$" "$details" ||
            fail "the app is not signed with \"$SIGNING_IDENTITY\" of team $TEAM_ID" "read $details"
        grep -Eq "^TeamIdentifier=$TEAM_ID$" "$details" ||
            fail "the signature has the wrong team identifier" "read $details"
        grep -Eq '^Timestamp=' "$details" ||
            fail "the signature has no secure timestamp" \
                "check that codesign can reach timestamp.apple.com and run again; details: $details"
        info "authority: $SIGNING_IDENTITY ($TEAM_ID), secure timestamp: present"
    else
        grep -Eq '^Signature=adhoc$' "$details" ||
            fail "the dry run expects an ad hoc signature" "read $details"
        info "signature: ad hoc (dry run)"
    fi

    codesign -d --entitlements - --xml "$app" >"$entitlements" 2>"$LOGS/entitlements.log" ||
        fail "cannot read the entitlements of $app" "read $LOGS/entitlements.log"
    local actual
    actual="$(plutil -convert json -o - "$entitlements" 2>/dev/null || echo "(none)")"
    if [[ "$actual" != "$EXPECTED_ENTITLEMENTS" ]]; then
        fail "the signed entitlements must be exactly $EXPECTED_ENTITLEMENTS, found: $actual" \
            "remove the extra keys from timezone/timezone.entitlements and the capability build settings"
    fi
    info "entitlements: exactly com.apple.security.app-sandbox, no get-task-allow"

    local plist="$app/Contents/Info.plist"
    local bundle_id app_version
    bundle_id="$(plutil -extract CFBundleIdentifier raw -o - "$plist")" ||
        fail "cannot read CFBundleIdentifier from $plist" "plutil -p \"$plist\""
    app_version="$(plutil -extract CFBundleShortVersionString raw -o - "$plist")" ||
        fail "cannot read CFBundleShortVersionString from $plist" "plutil -p \"$plist\""
    [[ "$bundle_id" == "$BUNDLE_ID" ]] ||
        fail "the bundle identifier must be $BUNDLE_ID, found: $bundle_id" "check PRODUCT_BUNDLE_IDENTIFIER"
    [[ "$app_version" == "$version" ]] ||
        fail "the app version $app_version is not the preflight version $version" "run again from a clean state"
    info "bundle: $bundle_id $app_version"
}

step "Verify the signature"
verify_signature "$APP"

# ------------------------------------------------------------ notarization

if [[ "$MODE" == release ]]; then
    step "Notarize"

    upload_zip="$OUT/notary/timezone-$version-upload.zip"
    mkdir -p "$OUT/notary"
    make_zip "$APP" "$upload_zip"
    info "upload: $upload_zip"
    info "waiting for the notary service (at most 1 hour)"

    result="$OUT/notary/submit.json"
    submit_status=0
    xcrun notarytool submit "$upload_zip" --keychain-profile "$NOTARY_PROFILE" \
        --wait --timeout 1h --output-format json >"$result" 2>"$LOGS/notary-submit.log" || submit_status=$?

    submission_id="$(plutil -extract id raw -o - "$result" 2>/dev/null || true)"
    status="$(plutil -extract status raw -o - "$result" 2>/dev/null || true)"
    info "submission: ${submission_id:-unknown}, status: ${status:-unknown}, exit code: $submit_status"
    if [[ "$status" != Accepted ]]; then
        cat "$result" >&2 || true
        show_log "$LOGS/notary-submit.log"
        if [[ -n "$submission_id" && "$status" == "In Progress" ]]; then
            fail "the notary service did not finish within 1 hour (status: In Progress)" \
                "xcrun notarytool wait $submission_id --keychain-profile $NOTARY_PROFILE  (wait for status Accepted), then run make release again"
        fi
        if [[ -n "$submission_id" ]]; then
            fail "notarization did not succeed (status: ${status:-unknown})" \
                "xcrun notarytool log $submission_id --keychain-profile $NOTARY_PROFILE  (shows the cause)"
        fi
        fail "notarization did not start or did not finish" \
            "read $LOGS/notary-submit.log; to see earlier submissions: xcrun notarytool history --keychain-profile $NOTARY_PROFILE"
    fi

    step "Staple the ticket"
    # The ticket can reach the ticket service some time after the status
    # Accepted, so the script tries 3 times.
    stapled=no
    for attempt in 1 2 3; do
        if xcrun stapler staple "$APP" >"$LOGS/stapler-staple.log" 2>&1; then
            stapled=yes
            break
        fi
        info "stapler staple failed (attempt $attempt of 3)"
        if [[ "$attempt" -lt 3 ]]; then
            sleep 30
        fi
    done
    if [[ "$stapled" != yes ]]; then
        show_log "$LOGS/stapler-staple.log"
        fail "stapler staple failed 3 times" "wait some minutes, then run make release again"
    fi
    info "ticket stapled to $APP"
fi

# ----------------------------------------------------------------- package

step "Make the package"
make_zip "$APP" "$TMP_ZIP"
info "unchecked package: $TMP_ZIP"

step "Check the package content"
zip_entries="$(zipinfo -1 "$TMP_ZIP")" ||
    fail "cannot list the content of $TMP_ZIP" "zipinfo -1 \"$TMP_ZIP\""
if grep -E '(^|/)\._' <<<"$zip_entries" >/dev/null; then
    fail "the package holds AppleDouble (._) files" "read the make_zip function in scripts/release.sh"
fi
mkdir -p "$CHECK_DIR"
ditto -x -k "$TMP_ZIP" "$CHECK_DIR" ||
    fail "cannot extract $TMP_ZIP" "zipinfo -1 \"$TMP_ZIP\""
entries="$(ls -A "$CHECK_DIR")"
[[ "$entries" == "$APP_NAME" ]] ||
    fail "the package must hold only $APP_NAME, found: ${entries//$'\n'/ }" "read $TMP_ZIP"
verify_signature "$CHECK_DIR/$APP_NAME"

if [[ "$MODE" == release ]]; then
    if ! xcrun stapler validate "$CHECK_DIR/$APP_NAME" >"$LOGS/stapler-validate.log" 2>&1; then
        show_log "$LOGS/stapler-validate.log"
        fail "the app in the package has no valid stapled ticket" "wait some minutes, then run make release again"
    fi
    info "stapler validate: valid"

    if ! spctl --assess --type execute --verbose=4 "$CHECK_DIR/$APP_NAME" >"$LOGS/spctl.log" 2>&1; then
        show_log "$LOGS/spctl.log"
        fail "Gatekeeper rejects the app in the package" "read $LOGS/spctl.log"
    fi
    grep -q 'source=Notarized Developer ID' "$LOGS/spctl.log" ||
        fail "Gatekeeper accepts the app, but not as Notarized Developer ID" "read $LOGS/spctl.log"
    info "spctl: accepted, source=Notarized Developer ID"
else
    info "stapler validate and spctl: skipped (no notarization in a dry run)"
fi

# ----------------------------------------------------------------- summary

sha256="$(shasum -a 256 "$TMP_ZIP" | awk '{ print $1 }')" ||
    fail "cannot compute the SHA-256 of $TMP_ZIP" "shasum -a 256 \"$TMP_ZIP\""
mv "$TMP_ZIP" "$FINAL_ZIP" ||
    fail "cannot rename $TMP_ZIP to $FINAL_ZIP" "check the free disk space and run again"

step "Done"
info "package: $FINAL_ZIP"
info "SHA-256: $sha256"
info "commit:  $commit"

if [[ "$MODE" == dry-run ]]; then
    cat <<EOF

    THIS PACKAGE IS NOT DISTRIBUTABLE.
    It has an ad hoc signature and no notarization ticket.
    Gatekeeper blocks it on other Macs. Do not publish it.
EOF
else
    quoted_zip="$(printf '%q' "$FINAL_ZIP")"
    cat <<EOF

    The package is signed, notarized, and stapled. Nothing is published yet.
    To publish it, run these commands (README.md, section Release):

      git tag -s v$version -m "timezone $version" $commit
      git push origin v$version
      gh release create v$version $quoted_zip --verify-tag \\
        --title "timezone $version" --notes "SHA-256: $sha256"
EOF
fi
