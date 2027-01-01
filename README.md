# Epson HX-20 for MiST, SiDi, SiDi128 and Poseidon

[Versión en español](README_es.md)

The Epson HX-20 (1982), a portable computer with two HD6301 CPUs, a display of 120x32 dots, a microcassette
drive and a RAM kept by a battery, for the boards of the MiST family.

It is the Calypso core by Manuel Teira
([teiram/calypso-ports](https://github.com/teiram/calypso-ports/tree/master/hx20), version 0.4), from the
[MiSTer core](https://github.com/uiterlix/MiSTeR-HX20) by uiterlix.

| | Poseidon | SiDi128 | MiST | SiDi |
|---|---|---|---|---|
| FPGA | EP4CGX150 | 10CL120 | EP3C25 | EP4CE22 |
| Video | VGA 6 bits | VGA 8 bits | VGA 6 bits | VGA 6 bits |
| Audio | I2S | I2S | sigma-delta | sigma-delta |
| HDMI | – | yes, with sound | – | – |
| TF-20 floppy unit | yes | yes | yes | yes |
| Option ROM | yes | yes | yes | yes |
| External display | yes | yes | yes | no room |
| Tapes at the same time | 2 | 2 | 1 | 1 |
| View of the computer | yes | yes | – | – |

![The view of the computer](docs/view_computer.png)

The picture is 640x480 at 60 Hz (31 kHz): it needs a monitor, as there is no 15 kHz one for a television.

## HDMI (SiDi128)

The SiDi128 build also drives the HDMI connector (ITE IT6613 transmitter), with the sound: 640x480 at 60 Hz.

- The ARM of the board configures the transmitter over I2C 1 to 2 s after loading the core. The core waits in reset
  2.5 s at power-on (not after the OSD reset), so that its first screen shows up on the TV.
- The timing of the picture never changes nor stops: the TV does not lose sync with a reset or the options of the OSD.

## Status

Compiles and meets timing on the four boards (MiST with Quartus 13.1, the others with 17.0):

| | MiST | SiDi | SiDi128 | Poseidon |
|---|---|---|---|---|
| Logic elements | 23,684 (96 %) | 19,481 (87 %) | 26,808 (23 %) | 25,640 (17 %) |
| M9K memory blocks | 61 of 66 | 36 of 66 | 340 of 432 | 336 of 720 |
| Worst setup / hold | 4.38 / 0.15 ns | 2.76 / 0.15 ns | 3.36 / 0.10 ns | 4.09 / 0.07 ns |

Not tested on the boards yet. In simulation it runs BASIC, saves and loads programs on the two tapes, and runs two of the games of the disk.

The printer and the RS-232C port are not supported.

## How to run

Copy `HX20.ROM` (in `releases/`) to the root of the SD card. It has the ROMs of the computer (BASIC and monitor, 32 KB,
and the one of the second CPU, 4 KB) and the one of the TF-20 (2 KB).

The first time, the computer has to be initialized:

1. Press Ctrl + Shift + 2 (CTRL and @).
2. Type the date and time as MMDDYYHHMMSS, and press Enter.
3. After some seconds the menu is complete: 1 for the monitor and 2 for BASIC.

*Reset* keeps the memory. To keep it also when the board is off, copy `BLANK.VHD` as `HX20.VHD` to the root of the SD
card, or choose another file with *Battery RAM*. The changes are saved every 5 seconds and when the OSD opens, but not
while a tape is running.

### Tapes

WAV files (PCM, 8 or 16 bits, up to 48 kHz) in the two drives of the computer: CAS1, the external cassette, and CAS0, the
microcassette.

- **SiDi128 and Poseidon**: both at the same time. *Load CAS1 Tape* and *Load CAS0 or Floppy B*.
- **MiST and SiDi**: one tape, in the drive of *Tape Unit*.

Type `LOAD "CAS1:"`, or `LOAD "CAS1:NAME",R` to run it too, and the same with `CAS0:`. The computer starts and stops the
tapes. Their position and length are on the screen: green when the tape runs and red when it records. *Rewind Tape*, *Tape
Back 10 s* and *Tape Forward 10 s* move the one of CAS1, and `WIND` rewinds the one of CAS0.

`SAVE "CAS1:NAME"` records over the file at the current position. The file does not grow: use a blank tape, as the one in
`BLANK.WAV.zip` (10 minutes, unzip it first).

### Floppy disks

The TF-20 is a unit with two 5.25" drives and its own Z80 computer. To use it:

1. Choose the system disk, `TF20.IMG`, with *Floppy A*, and another disk for the drive B if you want. In the SiDi128 and the
   Poseidon it is *Load CAS0 or Floppy B*: the firmware has only four files at a time, so it is a disk or a tape, by the
   size of the file.
2. Set *TF-20 Floppy Unit* to On and wait 5 seconds.
3. Start BASIC from the menu. It loads Disk BASIC from the drive A, in some seconds.

```
FILES "A:"
LOAD "B:NAME.BAS",R
SAVE "B:NAME.BAS"
```

`FRMAT "B:"` erases the disk of the drive B and prepares it. The option is the power switch of the unit: turn it off to start
BASIC without the disks.

### Games

`GAMES.IMG` is the disk of games of the MiSTer core, for the drive B: `LOAD "B:NOVA.BAS",R`.

| Games | Need |
|---|---|
| `NOVA`, `PACLCD` | |
| `RALLY`, `ROADY`, `KMARE`, `SKOOT` | *Memory* in 32 KB |
| `PACMAN`, `TETRIS`, `TETRISG` | *External Display* on (not in the SiDi) |

Their keys and rules are in the [readme of that core](https://github.com/uiterlix/MiSTeR-HX20#readme).

### External display

*External Display* connects a second screen to the computer, the adapter for a television, with 32x16 or 80x24 characters.
It is drawn below the LCD, that becomes smaller. `SCREEN 1,0` is for text in it, `SCREEN 0,1` and `SCREEN 0,2` for graphics,
and `SCREEN 0,0` goes back to the LCD. After a change of the option it needs a new `SCREEN`.

### Option ROM

The computer has a socket for a ROM of 8 KB with another program, as the SkiWriter word processor:

1. Set *Memory* to *16 KB + Option ROM*. With 32 KB the socket is disconnected, as in the real computer.
2. Choose the file with *Load Option ROM*, or copy it as `HX20.R01` to the root of the SD card to have it from the start.
3. Initialize the computer. This erases the programs in the memory.
4. The program is in the menu, after BASIC.

These ROM files are not included.

### View of the computer (SiDi128 and Poseidon)

*View* shows a photo of the HX-20 with the LCD working in its place, in the VGA and the HDMI outputs: *Computer* is the
middle of it, and *Computer 2x* the part of the LCD at twice the size. With the external display on, the view is always the
plain one.

![The view of the LCD](docs/view_computer_2x.png)

## Keyboard

The symbols are in the places of a US keyboard. Letters are capitals, and small with Shift.

| Key | HX-20 |
|---|---|
| F1 to F5 | PF1 to PF5 |
| F6 | PAUSE |
| F7 | MENU |
| F8, Esc | BREAK |
| Backspace, Del | DEL |
| Ins | INS |
| Home | HOME, and CLR with Shift |
| Page Up | SCRN |
| Num Lock | NUM |
| Alt | GRPH |

## OSD

| Option | Notes |
|---|---|
| Load Tape, Load CAS1 Tape | `.WAV` |
| Load CAS0 or Floppy B | `.WAV`, `.IMG`, `.DSK` (SiDi128 and Poseidon) |
| Tape Unit | the drive of the tape (MiST and SiDi) |
| Rewind Tape, Tape Back, Tape Forward | move the tape of CAS1 |
| Tape Audio | to hear the tapes |
| Floppy A, Floppy B | `.IMG`, `.DSK`, of 327680 bytes |
| TF-20 Floppy Unit | its power switch |
| Battery RAM | the file of the memory (`.VHD`, `.RAM`) |
| External Display | 32x16 or 80x24 (not in the SiDi) |
| View | LCD, Computer or Computer 2x (SiDi128 and Poseidon) |
| Memory | 32 KB, or 16 KB with the option ROM. Initialize the computer after a change |
| Load Option ROM | `.ROM`, `.BIN` |
| Country | the switches for the characters of each country |
| Reset | restarts the computer and keeps the memory |

The LED lights while a file loads, a tape runs or there is something to write to a disk.

## Changes from the Calypso core

- HDMI output on the SiDi128 (`rtl/hdmi_sidi128.sv`).
- Two tape players, with the macro `DUAL_TAPE`, and the view of the computer, with `DECK`: the photo of the MiSTer core at
  640x432 in block RAM (`tools/mkdeck.py`). `NO_EXT_DISPLAY` leaves the external display out. The macros of each board are in
  `boards/extra_<board>.qsf`.
- Board top (`rtl/hx20_mist_top.sv`) for the four boards, chosen with a macro in each `.qsf`: 27 or 50 MHz clock, 6 or 8 bit
  VGA, I2S or sigma-delta audio. The 50 MHz are exact in the four.
- No *Tape Input* option: these boards have no audio input.
- `SDRAM_CLK` is the memory clock inverted in the DDIO register of the pin; the SDRAM controller
  (`rtl/memory.sv`) takes the read data on the falling edge and registers it on the next rising
  one, without more latency. The model of the chip in `sim/` works the same way.
- `sim/build.sh` builds the simulation of the computer (Verilator).
- Safe writes to the SD card (`rtl/user_io_sd.v`, `rtl/sd_mux.sv`): no write goes to a drive without an image, and if you change a disk, a tape or the file of the RAM
  while something is being written, the rest does not go to the new one. A write to a floppy disk ends with an error.
- `rtl/hx20_backup.sv`: a file of the RAM changed during a save is loaded, and a reset while one loads starts it again.

## Building

```
git clone --recursive https://github.com/rwmist-devel/HX20_MiST.git
```

Each board has its project in `boards/<board>/` (`hx20_<board>.qpf`):

- Poseidon, SiDi128, SiDi: Quartus Prime Lite 17.0.
- MiST: Quartus II 13.1 (the last one with Cyclone III).

The PLLs (`pll.v` of each board) and the
`.qsf` files are generated by `tools/mkall.sh`. The timing constraints are common to
every board (`boards/hx20.sdc`).

GitHub Actions (`.github/workflows/build.yml`) compiles the four boards and keeps the
`.rbf` files as an artifact; a `v*` tag also creates a release.

## Credits

- **Manuel Teira (teiram)**: the Calypso core.
- **uiterlix**: the MiSTer core, the games and the photo of the computer (GPL v3).
- **Daniel Wallner, MikeJ, Sorgelig and others**: the T80.
- **mist-devel**: mist-modules and the MiST firmware.

## Thanks

- To the **[Retro-Wiki](https://www.retrowiki.es) FPGA-dev Team**.
- To **Ron (RetroCripta)**, for his ideas and for testing the builds.

## AI assistance and resources

Parts of this port were developed with the assistance of Claude (Anthropic): code,
simulation and documentation. Access was provided by
[Advanced Computer Trading, S.L.](https://www.actsl.com), which authorised its publication.
Design decisions, integration, hardware testing and the final review were done by the author.

## License

This program is free software: you can redistribute it and/or modify it under the terms of
the GNU General Public License as published by the Free Software Foundation, either version
3 of the License, or (at your option) any later version. See [LICENSE](LICENSE).

Version 3 is needed because the mist-modules files are GPL v3 or later. The top of the Calypso
core is GPL v2 or later; its other files have no notice (calypso-ports has no LICENSE
file), and third-party files keep their own notices. The ROMs of the computer, in
`releases/`, belong to their owners.

## Disclaimer

This project is provided "as is", without warranty of any kind. In no event shall the
authors be liable for any damage arising from its use; use it at your own risk.

---

Port by Shaeon (Carlos Palmero).
