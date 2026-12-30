# Recovery

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

An E-M5 III with changed firmware can fail to start, or crash and restart on every start, which is called a bootloop.
A small loader at the start of flash memory, the boot area, has its own card updater. Holding OK at power-on can run it
even when the main program can't start.

We have two records of a card update bringing back an E-M5 III that would not start. One was in a bootloop[^cam6] and the other had
a black screen.[^cam7] Both times the file on the card was another of our test builds. We have no record of the stock
file rescuing a camera that would not start. We do have one record of this updater writing the stock file back to our
camera, from XF2 test firmware that still started.[^cam12]

The steps and file names here are for the **E-M5 III, firmware 1.7**. We haven't tried this on any other camera.

## What to do first

**If you have already started an update with OK**, go by [what the lamp means](#what-the-lamp-means) first. While the
lamp is solid, leave the camera alone. If it hasn't lit yet, follow [If the lamp stays dark](#if-the-lamp-stays-dark).
Apart from the first and last rows, this table is for a camera with no update in progress.

| what the camera does | what to do |
|---|---|
| The AF lamp is solid | An update may be running. Leave the battery, card and power switch alone. The updater shows nothing on the screen.[^cam1][^fw6] |
| It is frozen outside an update, and the power switch does nothing | Leave the switch off and follow steps 2 to 5 of the [recovery procedure](#recovery-procedure). Taking the battery out got our E-M5 III out of several hangs with test firmware.[^cam8] |
| It starts on some tries, or reaches live view and then resets | Switch it off and on again. Two kinds of early test build needed several tries before the camera started normally.[^cam9] Then put the stock file back with the [recovery procedure](#recovery-procedure). |
| It restarts over and over and never reaches live view | Follow the [recovery procedure](#recovery-procedure). On our camera the stabiliser started and stopped again and again. A card update brought it back.[^cam6] |
| The screen stays black and nothing seems to start | Follow the [recovery procedure](#recovery-procedure). Our E-M5 III went black running XF2 test firmware. Holding OK with an earlier test build on the card brought it back.[^cam7] |
| It won't start, and the lamp stays dark with OK held | See [If the lamp stays dark](#if-the-lamp-stays-dark). We have no record of a way back from this. |

*First action by symptom, on an E-M5 III. XF2 is our test firmware, the OM-5 II 1.1 software running on the E-M5 III.*

## Recovery procedure

**Already switched on holding OK?** Go to [what the lamp means](#what-the-lamp-means) first, even if the lamp is dark.

> [!WARNING]
> Start every flash with a full battery. The E-M5 III boot-area updater has no battery check.
> **Never open the battery door while the lamp is solid.** A power cut while block0, the main program, is written can
> leave it incomplete. Recovery after that interruption is untested.[^fw6][^inf1]

**Settings can be lost.** After the black screen our camera came back with its settings reset.[^cam7] If you can still
get to the menus, write down any settings you need first. These steps assume no update is in progress.

1. **Prepare a spare card on a computer.** Copy the original stock file, `OLY_E_137_1700_0000_0000.BIN`, to it as
   `DCOLYMP/e1379999.bin`, with `DCOLYMP` at the top level of the card. That folder and name have worked on our
   camera.[^cam1] Use the unmodified file, not the one that caused the trouble. Put no other files in `DCOLYMP`. The code
   acts on several other names too, and among `E137` files it picks the one with the highest number.[^fw6]
2. **Switch off.** If the camera is frozen and the switch does nothing, leave the switch off and take the battery out.
   This has worked on our camera.[^cam8] Leave it out for 10 s, a precaution we haven't tested.
3. **Take the usual card out, and remove USB and HDMI cables and the lens.** If you use [card
   mods](../features/card-mods.md), none of them load without their card. One test build looped at start-up while its
   request file was on the card.[^cam10] Removing the cables and the lens is a precaution. We have no record of either
   making a difference.
4. **Fit a full battery.** This is a precaution, because the updater doesn't check.[^fw6]
5. **Switch on normally** to see whether the camera starts. Skip this if you have already seen it fail with the usual card
   out. If it starts, the main program still works, and the next step replaces it with the stock file. If it doesn't, the
   next step is the rescue.
6. **Switch off after the normal start in step 5.** If the camera has frozen, repeat step 2 and put the battery back.
   **Then put the prepared card in and hold OK while switching on.** Hold OK before you move the
   switch, because the loader reads the key only once, early in the start.[^fw4][^fw6] Keep holding until the lamp is
   solid. It may stay dark at first, because the updater seems to read the whole file before it lights the
   lamp.[^inf6] We haven't recorded how long that takes. If it never lights, see
   [If the lamp stays dark](#if-the-lamp-stays-dark). We hold OK this way for card updates, and it brought the camera back from the black
   screen.[^cam7] Our notes on the bootloop say only that the card updater was used.[^cam6]
7. **Wait for the lamp to blink.** A slow blink means the updater reports success. Switch off. A fast blink means it
   reports a failure. Switch off and check the file on a computer against the stock original before you try it again.
8. **After a slow blink, switch on normally.** After the recorded bootloop rescue the camera started
   normally.[^cam6] After the black screen it came back with its settings reset.[^cam7]

### What the lamp means

The lamp is the AF lamp on the front of the camera. We have seen it stay on during an update and blink at the
end.[^cam1] The meaning of the two blink speeds comes from the code, and we have no record of a fast blink on our camera.

| lamp | meaning |
|---|---|
| steady | writing, do not touch the camera |
| slow blink | the updater reports success, switch off |
| fast blink | the updater reports a failure |

*What the lamp shows during a card update.[^fw1][^fw6]*

Neither blink confirms which blocks were written correctly. A fast blink can mean that the file failed its checks and
nothing was written, or that a write failed. Once writing starts, the boot-area updater reports only its last write. It
reads each block back but compares nothing, so a slow blink can follow an earlier write that failed.[^fw6]

**If the lamp stays solid, leave the camera alone.** We have no timing for a normal update and no record of a lamp that
stayed solid for good, so we can't say how long is too long. Taking the battery out may interrupt a write. If the
battery runs flat, fit a full one and repeat step 6. We haven't tested that.

### If the lamp stays dark

We don't know how to recover a camera that won't start and whose lamp stays dark with OK held, and we have no record of
one. The lamp alone cannot locate the failure. The code gives these possibilities.

- The updater is still reading the file.[^inf6]
- OK wasn't read as held, for example because it was pressed too late.[^inf5]
- [Stage 1](#stage-1) of the loader skipped the updater and started the main program, because
  [bit 9](#bit-9-and-the-power-off-path) was set.[^fw4]
- The updater ran but could not read the card or found no file it knows. [Stage 2 has five exits](#stage-2-exits) that
  return to the main program without writing.[^fw5]
- The boot area itself is damaged, so the updater can't run.[^inf5]

Give it several minutes first. That is a precaution, not a measured time. If the lamp lights, leave the camera alone and
go to step 7. A dark lamp alone doesn't prove that the updater has stopped. But the main program's own updater lights
the lamp before it writes, so we expect that nothing is being written while it's dark.[^inf6] If it stays dark, switch
off. If the switch does nothing, leave it off and look at the lamp once more. If it's still dark, take the battery out
as a last resort. Then take the card out and check it on a computer. Look at the folder, the file name and whether the
file matches the stock original. Correct any fault, then try step 6 once more. From the code, an OK-held start clears
bit 9, so a second one might reach the updater where the first didn't.[^inf5] We haven't tested that on a camera that
won't start.

**If the lamp is still dark, stop and write down what happened.** Note the firmware that was on the camera, the last file
you flashed, and what the lamp, screen and stabiliser did. We have no further step that has worked on a
camera in this state.

If the camera starts normally with OK held, the main program still works and only the updater was missed. That happened
on our E-M5 III using XF2 test firmware, where a [fault in a copied driver](../bodies/expander-driver-swap.md#symptoms)
kept OK from reaching the updater. Trying again didn't help there.[^cam11]

### What not to try

- **Don't take the battery out while the lamp is solid**, even if the screen is black.
- **Don't use an `S137` or `DATE` file.** An `S` file is meant for updating the boot area, which holds the card updater,
  so a failed write can leave a camera that no card can recover. A boot-area block inside any other update file can
  replace the updater too, whatever the file is called. A `DATE` file skips the container and size checks ([update
  files](update-files.md)).[^fw6]
- **Don't use another camera's update file.** The stabiliser block is made for one body, and flashing another body's could
  brick the camera ([flashing](boot-and-sections.md#flashing)).[^fw1]
- **Don't count on USB or Wi-Fi updates.** They need more of the main program than the card does, so they are
  [not separate rescue paths](#the-main-program-updater).[^fw1][^inf1]

## Which failures are recoverable

On the E-M5 III the [boot-area loader](#stage-1) must enter stage 2 before it can read the
[stock 1.7 file](#recovery-procedure). The warning there about power applies to every flash. Damage to the boot area
itself has no card rescue. Recovery after a power cut while the main program is being written remains untested.

| failure | recovery |
|---|---|
| Files tested in om-emu (flipped byte, wrong body, truncated) | the main-program updater's validator rejected all three before writing. The emulator recorded zero flash writes.[^fw1][^fw2] |
| Crash only when armed or on a feature path | power off, boot, reflash. Take the battery out only for a hang outside an update[^cam1] |
| Crash on every normal boot in a shooting, live-view, lens or USB hook | OK + power with the stock file. The OK-held start is run by the boot-area loader's own updater, which needs no block0. We have no camera record for this kind.[^fix1][^fw4][^cam2] |
| Intermittent boot failure (section-load race) | Switch off and on again. The camera started after several tries.[^cam9][^inf1] Then flash the stock file. If the lamp stays dark with OK held, see [If the lamp stays dark](#if-the-lamp-stays-dark). |
| Crash in the boot chain (USRSTART, loader, section 7 constructors, file system, resource reads) | hold OK at power-on with the stock file on the card. OK is read by the boot-area loader, whose own updater needs no block0.[^fix1][^fw4][^cam2] A card update recovered one bootloop and one black screen, each with another test build on the card.[^cam6][^cam7] |
| Damage to the boot-area loader itself | no card rescue. A service centre or a flash programmer might help. We have tried neither.[^inf5] |
| Power cut while the update writes USR (block0, last) | block0 can be left incomplete. The boot-area updater does not need block0, but recovery from this exact failure has not been tested.[^fw1][^inf1][^fw6] |
| Power cut during the earlier blocks | block0 is intact, but boot reads those blocks, so it may still fail[^inf1] |
| Bad persistent state (settings value, trigger file on card) | survives a reflash. Remove card files, reset settings from the menu.[^inf1] A menu reset may not clear values that a mod keeps in the [unused tail of the settings](../features/saved-settings-and-menu-rows.md#where-the-values-live). |

*Failure kinds and the way back from each. Older readings of three rows are in [History](#history).*

## Summary

The **watchdog** is a timer that resets the camera if the software stops "kicking" it. See also
[Boot and section loading](boot-and-sections.md) and [Memory map](../hardware/memory-map.md).

- The main program's own updater checks the outer blocks before it writes anything. In om-emu its validator refused a
  flipped byte, a wrong-model file and a truncated file, with 0 flash writes in each case.[^fw1][^fw2]
- Holding OK at power-on can run a card updater in the boot-area loader, below the main program. It doesn't need the
  main program, but the boot area must be intact, bit 9 of an always-on control word must be clear, and the updater must
  be able to read the card and find a file it knows. The main
  program sets that bit in one power-off path.[^fw4][^cam2]
- Only a boot-area update writes the boot area, and our files never contain one. The updater doesn't write the settings
  or the adjustment data directly.[^fw1] The software that starts afterwards can still reset the settings.[^cam7]
- The fault handlers we traced reset the camera in about 1 s. A recurring start-up fault can cause a bootloop.
  A stalled task can leave the camera frozen while the watchdog task keeps running.[^fw1][^cam1]
- The main program is written last. A power cut while it is being written can leave it incomplete, which makes that the
  most dangerous moment. Recovery from that exact failure has not been tested.[^fw1][^inf1]
- Our test builds go through a pre-flash check script of about 90 s before they go on a camera. They are meant to keep
  everything we add switched off during boot, and a card with the stock firmware stays at hand.[^fw1][^pol1] That is no
  guarantee. Several Live ND builds
  [restarted the camera once at every power-on](../features/live-nd.md#power-on-restart), even when nobody had switched
  Live ND on.

The line below is about similar loader and update code found in other firmware. We haven't tried a rescue on those
cameras.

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

The first 384 KB of flash memory, the boot area, hold the loader that makes a card rescue possible. It is one program in
two stages. Stage 1 always runs. Stage 2 runs only when OK is held and bit 9 is clear. The two stages call each other's
functions, so they are one program split in two.[^fw6] We read them from a flash backup of one E-M5 III.[^fw4] What the
main program checks after this is under [What checks what at power-on](#what-checks-what-at-power-on).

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

On the E-M5 III, 9 is the off factor of a [sleep](sleep-and-power-off.md#control-bit-9) power-off. On an OK-held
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
- **Read-back.** This updater's flash write mode reads the data back and compares it.[^fw10] The boot-area updater
  [compares nothing](#stage-2). We haven't traced what this one does when the comparison fails, so its lamp isn't proof
  of a good write either.
- **Lamp.** Solid while working (255). Slow blink is the updater reporting success (250), and fast blink is it reporting a failure (100). Then it waits
  for power off.[^fw1] The solid lamp and the blink were seen on the camera.[^cam1]
  [What the lamp means](#what-the-lamp-means) has the table and its limits.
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


## Pre-flash check suite

Every test build we make goes through a pre-flash check script before it goes on a camera. It takes the stock file, the build
and an output folder, with an optional manifest. It runs all the checks below in about 90 s and writes `REPORT.md`.
**A build goes on the camera only with a PASS report, with any warnings listed.**[^fw1][^pol1]

This is the version we use ourselves. Our public `preflash-mn103` has fewer checks and a different self-test.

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

These rules were proposed for every build we make.[^pol4] The scripts and CSV files named in the first two rules
aren't published with these notes.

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
5. **A safe-mode key**, held at power-on so all hooks stay off, and later a boot counter in sub-CPU backup words. The
   OMKit project reports a pattern that works on its owner's OM-5 II. Its loader asks the key-state routine whether OK
   is held and skips all added code.[^ext1] On the E-M5 III 1.7 our
   [L5 card mod loader](../features/card-mods.md#safe-start) reads OK this way, but only late in start-up and only to
   skip card mods. It can't switch off a hook flashed into the firmware or help with a crash before it runs. A key that
   could do that, and the boot counter, still need research.[^inf1]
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
[^fw10]: Read in the E-M5 III 1.7 main program, 2026-11-25. See [Memory and storage](../hardware/memory-and-storage.md#flash-stores-on-top).
[^inf1]: Inferred, 2026-11-07.
[^sleep]: Inferred from the [sleep path](sleep-and-power-off.md#control-bit-9), 2026-11-30, and the boot-area loader, 2026-11-23.
[^inf2]: Inferred, 2026-11-23.
[^inf3]: Inferred, 2026-11-18. The crash record idea came from caduceus-ep7.
[^inf4]: Inferred, 2026-11-30.
[^inf5]: Inferred, 2026-12-23, from the boot-area code read on 2026-11-23.
[^emu1]: Seen in om-emu, 2026-11-21.
[^inf6]: Inferred, 2026-12-23, from the main program's updater, which shares its design with the boot-area one.
[^cam1]: Seen on our E-M5 III.
[^cam2]: Seen on our E-M5 III, 2026-11-23, with a read-only pin watch.
[^cam3]: Seen on our E-M5 III, 2026-11-18, in two Live ND test runs.
[^cam4]: Seen on our E-M5 III, 2026-11-19. The later test build passed at 18:11.
[^ext1]: Reported by the OMKit project from an OM-5 II, not our camera. Read 2026-11-21.
[^cam6]: Seen on our E-M5 III using test firmware, 2026-11-19. Our test firmware is based on the stock 1.7 software. The camera notes say "card updater" and don't say which one. The main program's own updater starts only after all sections are ready, which this build most likely never reached, so we infer it was the boot-area updater.
[^cam7]: Seen on our E-M5 III using XF2 test firmware, 2026-11-23. The file written back was another of our test builds, not the stock file.
[^cam8]: Seen on our E-M5 III using test firmware, 2026-11-06 and later. Our test firmware is based on the stock 1.7 software. In one of these hangs the power switch did nothing.
[^cam9]: Seen on our E-M5 III using test firmware, reported 2026-11-04. Our test firmware is based on the stock 1.7 software.
[^cam10]: Seen on our E-M5 III using test firmware, 2026-10-24. Our test firmware is based on the stock 1.7 software. The notes don't record a start with the file removed.
[^cam11]: Seen on our E-M5 III using XF2 test firmware, 2026-11-23.
[^cam12]: Seen on our E-M5 III using XF2 test firmware, 2026-11-23. A fault in that build kept an ordinary OK-held start from reaching the updater, so this isn't a test of the steps on this page.
[^pol1]: Project policy since 2026-11-07.
[^windows]: Read in the E-M5 III 1.7 firmware, 2026-11-25. See the [driver windows](../hardware/memory-and-storage.md#write-guard).
[^order]: Read in the firmware, 2026-11-25, [loader hand-off](../hardware/cpu1-cpu2.md#start-up).
[^pol2]: Project decision, 2026-11-19.
[^pol3]: Added to the suite on 2026-11-21.
[^pol4]: Proposed 2026-11-07.
[^pf7]: Read in the firmware, 2026-12-07, after a review of gaps in our pre-flash checks.
[^pf8]: Read in the firmware, 2026-12-07, for the mod loader's start-up readiness. Checked with our own test mods.
[^pf9]: Read in the pre-flash checker, 2026-12-15. H1 was extended to our own branches after a reset in the AF Mode menu.

[^pf11]: Read in the pre-flash checker, 2026-12-15. K3 added the static address check after a card mod froze the camera.
[^fix1]: Corrected 2026-11-23. The older reading is in [History](#history).

## History

- 2026-12-29: the summary said the card updater works even when the main program can't start. It now lists what else has
  to be true. The page also said the E-M5 III key-state routine hadn't been looked up. Our card mod loader has used it
  since November.
- 2026-12-24: the first steps could be read as taking the battery out during an update, and the page warned about lost
  settings only after the flash. Both now come first.
- 2026-12-23: the page did not say that both recorded rescues of a camera that would not start used one of our test
  builds, not the stock file. It also said that damage to the boot area needs a service centre or a flash programmer. We
  have tried neither, so it now says they might help.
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

