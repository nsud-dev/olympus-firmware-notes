# Update files and card file kinds

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

Olympus and OM cameras have a card updater that takes more than one kind of update file. On the E-M5 III it looks
for eleven kinds. The everyday update, which replaces the main program, is only one of them. The others are for the
boot area itself, language packs, sounds, screen pictures, accessories and a raw data area. We read this from the
E-M5 III 1.7, and the same scheme shows up across the range.

> [!WARNING]
> Leave `S` and `DATE` files alone. An `S` file is meant for updating the boot area, which holds the card updater itself,
> so a failed write can leave a camera that no card can recover. A boot-area block inside any other update file can
> replace the updater too, whatever the file is called, so use only the unmodified stock file for your camera. A `DATE`
> file skips the container and size checks. We have never made or flashed an `S` or `DATE` file, and nobody should try.
> The [recovery](recovery.md) page explains why the boot area matters.

## Summary

- Holding OK at power-on can start the card updater, if the [conditions in Recovery](recovery.md#summary) are met. It
  looks in the card's `DCOLYMP` folder for eleven kinds of file. The normal update is one of them.[^fw1]
- When several files match one kind, the updater uses the one whose four-character number is highest, read as
  hexadecimal.[^fw1]
- Inside an update file, the second letter of each block's magic says what the block holds, such as the body's own
  parts, language, lens, flash or stabiliser.[^fw2]
- Each block header carries a kind number. For container files the updater checks every block first, then writes them in
  a fixed order, boot area first and main program last.[^fw1]
- The `OLY_A_…` files on the update server are language packs, for example `CSY` for Czech.[^fw3]

## Card file kinds

The card updater runs from the boot area, before the main program. It searches the card's `DCOLYMP` folder for these
names, in this order, and hands each file it finds to the matching path. The names below are for the E-M5 III, whose
body code is `137`. Other bodies use their own code, such as `148` for the OM-5 II.[^fw1]

| order | file name | kind | what the updater does |
|---|---|---|---|
| 1 | `S137????.BIN` | boot area | checks the container, then writes the boot-area block if it has one that differs from flash |
| 2 | `N137????.BIN` | none | recognised, nothing happens |
| 3 | `A137????.BIN` | language | checks the container, then writes |
| 4 | `M137????.BIN` | external module | checks the file, then passes it to an external module |
| 5 | `V137????.BIN` | sound | checks the container, then writes |
| 6 | `T137????.BIN` | screen pictures | checks the container, then writes |
| 7 | `DATE????.BIN` | raw data | writes the whole file to a fixed data area, with no container or size check |
| 8 | `I137????.BIN` | PSES data | checks the container, then writes |
| 9 | `F???????.BIN` | flash (strobe) | checks the file, then the external flash path |
| 10 | `K137????.BIN` | none | recognised, nothing happens |
| 11 | `E137????.BIN`, `G137`, `H137`, `W137` | normal update | checks the container, then writes |

*Card file kinds of the E-M5 III 1.7 card updater, in search order.*

The file name does not limit what a container file can hold. Every container kind runs the same routine with the
same arguments. Only the log line differs. Inside, each block is judged by its own letter and kind number. So the name
only decides the search order and which file wins, and the blocks decide what is written and where.[^fw5]

The four `?` characters are read as a hexadecimal number. `E1379999.BIN` beats `E1370001.BIN`, and `E137FFFF.BIN`
would beat both.[^fw1] Only `N` and `K` do nothing on the E-M5 III. They are most likely kept for other bodies.[^inf1]

## Block letters

An update file is a series of blocks, described on [Firmware file format](container-format.md). Each block starts
with a short magic. Its second letter tells the updater what the block holds. Most kinds also check the body code, so
a block for another camera is refused. Lens and flash blocks do not check it, because they are for accessories.[^fw2]

| letter | block holds |
|---|---|
| `E` | body parts (main program, menus, pictures, resources) |
| `A` | language |
| `V` | sound |
| `T` | screen pictures |
| `D` | C3D data |
| `I` | PSES data |
| `L` | lens firmware |
| `F` | flash (strobe) firmware |
| `M` | stabiliser, named BURE (from ブレ, "shake") |
| `K` | GPS module |
| `Q` | GPS |

*Block letters read by the card updater's kind switch.*

Older bodies, from the E-P1 to the E-PL6 and some Tough models, end their update file with an extra block whose letter
is `M`. These are most likely stabiliser programs packed with the body update.[^inf2]

## Kind numbers and write order

Each block header also carries a kind number in the low byte of its type word. The updater reads every block first. It
decodes it, checks its checksum, letter and body code, and notes its kind. Any error stops the update before anything is
written. Then it writes the blocks in a fixed order.[^fw1]

| kind | name | meaning |
|---|---|---|
| 0x10 | BOOT | boot area |
| 0 | USR | main program |
| 1 | OSD | menus and on-screen text |
| 2 | PIC | screen pictures |
| 3 | WAV | sounds |
| 4 | FRAME | frame data |
| 5 | ADJSLF | adjustment data |
| 6 | RESCOM | shared resources |
| 7 | SCPU | sub CPU |
| 8 | C3D | C3D data |
| 9 | GUIDE | guide text |
| 10 | BEAUTY | beauty data |
| 11 | GPS | GPS |
| 12 | PSES | PSES data |
| 13 | GPSMOD | GPS module |
| 14 | LUKE | very likely the [stabiliser controller's](../hardware/is-controller.md) program |

*Kind numbers. Names are the firmware's own. Meanings for FRAME, BEAUTY, PSES and LUKE are our reading.*

The write order is BOOT, LENS, FLASH, BURE, LUKE, LANG, ADJSLF, FRAME, WAV, GPS, C3D, PSES, GUIDE, BEAUTY, PIC, RESCOM,
OSD, USR. A stock E-M5 III update holds LUKE, PIC, RESCOM, OSD and USR, so it writes them in that order, the main
program last.[^fw1] None of the 64 update files on the OM server, and none of the older files we found, holds a boot
area block.[^fw4]

## Notes for mods

- The normal update file is the only kind a mod needs. Every build we have run was an `E137` file.
- Leave `S` and `DATE` files alone. The boot area holds the updater that can run without the main program.
  It isn't a sure way back ([Recovery](recovery.md)).
- The boot-area updater, the one an OK-held start runs, reads the flash back after each write but does not compare it,
  and only the last write's status sets the result lamp.[^fw1] The separate updater inside the main program does
  compare, but we haven't traced what it does when the comparison fails
  ([Recovery](recovery.md#the-main-program-updater)).[^fw6] Neither updater's lamp signal proves that every block was
  written correctly. We check every test build on the desk before it goes on a camera, but that covers the file, not the
  write.

## Address reference

| what | E-M5 III 1.7 |
|---|---|
| card updater kind switch (block letters) | `0x60c3ad00`-`0x60c3af32` |
| boot-area updater task, card kind jump table | `0x6005ff34` |
| boot-area container path | `0x6004d9f6` |

*Addresses in the E-M5 III 1.7. The boot-area addresses are in stage 2 as it runs from RAM.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware, 2026-11-30. Boot-area stage 2 of the E-M5 III 1.7.
[^fw2]: Read in the firmware, 2026-12-06. Card updater in block 0 of the E-M5 III 1.7.
[^fw3]: Read in the firmware, 2026-12-08. File names on the OM update server.
[^fw4]: Read in the firmware, 2026-12-07. Block headers of all 64 OLY update files and the older files we found.
[^fw5]: Read in the firmware, 2026-12-08. Boot-area stage 2 of the E-M5 III 1.7.
[^fw6]: Read in the E-M5 III 1.7 main program, 2026-11-25.
[^inf1]: Our reading, 2026-12-08.
[^inf2]: Our reading, 2026-12-06. The letter's meaning is read in the E-M5 III, not in the older bodies.

The boot-area `S` file path was first described publicly for the PEN-F in fishcu's oly_fw_analysis notes.

## History

- 2026-12-29: kind 14 was only called "LUKE data". It is very likely the stabiliser controller's program.
- 2026-12-29: the note about the read-back now says that it is the boot-area updater that doesn't compare.
- 2026-12-23: the warning said a `DATE` file can leave a camera that no card can recover. It now says that of `S` files only.
- 2026-12-08: new page, from the boot-area and lens-firmware notes.

