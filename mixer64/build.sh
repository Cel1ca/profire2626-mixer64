#!/bin/sh
# Builds the renderer, the self-test and the app. Usage: mixer64/build.sh ["path to the original M-Audio ProFire.app"]
# The original app supplies nibs, images and device files; none of them are in the public repository.
set -e; cd "$(dirname "$0")"; mkdir -p build/png
ORIG="${1:-../original/M-Audio ProFire.app}"; APP="build/ProFire 2626 Mixer.app"
CF="-arch x86_64 -mmacosx-version-min=10.13 -fobjc-arc -O1 -Wall -Wno-unused-function -Wno-undeclared-selector -framework Cocoa"
rm -rf "$APP" build/obj; mkdir -p build/obj "$APP/Contents/MacOS" "$APP/Contents/Resources"
pids=""; for f in src/*.m app/main.m app/agent.m app/MXFireWirePort.m test/render.m test/selftest.m test/cardtest.m test/cardmix.m test/cardroute.m; do clang ${CF% -framework Cocoa} -c "$f" -o "build/obj/$(basename "$f" .m).o" & pids="$pids $!"; done
for p in $pids; do wait "$p"; done
mv build/obj/MXFireWirePort.o build/obj/port.o; L="build/obj/MX*.o -arch x86_64 -mmacosx-version-min=10.13 -fobjc-arc -framework Cocoa"
clang $L build/obj/render.o -o build/render; clang $L build/obj/selftest.o -o build/selftest; clang $L build/obj/cardtest.o -o build/cardtest; clang $L -framework IOKit build/obj/cardmix.o -o build/cardmix; clang $L -framework IOKit build/obj/cardroute.o -o build/cardroute; clang $L -framework IOKit -framework CoreAudio build/obj/main.o build/obj/port.o -o "$APP/Contents/MacOS/ProFire 2626 Mixer"
cp app/Info.plist "$APP/Contents/"
R="$ORIG/Contents/Resources"; cp -R "$R/Devices" "$R/English.lproj" "$R"/*.png "$R"/*.icns "$APP/Contents/Resources/"
codesign -f -s - "$APP"; echo "built $APP"
AG="build/ProFire Agent.app"; rm -rf "$AG"; mkdir -p "$AG/Contents/MacOS" "$AG/Contents/Resources"
clang $L -framework IOKit -framework CoreAudio build/obj/agent.o build/obj/port.o -o "$AG/Contents/MacOS/ProFire Agent"
cp app/Agent-Info.plist "$AG/Contents/Info.plist"; cp -R "$R/Devices" "$R/English.lproj" "$AG/Contents/Resources/"
codesign -f -s - "$AG"; echo "built $AG"
