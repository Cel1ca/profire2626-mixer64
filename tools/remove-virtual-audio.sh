#!/bin/sh
# Takes BlackHole 64ch and Loopback's "Gino" (ACE.driver) out of the audio system. Moves, never deletes:
# everything goes to /Library/Application Support/ProFireMixer/removed-devices/ and can be moved back.
# Usage: sudo sh remove-virtual-audio.sh      Takes effect after a restart.
set -e; [ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
B="/Library/Application Support/ProFireMixer/removed-devices/$(date +%Y%m%d-%H%M%S)"; mkdir -p "$B"
for d in BlackHole64ch.driver ACE.driver; do
  P="/Library/Audio/Plug-Ins/HAL/$d"; if [ -e "$P" ]; then mv "$P" "$B/$d" && echo "moved $d"; else echo "$d not there"; fi
done
echo "kept in $B"; echo "to put back: sudo mv \"$B/<name>\" /Library/Audio/Plug-Ins/HAL/ and restart"
