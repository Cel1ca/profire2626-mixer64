#!/bin/sh
# Builds dist/ProFire 2626 Mixer <version>.pkg and checks it. Installs nothing.
# The package contains resources of the original M-Audio app: for personal use, not for publication.
set -e; cd "$(dirname "$0")"; ./build.sh "$@" >/dev/null; APP="build/ProFire 2626 Mixer.app"; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
V=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist"); OUT="dist/ProFire 2626 Mixer $V.pkg"; mkdir -p dist "$W/root" "$W/res"
ditto --norsrc --noextattr "$APP" "$W/root/ProFire 2626 Mixer.app"; cp pkg/welcome.html "$W/res/"
pkgbuild --analyze --root "$W/root" "$W/c.plist" >/dev/null; /usr/libexec/PlistBuddy -c 'Set :0:BundleIsRelocatable false' "$W/c.plist"   # always /Applications, never over a copy found elsewhere
pkgbuild --root "$W/root" --component-plist "$W/c.plist" --identifier local.profire2626.mixer64.pkg --version "$V" --install-location /Applications "$W/app.pkg" >/dev/null
cat > "$W/dist.xml" <<X
<?xml version="1.0" encoding="utf-8"?><installer-gui-script minSpecVersion="2"><title>ProFire 2626 Mixer $V</title><welcome file="welcome.html" mime-type="text/html"/>
<options customize="never" hostArchitectures="x86_64" require-scripts="false"/><domains enable_localSystem="true"/><volume-check><allowed-os-versions><os-version min="10.13"/></allowed-os-versions></volume-check>
<choices-outline><line choice="a"/></choices-outline><choice id="a" title="ProFire 2626 Mixer"><pkg-ref id="local.profire2626.mixer64.pkg"/></choice><pkg-ref id="local.profire2626.mixer64.pkg" version="$V">app.pkg</pkg-ref></installer-gui-script>
X
productbuild --distribution "$W/dist.xml" --package-path "$W" --resources "$W/res" "$OUT" >/dev/null
pkgutil --expand-full "$OUT" "$W/x"; P="$W/x/app.pkg/Payload"; codesign --verify --deep --strict "$P/ProFire 2626 Mixer.app"; diff -r "$APP" "$P/ProFire 2626 Mixer.app"
[ "$(ls -A "$P")" = "ProFire 2626 Mixer.app" ]; [ ! -e "$W/x/app.pkg/Scripts" ]; "$P/ProFire 2626 Mixer.app/Contents/MacOS/ProFire 2626 Mixer" --menu | grep -q '^delegate .*MXPanelAppDelegate'
grep -o 'install-location="[^"]*"' "$W/x/app.pkg/PackageInfo"; echo "checked $OUT"; ls -lh "$OUT" | awk '{print $5}'; shasum -a 256 "$OUT"
