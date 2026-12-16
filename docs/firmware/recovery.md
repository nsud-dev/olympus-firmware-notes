# Recovery

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-13.*

Flashing your own firmware can leave a camera that won't start, or one that crashes and restarts on every start, which
is called a bootloop. An SD card can fix most of these failures. The boot area, a small loader at the start of flash
memory, has its own card updater, which can run before the main program if OK is held and [bit 9](#bit-9-and-the-power-off-path) is clear.
Damage to the boot area itself can't be fixed that way. A power cut while the main program is being written can leave it incomplete,
and whether a card recovers from that exact failure has not been established.

The **watchdog** is a timer that resets the camera if the software stops "kicking" it. See also
[Boot and section loading](boot-and-sections.md) and [Memory map](../hardware/memory-map.md).

## Summary

- The main program's own updater checks the outer blocks before it writes anything. In om-emu its validator refused a
  flipped byte, a wrong-model file and a truncated file, with 0 flash writes in each case.[^fw1][^fw2]
- Holding OK at power-on runs a card updater in the boot-area loader, below the main program. It works even when the
  main program can't start, as long as the boot area is intact and bit 9 of an always-on control word is clear. The main
  program sets that bit in one power-off path.[^fw4][^cam2]
- Only a boot-area update writes the boot area, and our files never contain one. They never touch the settings and
  adjustment data either.[^fw1]
- The fault handlers we traced reset the camera in about 1 s. A recurring start-up fault can cause a bootloop.
  A stalled task can leave the camera frozen while the watchdog task keeps running.[^fw1][^cam1]
- The main program is written last. A power cut while it is being written can leave it incomplete, which makes that the
  most dangerous moment. Recovery from that exact failure has not been tested.[^fw1][^inf1]
- Our test builds go through a pre-flash check script of about 90 s before they go on a camera. They keep everything we
  add switched off during boot, and a card with the stock firmware stays at hand.[^fw1][^pol1]

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III, E-M1X and E-PL7. [All cameras](../bodies/cameras.md).*

## What checks what at power-on

A small loader at the start of flash memory runs first. It is not part of any update file. It looks at the OK key, and
if OK is not held it starts the main program from flash memory. None of the steps after that checks a checksum or a
signature, so a damaged main program runs as it is.

- **The boot-area loader starts block0** at its entry point. It does no checksum of block0.[^fw4] Its two stages are
  described in [The boot-area loader](#the-boot-area-loader).
- **Block0 never checks itself.** The boot stub and the section loader copy without any checksum or signature. A read
  error is only logged. Section 7's constructors run right after it loads.[^fw1]
- **Every boot also reads blocks 1, 2 and 4.** A function in `res.c`, on the `USRSTART_LOAD` path, reads the OSD,
  RESCOM, PIC and data areas of flash.[^fw1]

### Watchdog and resets

The software has to reset the watchdog every few seconds, or the watchdog restarts the camera. The camera also
restarts itself on purpose after any serious fault. A hang is different. If one task freezes but the rest keeps
running, the watchdog is still being reset, so the camera stays in that state until the battery is taken out.

- **The watchdog is in the always-on power block.** There is no separate processor for it.[^fix1] The setter writes the
  time-out n to bits 0-5 of the watchdog register and commits with `0x20041001`. A kick writes the key `0x19191012`.
  Boot sets a time-out of 10. The task `PER_WDT` (id 25) kicks every 3 s.[^fw1]
- **A deliberate reboot is a watchdog time-out of 1, then a spin.** "COMMON Reboot", the NMI handlers and the flash
  write guard all do this. The NMI path saves the registers and prints "NMI_INT Hassei!".[^fw1]
- On these paths the camera resets in about 1 s, and a fault on every boot is a bootloop.[^fw1]
- A stalled task can leave the camera frozen if `PER_WDT` keeps kicking. One Live ND test build needed a battery
  pull.[^fw1][^cam1]

See also: [Power block](../hardware/power-block.md).

## The boot-area loader

The first 384 KB of flash memory hold the loader that makes a card rescue possible. The boot area at the start of flash holds one program in two stages. Stage 1 always runs. Stage 2 runs only when OK
is held and bit 9 is clear. The two stages call each other's functions, so they are one program split in two.[^fw6] We read them from a
flash backup of one E-M5 III.[^fw4]

The boot area ends with the same kind of trailer as a block in the update file, with the E-M5 III model number and a
checksum. Nothing checks that trailer at power-on.[^fw6]

```mermaid
flowchart TD
  P(["Power on"]) --> S1["Stage 1"]
  S1 --> K{"OK key held?"}
  K -- "no" --> B0["Main program (block0)"]
  K -- "yes" --> F{"Bit 9 set?"}
  F -- "set" --> B0
  F -- "clear" --> S2["Stage 2 updater"]
  S2 -- "card or file error" --> B0
  classDef focus stroke-width:3px
  class S2 focus
```
*Stage 1's choice at power-on. Arrows show the order of control. The stage 2 updater, the card rescue, has a bold outline.*

### Stage 1

Stage 1 runs at power-on. Its first part runs from the chip's small on-chip memory, which some hardware step fills
before the first instruction.[^fw6][^inf4] That part sets up the clocks and the DRAM and loads the rest of stage 1
into DRAM.[^fw6] The rest then does this.[^fw4][^fw6]

1. It arms the watchdog with the same time-out the main program uses.
2. It reads three board straps and turns them into a board code. Three of the eight possible readings make it stop
   for good, and the watchdog then resets the camera.
3. It loads the flash bad-block table. If one of its three copies is blank it rebuilds the table and writes it back.
4. It writes `0x100` to a pad register and reads bit 4 of the pad input. If the bit is 1, it boots normally.
5. Else it reads and clears bit 9 of the always-on control word. If that bit was 1, it boots normally.
6. Otherwise it copies stage 2 to RAM and runs it.

A normal boot copies the first 60 KB of block0 to RAM and enters it. Stage 1 does no checksum of block0 and ignores
read errors. A flash page that never reports ready is retried until the watchdog resets the camera.[^fw4][^fw6]

Stage 1 touches only one byte of the core-shared block, the board code. Stage 2 also writes two halfwords there, the
serial port index and a flag. Neither the E-M5 III nor the OM-5 main program addresses the board code byte
directly.[^fw4][^fw6]

### Stage 2

Stage 2 is 320 KB, a small OS of its own with ten tasks. It has a NAND driver, an SD card stack, a serial shell and
**its own card updater**.[^fw4][^fw6]

- It looks in `DCOLYMP` for eleven kinds of file, listed in [update files](update-files.md). The usual update file
  `E137????BIN` is one of them. Another kind,
  `S137????BIN`, is marked as a boot-area update. A `DATE????BIN` file is written raw to a fixed place in flash
  without any container check.[^fw6]
- When several files match one pattern, the one whose four-character number is highest, read as hexadecimal,
  wins.[^fw6]
- It handles every component type (USR, OSD, PIC, RESCOM, LUKE, BOOT and more).[^fw4]
- It checks every component (descrambles, checksum, type, model) before it writes anything.[^fw6]
- It writes a boot-area component first, then LUKE, PIC, RESCOM, OSD and USR last, the same order as the main
  program's updater. Only the boot-area component is compared with flash first and skipped if equal.[^fw6]
- After each write it reads the flash back but compares nothing. Only the status of the last write decides the
  lamp.[^fw6]
- It holds the watchdog off while it works and has no battery check.[^fw6]
- It reports "UPDATE SUCCESS" or "UPDATE FAIL" on the debug serial port, sets a lamp mode and waits for the power
  switch.[^fw4][^fw6]
- The updater is tasks 5 and 6. It does not need block0.[^fw4][^fw6]

### The OK key

Stage 1 enters stage 2 when the pad reads low at power-on and bit 9 is clear.
That pad is entry 2 of block0's pin table (interrupt `0x32`,
gio id 194).[^fw4] **Pad 2 is the OK key.** A read-only pin watch on an E-M5 III logged pad 2 low exactly twice, during
the two 3-second OK holds of an OK-only run, and at no other time.[^cam2]

The OK key selects the boot-area updater, which can run without block0. For a card update, stage 1 must enter
stage 2 and stage 2 must find and read the file.[^cam2][^fw4][^fw6]

### Bit 9 and the power-off path

The main program sets bit 9 in its power-off path, when property `0xa011` equals 9. It is a plain store. The same code
is in the OM-5 and OM-5 II 1.1.[^fix1] Property `0xa011` is the u8 at +6 of the "small" store (layout 10, same packing
in all three bodies, E-M5 III setting id 3016). Its key name is `MODE_POWEROFF`, setting id 3023 on the OM-5 and 3025
on the OM-5 II.[^fw9] The E-M5 III has three writers of it.[^fw5]

On the E-M5 III, 9 is the power-off reason for [sleep](sleep-and-power-off.md#control-bit-9). On an OK-held
start, stage 1 clears the bit and, if it was set, boots normally. That would let OK wake the camera without
starting an update.[^sleep] If a program kept `0xa011` at 9, each power-off would set the bit again. We suspect
that happened with one of our test images.[^inf2]


### Stage 2 exits

The firmup task boots block0 without writing through one exit routine. That routine prints "UPDATE OPERATION WAS NOT
PERFORMED" to the UART, then copies part of block0 from flash to RAM.[^fw5] Five places call it.

- an unmount error
- a mount error
- a file-search error other than not-found
- a load error
- no file found for any of the 11 types

The "File Init" check and the "SCPU Init" check always pass. The always-on cause decode reads `+0x48` and `+0x00` bit 1
and stores a code. No reader of that code was found, and the backup words `+0x08` to `+0x3c` only have a setter. The five
exits above all concern the card or file. None depends on the cause code.[^fw5]

## Flash map and what an update writes

The firmware file holds five parts. This section shows where they and everything else sit in flash, and the fixed
order in which an update writes them, with the main program last.

The flash is 128 MB.[^fw1]

| range | contents |
|---|---|
| `0x40000000`–`0x40060000` | boot area. Written only by update kind BOOT (`0x10`). |
| `0x40060000`–`0x40780000` | data window |
| `0x40780000`–`0x41f60000` | block0 (USR) |
| `0x41f60000`–`0x42160000` | data window |
| from `0x42160000` | OSD |
| from `0x43f60000` | RESCOM |
| `0x47180000`–`0x47a80000` | PIC |
| `0x47a80000`–`0x48000000` | two adjacent data windows meeting at `0x47b80000` |

*Flash map. The flash also appears at the alias `0x80000000`.[^fw1]*

The three data regions in the map contain [four write windows](../hardware/memory-map.md#write-guard).
During normal operation a write must fit inside one window. Otherwise the flash write guard sets the watchdog
to `0x81` and spins, so the camera resets.[^fw1][^windows]

Our .BIN files (USR, OSD, RESCOM, LUKE, PIC) never touch the boot area or the settings and adjustment data.[^fw1]

**Write order.** We ran the camera's own writer in om-emu on the stock file.[^fw2]

1. LUKE, to the IS sub-CPU
2. PIC
3. RESCOM
4. OSD
5. **USR (block0) last**

Each flash component is erased over its whole range, programmed and read back. There is no rollback.[^fw2]

## The main-program updater

This section covers the updater inside block0, which reads `DCOLYMP/e1379999.bin` like the boot-area one. An OK-held
start can run the boot-area loader's own updater instead, as described in [The boot-area loader](#the-boot-area-loader).

- **Tasks.** Same design and task ids as the E-P7. `FIRMUP_CLI` is id 88, `FIRMUP_SRV` id 18 and `FIRMUP_LED`
  id 118.[^fw1]
- **Start.** SRV is started only in the last user-start stage, USRSTART5, after all 10 sections are ready.[^fw1] CLI has
  no static start. It is most likely the camera-app manager's MISC/FIRMUP sub-app.[^inf1]
- **The validator checks every component before writing anything.** It checks the model (`0x1370`), the type ('E'),
  that the header equals the trailer, and a word checksum over the descrambled payload. It does not check the
  version.[^fw1]
- **Validator runs.** We ran it natively in om-emu. Stock and a Live ND test build pass. A flipped byte gives `0x3211`.
  The OM-5 model gives `0x3202`, and so does truncation. All of these runs made **0 flash writes**.[^fw2]
- **It does not check nested sub-block checksums.** A block 2 sub-block with a wrong checksum, with the outer block's
  checksum fixed, passes with `0x0` in modes 2, 1 and 0. Only "... Gets" is printed per component. So this validator misses
  that error, and the pre-flash self-test's `subblock-sum` case can't show F3 failing. A flipped byte,
  where the outer checksum is wrong, still gives `0x3211`.[^emu1]
- **Lamp.** Solid while working (255). Slow blink is the updater reporting success (250), and fast blink is it reporting a failure (100). Then it waits
  for power off.[^fw1] The solid lamp and the blink were seen on the camera.[^cam1]

| lamp | meaning |
|---|---|
| steady | writing, do not touch the camera |
| slow blink | the updater reports success, switch off |
| fast blink | the updater reports a failure |

*What the lamp shows during a card update. The lamp shows the updater's own result. The boot-area updater's read-back compares nothing, so only the status of its last write decides the result.[^fw1][^fw6]*

- **The block0 updater needs almost the whole boot.** That means the boot stub, the loader, all sections, USRSTART2
  to USRSTART5, the file system task and the resource reads.[^fw1][^inf1] Block0's update runs in the camera app's
  MISC/FIRMUP sub-state, and `FIRMUP_SRV` starts in the last user-start stage, so it needs the stage 2-4 tasks too.[^fw5][^inf2]
- **USB updates** (OM Workspace) **and Wi-Fi updates** need even more, the USB stack, the GUI and the ARM. So they are not
  independent rescue paths.[^fw1][^inf1]

### Other bodies

Every body we hold has `FIRMUP_CLI`, `FIRMUP_SRV` and `DCOLYMP`, and a card file pattern with its own model
number.[^fw3]

| body | card file pattern |
|---|---|
| E-M5 III | `E137????BIN` |
| E-M1 III | `E139????BIN` |
| OM-5 | `E144????BIN` |
| OM-1 | `E143????BIN` |
| PEN-F | `E122????BIN` |
| OM-5 II | `E148????BIN` (in the expanded image) |

*Card update file pattern by body. String search of each image, the OM-5, OM-5 II and E-M1 III on the expanded images.[^fw3][^fw6]*

The NMI message "NMI_INT Hassei" is in all six. "COMMON Reboot" is in all but the PEN-F.[^fw3]


## Which failures are recoverable

On the E-M5 III the [boot-area loader](#stage-1) must enter stage 2 before it can read the
[stock 1.7 file](#recovery-procedure). Damage to the boot area itself has no card rescue.
Recovery after a power cut while the main program is being written remains untested.

> [!WARNING]
> Start every flash with a full battery. Never open the battery door while the lamp is solid.[^fw6]

| failure | recovery |
|---|---|
| Files tested in om-emu (flipped byte, wrong body, truncated) | the main-program updater's validator rejected all three before writing. The emulator recorded zero flash writes.[^fw1][^fw2] |
| Crash only when armed or on a feature path | power off (battery pull if hung), boot, reflash[^cam1] |
| Crash on every normal boot in a shooting, live-view, lens or USB hook | OK + power with the stock file. The OK-held start is run by the boot-area loader's own updater, which needs no block0.[^fix1][^fw4][^cam2] |
| Intermittent boot failure (section-load race) | The camera sometimes started.[^cam1][^inf1] If the lamp stays dark with OK held, [stop and write down what happened](#recovery-procedure). |
| Crash in the boot chain (USRSTART, loader, section 7 constructors, file system, resource reads) | hold OK at power-on with the stock file on the card. OK is read by the boot-area loader, whose own updater needs no block0.[^fix1][^fw4][^cam2] |
| Damage to the boot-area loader itself | no card rescue. It needs a service centre or a flash programmer. |
| Power cut while the update writes USR (block0, last) | block0 can be left incomplete. The boot-area updater does not need block0, but recovery from this exact failure has not been tested.[^fw1][^inf1][^fw6] |
| Power cut during the earlier blocks | block0 is intact, but boot reads those blocks, so it may still fail[^inf1] |
| Bad persistent state (settings value, trigger file on card) | survives a reflash. Remove card files, reset settings from the menu.[^inf1] |

*Failure kinds and the way back from each. Older readings of three rows are in [History](#history).*

## Recovery procedure

The stock file and card name below are for the **E-M5 III, firmware 1.7**.

> [!WARNING]
> Start every flash with a full battery. The E-M5 III boot-area updater has no battery check.
> **Never open the battery door while the lamp is solid.** A power cut while block0 is written can leave it
> incomplete. Recovery after that interruption is untested.[^fw6][^inf1]

1. Keep a spare card with only `DCOLYMP/e1379999.bin`, a copy of the stock `OLY_E_137_1700_0000_0000.BIN`. No other
   files in `DCOLYMP`, because the boot-area updater acts on several other names too.
2. If the camera is hung outside an update, take the battery out, wait 10 s and put it back in.
3. Remove anything that wakes a feature at boot: our request files (`LND*.ARM` and the like), USB and HDMI cables, and
   the lens.
4. Normal power-on. If it boots, flash the stock file the usual way.
5. If it loops or dies at power-on, put the spare card in and **hold OK while switching on**. Keep holding until the
   lamp is solid.

**If the lamp stays dark with OK held, stop and write down what happened.** The lamp alone cannot locate the
failure. [Stage 1](#stage-1) can skip the updater, and [stage 2 has five exits](#stage-2-exits) that return to
the main program without writing.[^fw4][^fw5]

A solid lamp followed by a slow blink means the updater reports success, so switch off. A fast blink reports
failure. Stage 2 uses only the last write's status and does not compare the data it reads back. Neither blink
confirms which blocks were written correctly.[^fw1][^cam1][^fw6]

## Pre-flash check suite

Every test build we make goes through a pre-flash check script before it goes on a camera. It takes the stock file, the build
and an output folder, with an optional manifest. It runs all the checks below in about 90 s and writes `REPORT.md`.
**A build goes on the camera only with a PASS report, with any warnings listed.**[^fw1][^pol1]

| check | what it checks |
|---|---|
| F1–F4 | the container and checksums, that the components match stock, and the camera's own validator run in om-emu |
| F5 | nested sub-block checksums, statically, because the camera's own validator (F3) only checks the outer USR, OSD, RESCOM, LUKE and PIC blocks[^pol3][^emu1] |
| B1–B3 | the boot stub, the section table and section ends, and the functions on the recovery path and the idle boot |
| C1 | no new store into program code: FAIL in the always-loaded code and the body's protected range, WARN in the other loaded sections[^pf7] |
| S1–S2 | that new bytes sit inside loaded sections, and that no hook reaches a later section without a READY test for that section. S2 also follows our stubs, `mov imm32,An` + `jmp (An)` and pointers written into stock tables, and flags the LOADED word[^pf7] |
| R1 | that each feature stays in its own region |
| A1–A3 | native evidence for every absolute address, plain MN10300 instructions only, aligned accesses |
| H1 | A branch into the middle of the bytes replaced by a hook fails the check, whether the branch is in stock code or ours.[^pf9] A jump written at run time must fit within one 16-byte line.[^pf7] |
| K1-K4 | The checks verify card mod files and checksums. Required mods must be present on the card, with no circular dependencies. Each API word must be covered by the requested version or checked against the API size. Asynchronous mods call `mb_ready` and their hooks start with a readiness test.[^pf8] K3 rejects direct image-engine register addresses in mods.[^pf11] K5 runs the start-up race test in om-emu.[^pf8] |
| T1 | time with interrupts off and in the kernel critical section, counted in om-emu, plus a static loop scan[^pf7] |
| E1–E2 | om-emu boot plus a 13-step script behaving as stock, and which changed bytes ran with nothing armed |
| N1 | negative control. The manifest's feature probes must match the build and not the previous build (`--prev`).[^pol3] |
| W1 | om-emu write watch over free space (`regions.csv`, `census.csv`) and the build's new bytes. On with `--emu`.[^pol3] |

*The pre-flash checks. The detail of S2, W1 and F5 is below the table.*

- **S2 order.** S2 checks readiness by section index, 1 to 10.[^pol2] CPU1 reads sections 1 and 7, but waits
  for CPU2 to finish section 6 before reading 7. The [read order](boot-and-sections.md#the-ten-sections) is
  1 through 10. Sections 7 to 10 [become ready together](boot-and-sections.md#loaded-is-not-usable) at `5_1`.
  The old check assumed 7 followed 1 and passed a build that boot-looped on the camera.[^cam4][^order]
- **Section ends.** The list of accepted section ends also has section 3's, so a raised section 3 end is a WARN, not a
  FAIL. One raised value is listed as camera-proven, since a later test build passed.[^cam4]
- **W1 control.** Canary stores in idle-boot code are W1's positive control. The self-test saw 280 canary
  writes.[^emu1]
- **F5 reason.** The validator in om-emu returns `0x0` on a file whose nested sub-block checksum is wrong, in modes 2, 1
  and 0.[^emu1]

### Self-test

`selftest.py` follows the om10mi-mods method. It builds deliberately broken images and runs a real build that
boot-looped on the camera. Each must FAIL its named check, and stock must not.[^pol3]

The broken images cover a bad checksum, a section overlap, a boot-stub byte, an unloaded hook, the section-1→4 and
section-2→7 boot races, a dangling address, an AM33 instruction, a misaligned store, a foreign region, text past a
section end, a recovery-path byte, a replaced body, a probe that matches the previous build, and a nested sub-block
checksum.

- All static cases behave as required.[^fw1]
- The om-emu cases behave as required. They are the E1 hang, the E2 unarmed stub, W1 writes to free RAM, and the F3
  flipped byte, which gives `0x3211` checksum_error.[^emu1]
- Every check except the WARN-only F4 and B3 has now been shown failing, and stock passes with W1 on.[^emu1]

**Calibration.** Stock passes. A current HHHR test build passes with warnings. **The build with the boot-race bug
fails on its boot-race hook, the real dead-at-power-on bug.** The corrupt, overlap and unloaded test files fail.[^fw1]

**Limits.** It can't see bugs that only happen when armed, the real boot chain, indirect calls, or blocks 1 to 4
beyond a diff.[^fw1]

## Safety rules for our builds

These rules were proposed for every build we make.[^pol4]

1. **Pre-flight with the camera's own validator** (preflash F3). `fupcheck.mjs EMU FILE 2` in om-emu must return
   `0x0` with exactly USR, OSD, RESCOM, LUKE and PIC. A build never contains a BOOT or extra component.[^fw1]
2. **Recovery-path diff** (preflash B2 and B3).
   `recovery_reach.py checkbin recovery-path-functions.csv,idle-executed-functions.csv STOCK BUILD`. Every hit must be
   camera-proven or explained in the PROCEDURE. Today the camera-proven hits are the section-end constants and one
   focus-stack site. The static list (2,579 functions) is a lower bound. It misses indirect calls, so the boot-race
   build's hook is not in it.[^fw1]
3. **Nothing of ours acts during boot.** Guard boot-reached hooks and keep them no-ops until the shooting app is up, so
   the update boot runs stock code.[^inf1]
4. **Arm state only in RAM**, so resets come up disarmed. Read request files only on an armed user action, never at
   boot.
5. **A safe-mode key**, held at power-on so all hooks stay off, and later a boot counter in sub-CPU backup words.
   The OM-5 II shows a camera-proven pattern in the OMKit project. Its loader asks the key-state routine whether OK is
   held and skips all added code.[^cam5] The E-M5 III key-state routine has not been looked up. Both ideas need
   research, the key reader address and free backup words.[^inf1]
6. **A hang-to-reboot watchdog only while armed**, never at boot. At boot it would turn a boot hang into a bootloop.

## Open questions

- **Crash record.** The idea is to hook the NMI path right after its 1 s watchdog set. It would copy the fault frames,
  the task id, the sections loaded and the capture ring into RAM that boot does not clear, and write them to the card
  on the next half-press. It would show the PC of resets that happen before the Wi-Fi shell is up, such as the Live ND
  power-on reset.[^inf3] It is unproven anywhere. Does DRAM survive the watchdog reset? Snapshots of the exception save
  area in two Live ND test runs were inconclusive. The area was all `0xff` after power-off and boot, and the reset
  itself was not captured.[^cam3]
- **Serial rescue.** Block0 sets up the debug UART first and never polls it at boot. Stage 1 does not listen either.
  Stage 2 does. With OK held it starts a serial shell on the same port before the updater, with commands that read
  and write memory. That is a possible rescue route, untested, and the board pads are still unknown.[^fw5][^fw6][^inf2]
- **What starts block0's `FIRMUP_CLI`?** The camera app's MISC/FIRMUP sub-app is a likely caller.[^inf1]
  An OK-held card update runs [stage 2](#stage-2) independently of block0, so it cannot identify that caller.[^fw4][^cam2]

## Further reading

- [Boot, a walk-through](../guides/boot.md) follows the camera from power-on to live view.
- [Firmware files and updates](../guides/firmware-file.md) explains what is inside an update file.
- [Modifying the firmware](patching-techniques.md), section 13, covers recovering from a bad flash.

## Address reference

E-M5 III 1.7 addresses. Functions are block0 addresses (base `0x60021020`) unless a body is named.

| item | address |
|---|---|
| block0 entry | flash `0x40780020` = VMA `0x60021020` |
| boot area, stage 1, stage 2 | `0x40000000`–`0x40060000`, `0x40000000`–`0x4000ffff`, `0x40010000`–`0x4005ffff` |
| block reads at every boot | OSD `0x42160000`, RESCOM `0x43f60000`, PIC `0x47180000`, data `0x47a80000` |
| always-on control word (bit 9) | `0x98e00000` |
| watchdog register, kick register | `0x98e0008c` bits 0-5, `0x98e00090` |
| pad register written, pad input read | `0x9b8001f0`, `0x9b8001ec` bit 4 |
| core-shared byte touched by stage 1 | `0x8ff00160` |
| NMI register save area (exception save area) | `0x629be000` |
| debug UART | `0x98700000` |
| stage 2 cause code | `0xa25d3d8e` |

*Memory and registers.*

| item | address |
|---|---|
| section loader | `0x60045e2e` |
| section 7 constructor table | `0x611d4364` |
| block reads at boot (`res.c`) | `sub_60166a64` |
| watchdog set, boot time-out write | `sub_600226e1`, `0x60045200` |
| `PER_WDT` entry, kick | `0x600741c0`, `0x4700101b` |
| "COMMON Reboot", NMI handler, flash write guard | `0x6005849f`, `0x60069f5a`, `0x600c4680` |
| flash write guard check | `sub_600c463a` |
| erase, program, read back | `0x60022353`, `0x600c4922` |
| `FIRMUP_CLI`, `FIRMUP_SRV` entries | `0x60c3a1b3`, `0x60c3a638` |
| `FIRMUP_SRV` start in USRSTART5 | `0x6019de8a` |
| validator | `sub_60c3aa36(buf, size, mode, out)` |
| `FIRMUP_LED` lamp | `0x601fca3a` |
| OM-5 `startFirmupSubAppStateMisc`, used at | `0x60fa1b90`, `0x60d31e38` (OM-5) |
| power-off path, bit 9 store | `sub_6005f203`, `0x6005f2f5` → `0x6006423a` |
| writers of property `0xa011` | `0x612a822b`, `0x603ee8f3`, `0x60442c8d` |
| block0 pin table (pad 2) | `0x60026280` |

*Block0 functions and tables.*

| item | address |
|---|---|
| reset word, first jump | flash `0x40000000`, `0x47001010` |
| stage 1 part A, part B, stage 2 run addresses | `0x47001000`, `0x60000200`, `0x60030000` |
| stage 1 decision | `0x60001578` |
| pad read, bit 9 read and clear | `0x60001668`, `0x6000116f` |
| board code byte | `0x8ff00160` |
| stage 2 copy | flash `0x40010000`–`0x4005ffff` to RAM `0x60030000` |
| normal boot copy, jump | flash `0x40780000` to `0x60021000`, `jmp 0x60021020` at `0x60001930` |
| stage 2 card search list, shell task | `0x6005f2e0`, `0x6005a311` |
| stage 2 task table, updater task | `0x6006b234`, `0x6004d1ce` |
| exit routine and its copy | `0x60065614`, copies `0x40780000`+`0xf000` to `0xa0021000` |
| exit callers: unmount, mount, file search, load, no file | `0x6004d20e`, `0x6004d234`, `0x6004d2d0`, `0x6004d323`, `0x6004d392` |
| "File Init" and "SCPU Init" checks | `0x6004d3fe`, `0x6004e73d` |
| cause decode, backup word setter | `0x6004f6fe`, `0x6004faea` |

*Boot-area loader, at its run addresses.*

| item | address |
|---|---|
| section 3 end immediate, stock value | `0x60045e1b`, `0x605d4000` |
| section 3 end proven on the camera | `0x605da000` |
| section-end constants (camera-proven hits) | `0x60045dee`, `0x60045e16` |
| focus-stack site (camera-proven hit) | `0x6065e5ec` |
| boot-race hook of the failing build | `0x601fce30` |

*Addresses the pre-flash checks name.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware, 2026-11-07. Read-only research, nothing flashed.
[^fw2]: Read in the firmware and run in om-emu on the stock file, 2026-11-07.
[^fw3]: Read in the firmware, 2026-11-19, by string search, on the expanded images for the OM-5 and E-M1 III.
[^fw4]: Read from a flash backup of one E-M5 III, 2026-11-23. All 16 files matched their logged sums.
[^fw5]: Read in the firmware, 2026-11-23.
[^fw6]: Read from the same flash backup, 2026-11-30, with the run addresses of each part and the other bodies' main programs for the file names.
[^fw9]: Read in the firmware, 2026-11-30, from the [OM-5 II settings map](../bodies/settings-map-om5ii.md).
[^inf1]: Inferred, 2026-11-07.
[^sleep]: Inferred from the [sleep path](sleep-and-power-off.md#control-bit-9), 2026-11-30, and the boot-area loader, 2026-11-23.
[^inf2]: Inferred, 2026-11-23.
[^inf3]: Inferred, 2026-11-18. The crash record idea came from caduceus-ep7.
[^inf4]: Inferred, 2026-11-30.
[^emu1]: Seen in om-emu, 2026-11-21.
[^cam1]: Seen on our E-M5 III.
[^cam2]: Seen on our E-M5 III, 2026-11-23, with a read-only pin watch.
[^cam3]: Seen on our E-M5 III, 2026-11-18, in two Live ND test runs.
[^cam4]: Seen on our E-M5 III, 2026-11-19. The later test build passed at 18:11.
[^cam5]: Seen on the camera by the OMKit project, on the OM-5 II. Read 2026-11-21.
[^pol1]: Project policy since 2026-11-07.
[^windows]: Read in the E-M5 III 1.7 firmware, 2026-11-25. See the [driver windows](../hardware/memory-and-storage.md#write-guard).
[^order]: Read in the firmware, 2026-11-25, [loader hand-off](../hardware/cpu1-cpu2.md#start-up).
[^pol2]: Project decision, 2026-11-19.
[^pol3]: Added to the suite on 2026-11-21.
[^pol4]: Proposed 2026-11-07.
[^pf7]: Added 2026-12-07 [code], after a review of gaps in our pre-flash checks.
[^pf8]: Added 2026-12-07 [code], for the mod loader's start-up readiness. Checked with our own test mods.
[^pf9]: Read in the pre-flash checker, 2026-12-15. H1 was extended to our own branches after a reset in the AF Mode menu.

[^pf11]: Read in the pre-flash checker, 2026-12-15. K3 added the static address check after a card mod froze the camera.
[^fix1]: Corrected 2026-11-23. The older reading is in [History](#history).

## History

- 2026-12-13: the page called a power cut while block0 is written a brick, from a 2026-11-07 inference made before the
  boot-area updater was read. It now says recovery from that failure has not been tested. The lamp is now described
  as the updater's reported result.
- 2026-11-07: the loader before block0 had not been read. It was placed at flash `0x40000000`–`0x40060000` or in mask
  ROM, and whether it checked block0 was unknown. Read from a flash backup on 2026-11-23.
- 2026-11-07: the page said the card updater lives only in the main program, so the camera had to boot most of the way
  to run it, and a patch that crashed every normal boot early enough could leave no card rescue. Replaced 2026-11-23 by
  the boot-area loader's own updater.
- 2026-11-07: the watchdog was placed in a power sub-CPU. Corrected 2026-11-23: it is the always-on power block, with
  no separate processor.
- 2026-11-07: a crash on every normal boot in a shooting hook was thought recoverable because the update boot should
  not start the shooting app. Corrected 2026-11-23: block0's OK-held update needs nearly the whole boot, so it would
  help only for faults after start-up. Superseded later that day: the OK-held start runs the boot-area updater.
- 2026-11-07: a crash in the boot chain was thought to leave card and USB unreachable, with service or a flash
  programmer the only way back. Corrected 2026-11-23: hold OK at power-on with the stock file.
- 2026-11-23: answered the open question whether the loader before block0 checks block0 or offers a rescue over USB,
  serial or test pads. It has its own card updater, gated by a pad.
- 2026-11-23: the main program was first thought to set bit 9 at start-up. It sets it in the power-off path.
- 2026-11-23: which control or test point drives the loader's pad was open, the OK key or a factory pad. Answered the
  same day: the OK key.
- 2026-11-23: both boot-area stages were listed at link address `0x60020000`. Corrected 2026-11-30: stage 1 runs in
  two parts, from on-chip memory and from `0x60000200`. Older stage 1 addresses were 0x20e00 too high.
- 2026-11-23: stage 2 was said to look for `E137` and `G137` files and to compare after writing. Corrected
  2026-11-30: eleven file kinds, and only the boot-area component is compared.
- 2026-11-19: the pre-flash section check used the assumed load order. That rule passed a build that boot-looped, so
  it now uses the ready order.

