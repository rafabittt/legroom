#!/bin/zsh
# Removes Sparkle's Installer and Downloader XPC services from a built Legroom.app
# and signs again what changed. Sparkle only uses them in sandboxed apps that turn
# them on in Info.plist (SUEnable…Service); Legroom isn't sandboxed and doesn't.
# https://sparkle-project.org/documentation/sandboxing/#removing-xpc-services
#
# Usage: tools/strip-sparkle-xpc.sh <path to Legroom.app> <signing identity>
#        (release.sh runs it; "-" signs ad hoc, for the tests)
set -euo pipefail
APP=${1:?path to the .app}
IDENTITY=${2:?signing identity}
FRAMEWORK=$APP/Contents/Frameworks/Sparkle.framework

if [[ ! -d $FRAMEWORK/Versions/Current ]]; then
  echo "✗ no Sparkle.framework in $APP" >&2
  exit 1
fi
# With a service turned on but missing, Sparkle refuses to start and updates stop.
if plutil -p "$APP/Contents/Info.plist" | grep -qE '"SUEnable[A-Za-z]+Service"'; then
  echo "✗ Info.plist turns on a Sparkle XPC service: it can't be removed" >&2
  exit 1
fi

# the real folder, then the framework's shortcut to it
rm -rf "$FRAMEWORK/Versions/Current/XPCServices" "$FRAMEWORK/XPCServices"
LEFT=$(find "$FRAMEWORK" -name '*.xpc')
if [[ -n $LEFT ]]; then
  echo "✗ Sparkle has XPC services in a place this script doesn't know:" >&2
  echo "$LEFT" >&2
  exit 1
fi

# Inside out, and never --deep: Autoupdate, Updater.app and the widget keep the
# signatures they already have. Identifier, entitlements and Hardened Runtime stay.
TIMESTAMP=--timestamp
[[ $IDENTITY == "-" ]] && TIMESTAMP=--timestamp=none
for item in "$FRAMEWORK" "$APP"; do
  codesign --force --sign "$IDENTITY" "$TIMESTAMP" \
    --preserve-metadata=identifier,entitlements,flags "$item"
done
