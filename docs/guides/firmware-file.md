# Firmware files and updates

<!-- house style -->

*New to these guides? Read [Before you start](before-you-start.md) first.*

Holding OK as the E-M5 III powers on can start a card updater before the camera loads its main program. On firmware
1.7, that updater can read the same five-block update file as the updater inside the main program. The two paths
matter when the main program cannot start.

## Key points

- Each block has a readable header and trailer around a scrambled payload. A checksum covers the decoded block.
- With OK held at power-on and bit 9 clear, an intact boot-area loader can start its own updater even if the main
  program cannot start. The updater still needs to [find and read the file](../firmware/recovery.md#stage-2-exits).
- The main-program updater’s server starts late in boot. Its validator checks the outer blocks before the writer runs.
- Both writers put the main program last. The AF lamp reports the updater's result, and recovery after a power cut
  during that last write remains untested.

## 1. File layout

The E-M5 III 1.7 update file, `OLY_E_137_1700_0000_0000.BIN`, contains five **blocks** packed back to back. Each
holds one part that the updater writes to its own place, such as the main program or the graphics.

| block | what it holds | size |
|---|---|---|
| 0 | the main program for the MN103 cores (code, text, menu tables) | 24 MB |
| 1 | user-interface graphics and the language files | 30 MB |
| 2 | resources: image-engine programs, the settings key table, the ARM's Linux image, and more | 50 MB |
| 3 | very likely the stabiliser sub-processor's program ("LUKE") | 256 KB |
| 4 | high-entropy data | 9 MB |

*The five blocks of the E-M5 III 1.7 file.*

The block count varies by body. The OM-1 and E-M1 III carry a sixth (on the OM-1, the power sub-processor's
program).

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| block list with offsets, flash addresses and types | [container format](../firmware/container-format.md#what-is-in-each-block-e-m5-iii-17) | [code] |
| block 3 = LUKE | updater writes it to the IS sub-CPU | [inferred] |
| blocks per body | [container format](../firmware/container-format.md#which-camera-a-file-is-for) | [code] |

*Where the block list is documented.*

Sources: [container format](../firmware/container-format.md).
</details>

## 2. Block wrappers

To read a block, start with its 32-byte header. It identifies the camera and tells you where the payload goes, how
large it is and what it contains. Skip that many payload bytes to reach the 32-byte trailer, which repeats the header
fields and supplies the checksum.

The payload uses a fixed shuffle within each group of 16 bytes and inverts each byte. Decoding needs only the shuffle
pattern. A simple additive checksum over the decoded block, stored in the trailer, guards against corruption.

The format has no signature field.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| header and trailer layout (8 words) | [container format: blocks](../firmware/container-format.md#blocks) | [code] |
| scramble pattern and checksum | same | [code] |
| repacked files accepted, also with the same version number | repacked files in the tests cited below | [camera] |
| our tool | `olyfw.py info` and `unpack` inspect the blocks and checksums | [code] |

*The wrapper, the scrambling and the checksum.*

Sources: [container format](../firmware/container-format.md), tools.
</details>

## 3. Compressed sections

The E-M5 III's main program is stored as is. The E-M1 III, OM-5 and OM-5 II compress two large stretches of theirs with
LZ4. Each is unpacked in place at boot, at the same address it occupies. A read of the stored file sees compressed data
in those ranges. The instructions become visible in the expanded image.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| `olycompress` sections and load table | E-M1 III, OM-5, OM-5 II block0; table 0x60028000 | [code] |
| none on | E-M5 III, PEN-F, OM-1 | [code] |

*Which bodies compress parts of their main program.*

Sources: [container format: compressed sections](../firmware/container-format.md#compressed-sections-olycompress-lz4).
</details>

## 4. Card updates

At power-on the first stage of the boot-area loader sets up memory, reads the board straps and loads the flash
bad-block table before it checks OK. If OK is held and bit 9 of an always-on control word
is clear, the loader starts its second stage in RAM. If that bit was set, stage 1 clears it and takes the normal boot
path. The second stage has its own card and flash drivers. It can fall through to the main program if there is no
matching update file or if mounting, finding or loading the file fails.

For an ordinary firmware container, stage 2 checks component type, model and decoded checksum before writing. It also
recognises other card file kinds. For the ordinary five-block file, its writer puts the stabiliser component first, then
block 4, resources, graphics and the main program. An update that includes a boot-area component puts that component
before the others. Stage 2 reads back after a write without comparing the data, and once writing starts its lamp result
reflects the status of the last write. A file that fails its checks also gives the failure blink.

The AF lamp is steady while the updater writes. It may stay dark before that, because the updater seems to
[read the whole file first](../firmware/recovery.md#if-the-lamp-stays-dark). A slow blink reports success and a fast
blink reports failure. Neither blink tells you which blocks were written correctly.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| boot-area path and skip condition | stage 1 checks OK and bit 9 before entering stage 2 | [code] 2026-11-23 and 2026-11-30, OK pin [camera] 2026-11-23 |
| ordinary file name pattern | `E137????BIN` in `DCOLYMP` | [code] 2026-11-30 |
| stage 2 container checks, write order and read-back | [stage 2](../firmware/recovery.md#stage-2) | [code] 2026-11-30 |
| lamp states | steady / slow blink / fast blink | [code] in the main-program updater, steady and blink [camera] on OK-held runs, dark while reading [inferred] |

*The boot-area updater and its status signal.*

Sources: [boot](boot.md#1-before-the-main-program), [recovery](../firmware/recovery.md#the-boot-area-loader),
[update file kinds](../firmware/update-files.md#card-file-kinds).
</details>

## 5. Updater requirements

The OK key can select the boot-area updater. The separate updater inside block 0 reads the same kind of file but
needs the boot stub, all ten program sections, the file system and resource reads. Its server task starts in the last
user start-up stage. We haven't traced where its client starts. The camera app's firmware-update sub-state is the
likely entry. USB and Wi-Fi updates depend on more of the running system, including the USB stack, interface and ARM.

The main-program validator checks the model, file type, matching wrapper fields and decoded checksum of each outer
block before the writer runs. It does not check version or nested sub-block checksums. In the emulator, the tests
with a flipped byte, wrong model and truncated file were rejected with zero writes.

The main-program writer erases and programs each flash component, with the main program last. Unlike stage 2, it compares
what it reads back, but we haven't traced what it does when they differ. It has no rollback.
Outside updates, the running program allows flash writes only in certain data windows and resets the camera when the
guard catches a write elsewhere. The boot area is written only by a separate boot-area update kind.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| flash | 128 MB at 0x40000000 | [code] |
| writable windows in normal operation | 0x40060000-0x40780000, 0x41f60000-0x42160000, 0x47a80000-0x48000000; guard 0x600c463a | [code] |
| boot area | 0x40000000-0x40060000, written only by update kind BOOT | [code] |
| main-program updater tasks | FIRMUP_CLI 0x60c3a1b3, FIRMUP_SRV 0x60c3a638, FIRMUP_LED 0x601fca3a | [code] 2026-11-07 |
| main-program validator | 0x60c3aa36 | [code] and emulator 2026-11-07, nested checksum test 2026-11-21 |
| main-program writer | stock file run in om-emu, main program last. [Read-back compare](../firmware/update-files.md#notes-for-mods) | [code] and emulator 2026-11-07, compare [code] 2026-11-25 |

*The flash map and its guard.*

Sources: [flash map](../firmware/recovery.md#flash-map-and-what-an-update-writes),
[main-program updater](../firmware/recovery.md#the-main-program-updater), [boot](boot.md).
</details>

## 6. Broken firmware

A fault can restart the camera through the **watchdog**, a timer in the always-on part of the main chip. In the
fault paths traced so far, the firmware sets a short timeout and stops, so the watchdog resets the camera about a
second later. If the fault recurs on each normal start, the resets form a bootloop. A hung task can instead leave
the camera frozen if the watchdog task is still running and keeps resetting the timer.

For a crash in the main program, including one during start-up, the boot-area updater can still read a stock file
from the card if stage 1 enters update mode and stage 2 can read the file. Damage to the boot-area loader itself
removes that route. We have no record of the stock file rescuing a camera that would not start. A power cut while
writing block 0 can leave the main program incomplete. The boot-area updater is independent of block 0, but that specific
interruption has yet to be tested on the camera.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| watchdog | always-on power block (2026-11-23), set via 0x600226e1; kicked every 3 s by PER_WDT | [code] |
| fault → short watchdog → reset | "COMMON Reboot" 0x6005849f, NMI handler 0x60069f5a | [code] |
| a hang doesn't reset | the camera froze and needed a battery pull in a test firmware run | [camera] |
| recovery table | [recovery](../firmware/recovery.md#which-failures-are-recoverable) | [code] + [camera] + [inferred] |

*The watchdog and the reset path.*

Sources: [recovery](../firmware/recovery.md).
</details>

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P5 and TG-5. [All cameras](../bodies/cameras.md).*

| step | E-M5 III 1.7 | OM-5 1.2 | E-M1 III 1.6 | OM-5 II 1.1 | OM-1 1.9 | PEN-F 3.1 |
|---|---|---|---|---|---|---|
| block wrapper, scrambling and checksum | yes | **confirmed** | **confirmed** | **confirmed** | **confirmed** | **confirmed** |
| blocks | 5 | **confirmed** 5 | **different**: 6 | **confirmed** 5 | **different**: 6 (block 5 = sub-CPU) | **different**: 4 |
| compressed parts of block 0 | none | **different**: 2 LZ4 sections | **different**: 2 | **different**: 2 | none | none |
| card updater in block 0 (FIRMUP_CLI, `DCOLYMP`) | yes | **confirmed** | **confirmed** | **confirmed** | **confirmed** | **confirmed** |
| card file name | `E137????BIN` | `E144????BIN` | `E139????BIN` | `E148????BIN` | `E143????BIN` | `E122????BIN` |
| main-program validator checks outer blocks before writing | yes (emulator) | not checked | not checked | not checked | not checked | not checked |
| main-program writer puts block 0 last | yes (emulator) | not checked | not checked | not checked | not checked | not checked |

*Desk checks of file layout and main-program updater details by camera. Emulator runs are marked separately.*

Sources: [container format](../firmware/container-format.md), [recovery](../firmware/recovery.md).

## Further reading

- [Firmware file format](../firmware/container-format.md), the detailed reference for the file layout.
- [Recovery](../firmware/recovery.md), what can go wrong and how to get back.
- [Boot, a walk-through](boot.md), how much of the boot the updater needs.
