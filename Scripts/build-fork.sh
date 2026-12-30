#!/bin/bash
# Build this fork as Tinycast under its own bundle ID. Usage: build-fork.sh [--install]
set -euo pipefail

cd "$(dirname "$0")/.." || exit 1
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
IDENTITY="Tinycast Self-Signed"
NAME="Tinycast"
BUNDLE_ID="dev.hareki.tinycast"
DERIVED="build/DerivedData"
INSTALLED="/Applications/$NAME.app"

if [ $# -gt 1 ] || { [ $# -eq 1 ] && [ "$1" != "--install" ]; }; then
    echo "Usage: $0 [--install]" >&2
    exit 2
fi

if ! security find-identity -p codesigning | grep -q "$IDENTITY"; then
    echo "✗ '$IDENTITY' code-signing identity not found: create it once (docs/signing.md)." >&2
    exit 1
fi

# The official app installs to the same path, and replacing it here would destroy it.
if [ "${1:-}" = "--install" ] && [ -e "$INSTALLED/Contents/Info.plist" ] &&
    [ "$(plutil -extract CFBundleIdentifier raw "$INSTALLED/Contents/Info.plist")" != "$BUNDLE_ID" ]; then
    echo "✗ $INSTALLED is not this fork: remove it first." >&2
    exit 1
fi

# The release this branch was cut from; betas share its commit, so they are left out.
TAG="$(git describe --tags --match 'v[0-9]*' --exclude '*-*' --abbrev=0)"

echo "▸ Building the ${NAME} ${TAG#v} fork (Release)…"
# Any bundle ID but upstream's own two also keeps the updater off (ReleaseChannel.swift).
xcodebuild -project Tinycast.xcodeproj -scheme Tinycast -configuration Release \
    -destination "platform=macOS,arch=arm64" -derivedDataPath "$DERIVED" -quiet \
    ARCHS=arm64 \
    CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$IDENTITY" OTHER_CODE_SIGN_FLAGS="--timestamp=none" \
    TINYCAST_BUNDLE_IDENTIFIER="$BUNDLE_ID" MARKETING_VERSION="${TAG#v}" \
    build

APP="$DERIVED/Build/Products/Release/$NAME.app"
codesign --verify --deep --strict "$APP"

if [ "${1:-}" = "--install" ]; then
    WAS_RUNNING=""
    if pgrep -xq "$NAME"; then
        WAS_RUNNING=1
        # A normal quit, so the app can hand back what it holds, such as the Hyper Key remap.
        # Through AppKit, since an Apple event would first need the user's consent to automate the app.
        osascript -l JavaScript -e "ObjC.import('AppKit');
            \$.NSRunningApplication.runningApplicationsWithBundleIdentifier('$BUNDLE_ID')
                .js.forEach(app => app.terminate)" >/dev/null
        for _ in {1..50}; do pgrep -xq "$NAME" || break; sleep 0.2; done
        if pgrep -xq "$NAME"; then
            echo "✗ $NAME is still running: quit it and try again." >&2
            exit 1
        fi
    fi
    # The folder itself stays: a new one would count as a fresh install and be suggested in the launcher.
    rm -rf "$INSTALLED/Contents"
    ditto "$APP" "$INSTALLED"
    APP="$INSTALLED"
    if [ -n "$WAS_RUNNING" ]; then
        # `open` hands its environment to the app, and this shell's would reach every command run there.
        env -i /usr/bin/open -g "$INSTALLED"
    fi
fi

echo "✓ $APP"
