#!/bin/bash
# Builds the app with the dry-run release path and installs it on this Mac.
# STACK.md §15 describes the local install.
#
# Usage: make install [INSTALL_DIR=<folder>]
#
# The Makefile sets INSTALL_DIR, APP_NAME, XCODE_VERSION, and XCODE_BUILD.
# Run "make install" instead of this script.
#
# The script deletes only two paths: "$INSTALL_DIR/$APP_NAME" just before
# the new copy takes its place, and the temporary folder that the script
# makes with mktemp in INSTALL_DIR.

set -euo pipefail

INSTALL_DIR="${INSTALL_DIR:-}"
APP_NAME="${APP_NAME:-}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILT_APP_DIR="$ROOT/build/release/app"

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

# check_app_name: an empty or odd name would make the delete path the
# install folder itself.
check_app_name() {
    if [[ -z "$APP_NAME" || "$APP_NAME" != *.app || "$APP_NAME" == */* || "$APP_NAME" == .* ]]; then
        fail "APP_NAME must be a bundle name such as Timezone.app, found: '$APP_NAME'" "run the script through make: make install"
    fi
}

# check_not_running: refuses when a process runs from the installed bundle.
# ps can show the path as the process was started or as the resolved path,
# so the check compares both forms of the destination.
check_not_running() {
    local pid path
    while read -r pid path; do
        if [[ "$path" == "$DEST/"* || "$path" == "$DEST_PHYSICAL/"* ]]; then
            fail "$APP_NAME runs from $DEST (process $pid: $path)" \
                "quit the app (Quit in the popover), then run the command again"
        fi
    done < <(ps -axww -o pid=,comm=)
}

step "Check the install folder"

check_app_name
if [[ -z "$INSTALL_DIR" ]]; then
    fail "INSTALL_DIR is empty" "make install  (installs into /Applications)  or  make install INSTALL_DIR=<folder>"
fi
if [[ ! -d "$INSTALL_DIR" ]]; then
    fail "INSTALL_DIR is not an existing folder: $INSTALL_DIR" "create the folder, or give an existing folder: make install INSTALL_DIR=<folder>"
fi
if [[ ! -w "$INSTALL_DIR" ]]; then
    fail "INSTALL_DIR is not writable for user $(id -un): $INSTALL_DIR" \
        "give a folder that you can write to: make install INSTALL_DIR=<folder>"
fi
DIR="$(cd "$INSTALL_DIR" && pwd)"
DIR_PHYSICAL="$(cd "$INSTALL_DIR" && pwd -P)"
DEST="$DIR/$APP_NAME"
DEST_PHYSICAL="$DIR_PHYSICAL/$APP_NAME"
info "destination: $DEST"
check_not_running

step "Build with the dry-run release path"

XCODE_VERSION="${XCODE_VERSION:-}" XCODE_BUILD="${XCODE_BUILD:-}" "$ROOT/scripts/release.sh" dry-run

BUILT_APP="$BUILT_APP_DIR/$APP_NAME"
if [[ ! -d "$BUILT_APP" ]]; then
    fail "the release build holds no $BUILT_APP" "the app name in Makefile and scripts/release.sh must be the same"
fi

step "Install $APP_NAME"

check_not_running

STAGE="$(mktemp -d "$DIR/.$APP_NAME.XXXXXX")" ||
    fail "cannot make a temporary folder in $DIR" "check the free disk space and the permissions of $DIR"
# The trap removes only the folder that mktemp made.
trap 'rm -rf "$STAGE"' EXIT

ditto "$BUILT_APP" "$STAGE/$APP_NAME" ||
    fail "cannot copy $BUILT_APP to $STAGE" "check the free disk space and run again"
codesign --verify --deep --strict "$STAGE/$APP_NAME" ||
    fail "the copy in $STAGE has no valid signature" "run the command again"

check_app_name
if [[ -e "$DEST" || -L "$DEST" ]]; then
    rm -rf "$DEST" ||
        fail "cannot remove the old $DEST" "check the permissions of $DEST, or remove it in Finder, then run again"
fi
mv "$STAGE/$APP_NAME" "$DEST" ||
    fail "cannot move the new copy to $DEST" "check the permissions of $DIR and run again"
rmdir "$STAGE"
trap - EXIT

if ! codesign --verify --deep --strict "$DEST"; then
    fail "codesign --verify --deep --strict failed for the installed $DEST" "run the command again"
fi
version="$(plutil -extract CFBundleShortVersionString raw -o - "$DEST/Contents/Info.plist")" ||
    fail "cannot read the version of $DEST" "plutil -p \"$DEST/Contents/Info.plist\""

step "Done"
info "installed: $DEST"
info "version:   $version"
cat <<EOF

    The app has an ad hoc signature. It runs only on this Mac.
    If "open at login" is on, switch it off and on in the installed app, so that the login item points at the installed app.
EOF
