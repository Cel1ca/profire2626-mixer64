#!/bin/sh
# Builds dist/ProFire 2626 Complete <version>.pkg (driver + mixer) and checks it. Installs nothing.
# Contains M-Audio's driver and resources: for personal use, not for publication.
set -e; cd "$(dirname "$0")"; ./build.sh >/dev/null; APP="build/ProFire 2626 Mixer.app"; AG="build/ProFire Agent.app"; LA=app/com.maudio.profire.helper.plist; K=../original/driver/M-AudioFireWireDICE.kext; M="../original/driver/M-Audio FWMIDI DICE.plugin"; PP="../original/driver/M-Audio ProFirePanel.prefPane"; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
V=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist"); OUT="dist/ProFire 2626 Complete $V.pkg"; mkdir -p dist "$W/app" "$W/drv" "$W/res" "$W/scripts"
ditto --norsrc --noextattr "$APP" "$W/app/ProFire 2626 Mixer.app"; ditto --norsrc --noextattr "$K" "$W/drv/M-AudioFireWireDICE.kext"
ditto --norsrc --noextattr "$M" "$W/drv/M-Audio FWMIDI DICE.plugin"; ditto --norsrc --noextattr "$PP" "$W/drv/M-Audio ProFirePanel.prefPane"; ditto --norsrc --noextattr "$AG" "$W/drv/ProFire Agent.app"; cp "$LA" "$W/drv/"; chmod 644 "$W/drv/$(basename "$LA")"; cp pkg/welcome-complete.html "$W/res/welcome.html"; cp pkg/driver-postinstall "$W/scripts/postinstall"
# no bundle may be relocatable: Installer would put it over any copy with the same identifier it finds on disk, such as the one in build/
for x in app drv; do pkgbuild --analyze --root "$W/$x" "$W/$x.plist" >/dev/null; python3 -c 'import plistlib,sys
def fix(l):
    for e in l: e["BundleIsRelocatable"]=False; e["BundleIsVersionChecked"]=False; fix(e.get("ChildBundles",[]))
p=sys.argv[1]; d=plistlib.load(open(p,"rb")); fix(d); plistlib.dump(d,open(p,"wb"))' "$W/$x.plist"; done
pkgbuild --root "$W/app" --component-plist "$W/app.plist" --identifier local.profire2626.mixer64.pkg --version "$V" --install-location /Applications "$W/app.pkg" >/dev/null
pkgbuild --root "$W/drv" --component-plist "$W/drv.plist" --scripts "$W/scripts" --identifier local.profire2626.driver.pkg --version 2.7 --install-location "/Library/Application Support/ProFireMixer/Installer" "$W/driver.pkg" >/dev/null
cat > "$W/dist.xml" <<X
<?xml version="1.0" encoding="utf-8"?><installer-gui-script minSpecVersion="2"><title>ProFire 2626: driver + mixer $V</title><welcome file="welcome.html" mime-type="text/html"/>
<options customize="allow" hostArchitectures="x86_64" require-scripts="false"/><domains enable_localSystem="true"/><volume-check><allowed-os-versions><os-version min="10.15" before="13.0"/></allowed-os-versions></volume-check>
<choices-outline><line choice="d"/><line choice="a"/></choices-outline>
<choice id="d" title="Driver FireWire + MIDI + ProFire Agent + icona nelle Preferenze"><pkg-ref id="local.profire2626.driver.pkg"/></choice><choice id="a" title="ProFire 2626 Mixer"><pkg-ref id="local.profire2626.mixer64.pkg"/></choice>
<pkg-ref id="local.profire2626.driver.pkg" version="2.7" auth="Root">driver.pkg</pkg-ref><pkg-ref id="local.profire2626.mixer64.pkg" version="$V">app.pkg</pkg-ref></installer-gui-script>
X
productbuild --distribution "$W/dist.xml" --package-path "$W" --resources "$W/res" "$OUT" >/dev/null
pkgutil --expand-full "$OUT" "$W/x"
for i in "$W"/x/*.pkg/PackageInfo; do python3 -c 'import sys, xml.etree.ElementTree as E
r=E.parse(sys.argv[1]).getroot(); bad=[b.get("id") for t in r.iter("relocate") for b in t]
sys.exit("relocatable bundles: %s" % bad if bad else 0)' "$i"; done; echo "ok   nothing can be relocated"
diff -r "$APP" "$W/x/app.pkg/Payload/ProFire 2626 Mixer.app"; diff -r "$K" "$W/x/driver.pkg/Payload/M-AudioFireWireDICE.kext"; diff -r "$M" "$W/x/driver.pkg/Payload/M-Audio FWMIDI DICE.plugin"; diff -r "$PP" "$W/x/driver.pkg/Payload/M-Audio ProFirePanel.prefPane"; diff -r "$AG" "$W/x/driver.pkg/Payload/ProFire Agent.app"; cmp "$LA" "$W/x/driver.pkg/Payload/com.maudio.profire.helper.plist"; codesign --verify --strict "$W/x/driver.pkg/Payload/ProFire Agent.app"; cmp pkg/driver-postinstall "$W/x/driver.pkg/Scripts/postinstall"
# the install script, against throwaway folders: empty Mac, same driver, different driver
run() { mkdir -p "$W/$1/Library/Application Support/ProFireMixer/Installer"; ditto "$K" "$W/$1/Library/Application Support/ProFireMixer/Installer/M-AudioFireWireDICE.kext"; ditto "$M" "$W/$1/Library/Application Support/ProFireMixer/Installer/M-Audio FWMIDI DICE.plugin"; ditto "$PP" "$W/$1/Library/Application Support/ProFireMixer/Installer/M-Audio ProFirePanel.prefPane"; I="$W/$1/Library/Application Support/ProFireMixer/Installer"; ditto "$AG" "$I/ProFire Agent.app"; cp "$LA" "$I/"; sh pkg/driver-postinstall x x "$W/$1"; }
E=Library/Extensions/M-AudioFireWireDICE.kext
run empty >/dev/null; diff -r "$K" "$W/empty/$E"; diff -r "$M" "$W/empty/Library/Audio/MIDI Drivers/M-Audio FWMIDI DICE.plugin"; diff -r "$PP" "$W/empty/Library/PreferencePanes/M-Audio ProFirePanel.prefPane"; diff -r "$AG" "$W/empty/Library/Application Support/M-Audio/ProFire Agent.app"; cmp "$LA" "$W/empty/Library/LaunchAgents/com.maudio.profire.helper.plist"; echo "ok   clean: drivers, Agent, login start and preference pane installed"
[ "$(run empty | grep -c 'nothing changed')" = 5 ]; echo "ok   same driver: untouched"
mkdir -p "$W/other/$E"; echo old > "$W/other/$E/mark"; run other >/dev/null; diff -r "$K" "$W/other/$E"; grep -q old "$W/other/Library/Application Support/ProFireMixer/"driver-backup-*/M-AudioFireWireDICE.kext/mark; echo "ok   different driver: backed up, then replaced"
echo "checked $OUT"; ls -lh "$OUT" | awk '{print $5}'; shasum -a 256 "$OUT"
