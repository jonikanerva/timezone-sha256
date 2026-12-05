#!/bin/bash
# Builds the app with the dry-run release path and installs it on this Mac.
# STACK.md §15 describes the local install.
#
# Usage: make install [INSTALL_DIR=<folder>]
#
# The Makefile gives the inputs through the environment, never in the recipe
# text, so that a path with quotes, spaces, or "$" reaches the script
# unchanged: TIMEZONE_INSTALL_DIR, TIMEZONE_APP_NAME, TIMEZONE_XCODE_VERSION,
# and TIMEZONE_XCODE_BUILD. Run "make install" instead of this script.
#
# The script deletes only one path: the temporary folder that it makes with
# mktemp in the install folder. After a successful install, that folder holds
# the old copy of the app.

set -euo pipefail
# With CDPATH set, "cd" prints the folder, and the folder variables get a
# second line.
unset CDPATH

INSTALL_DIR="${TIMEZONE_INSTALL_DIR-}"
APP_NAME="${TIMEZONE_APP_NAME-}"
XCODE_VERSION="${TIMEZONE_XCODE_VERSION-}"
XCODE_BUILD="${TIMEZONE_XCODE_BUILD-}"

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

# check_app_name: an empty or odd name would make the destination the install
# folder itself.
check_app_name() {
    if [[ -z "$APP_NAME" || "$APP_NAME" != *.app || "$APP_NAME" == */* || "$APP_NAME" == .* ]]; then
        fail "APP_NAME must be a bundle name such as Timezone.app, found: '$APP_NAME'" "run the script through make: make install"
    fi
}

# physical_path <absolute file path>: prints the path with each symbolic link
# in its folder part resolved, or nothing when the folder is not reachable.
physical_path() {
    local dir="${1%/*}"
    dir="$(cd -- "${dir:-/}" 2>/dev/null && pwd -P)" || return 0
    printf '%s/%s\n' "${dir%/}" "${1##*/}"
}

# check_not_running: refuses when a process runs from the destination bundle.
# ps shows the path as the process was started, so the check compares the
# physical forms of the process path and of the destination.
check_not_running() {
    local dest_physical="$DIR_PHYSICAL/$APP_NAME"
    if [[ -d "$DEST" ]]; then
        dest_physical="$(cd -- "$DEST" && pwd -P)" ||
            fail "cannot read the folder $DEST" "check the permissions of $DEST"
    fi
    local processes pid path physical
    processes="$(ps -axww -o pid=,comm=)" ||
        fail "cannot list the processes with ps, so the script cannot check that $APP_NAME is not running" \
            "run the command in a normal Terminal window; check that this works: ps -ax"
    while read -r pid path; do
        if [[ "$path" != /* ]]; then
            continue
        fi
        physical="$(physical_path "$path")"
        if [[ "$physical" == "$dest_physical/"* || "$path" == "$DEST/"* ]]; then
            fail "$APP_NAME runs from $DEST (process $pid: $path)" \
                "quit the app (Quit in the popover), then run the command again"
        fi
    done <<<"$processes"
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
DIR="$(cd -- "$INSTALL_DIR" && pwd)"
DIR_PHYSICAL="$(cd -- "$INSTALL_DIR" && pwd -P)"
DEST="$DIR/$APP_NAME"
info "destination: $DEST"
check_not_running

step "Build with the dry-run release path"

XCODE_VERSION="$XCODE_VERSION" XCODE_BUILD="$XCODE_BUILD" "$ROOT/scripts/release.sh" dry-run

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

NEW="$STAGE/$APP_NAME"
OLD="$STAGE/previous-$APP_NAME"
ditto "$BUILT_APP" "$NEW" ||
    fail "cannot copy $BUILT_APP to $STAGE" "check the free disk space and run again"
codesign --verify --deep --strict "$NEW" ||
    fail "the copy in $STAGE has no valid signature" "run the command again"

# The old copy goes into the temporary folder first. When the new copy cannot
# take its place, the old copy goes back.
check_app_name
had_old=no
if [[ -e "$DEST" || -L "$DEST" ]]; then
    mv "$DEST" "$OLD" ||
        fail "cannot move the old $DEST aside" "check the permissions of $DEST, or remove it in Finder, then run again"
    had_old=yes
fi
if ! mv "$NEW" "$DEST"; then
    if [[ "$had_old" == yes ]]; then
        if ! mv "$OLD" "$DEST"; then
            trap - EXIT
            fail "cannot move the new copy to $DEST, and cannot move the old copy back" \
                "move $OLD to $DEST in Finder, then remove $STAGE"
        fi
        fail "cannot move the new copy to $DEST; the old copy is back in place" "check the permissions of $DIR and run again"
    fi
    fail "cannot move the new copy to $DEST" "check the permissions of $DIR and run again"
fi

if ! codesign --verify --deep --strict "$DEST"; then
    fail "codesign --verify --deep --strict failed for the installed $DEST" "run the command again"
fi
version="$(plutil -extract CFBundleShortVersionString raw -o - "$DEST/Contents/Info.plist")" ||
    fail "cannot read the version of $DEST" "plutil -p \"$DEST/Contents/Info.plist\""

rm -rf "$STAGE"
trap - EXIT

step "Done"
info "installed: $DEST"
info "version:   $version"
cat <<EOF

    The app has an ad hoc signature. It runs only on this Mac.
    If "open at login" is on, switch it off and on in the installed app, so that the login item points at the installed app.
EOF
