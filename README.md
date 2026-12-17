# ProFire 2626 mixer, 64-bit rebuild

Work in progress: a 64-bit rebuild of the control panel / mixer for the M-Audio ProFire 2626 FireWire
interface (DICE/TCAT). The original panel (1.1.4) is 32-bit only and cannot run on macOS 10.15 or later.

**It controls the card since v0.4**, tested on one ProFire 2626 with macOS 12 at 44.1 kHz: mixer, router, meters, settings
files, undo. The app sends its settings as soon as it opens; the card's previous state is saved first in
`~/Library/Application Support/ProFireMixer/` and can be put back with `--restore FILE`. `--offline` leaves the card alone.
Turn your speakers down before the first start: with factory settings the volume knob controls outputs 1/2 only.

![Mixer page](docs/render/Window-Mixer-2-aux.png)

- `NOTE.md`: running log of findings (register map, stream lock, what was tried and what failed)
- `mixer64/`: the 64-bit app; `mixer64/build.sh` builds the app, an offline renderer and a self-test
- `tools/`: register readers, disassembly and nib viewers, wake-up experiments
- `agent64/`: experimental replacement for part of the original ProFire Agent
- `snapshots/`: register dumps of a working and of a silent card
- `disabled/`: an automatic wake-up job that failed; kept for reference, do not install

`tools/pfwake.c` and `agent64/pfagent.c` send commands to the card. They did not fix the silent-at-boot
problem, and pfwake once left the card needing a power cycle. Use at your own risk.

The original M-Audio software is not included. To build the app, put `M-Audio ProFire.app` from the
original installer in `original/`.

Not affiliated with or endorsed by M-Audio or inMusic Brands. Names, trademarks and the artwork visible in the
rendered images belong to their owners.
