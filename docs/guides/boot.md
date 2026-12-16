# Boot

<!-- house style -->

*New to these guides? Read [Before you start](before-you-start.md) first.*

## Key points

- The main program runs from RAM, but only a small always-ready part is copied there before the operating system starts.
- The other ten sections load in the background, and code that needs a section waits for its ready bit.
- A patch that jumps into a section before it is ready can fail intermittently, which is why our hooks carry a boot guard.
- The main program's card updater starts late. A separate updater in the boot-area loader can run without the main program
  when the boot area is intact, OK is held at power-on and bit 9 of the always-on control word is clear.

The boot-area loader hands control to the main program, which starts the camera in stages while the rest of itself is
still loading. That is the main reason a patch can work most of the time and still fail now and then.

The loader in the boot area and the main program's start-up are mapped from the code, up to the end of section loading.
The path from the late start-up stages to the first live-view frame is still untraced.

## Overview

The main program (block 0 of the firmware file, about 24 MB) runs from RAM. The boot code copies a small part from flash
and starts the operating system from it. Two loader tasks bring in the rest as ten **sections** while the camera starts
up. Each later stage waits for the sections it needs.

```mermaid
flowchart TD
  P(["Normal boot from the boot area"]) --> B["Entry point and boot stub"]
  B --> S0["Operating system and stage 0"]
  S0 --> S1["Stage 1"]
  S1 --> L["Loader tasks on CPU1 and CPU2"]
  S1 --> W["Section waiter"]
  L -. "copy complete" .-> W
  W -- "sets" --> R[("Section ready bits")]
  R -. "needed by" .-> S25["Stages 2 to 5"]
  classDef focus stroke-width:3px
  class L focus
```
*The loader tasks in bold copy sections while start-up continues. Dotted arrows show what each step waits for.*

A copy can finish before the code is usable. The waiter finishes setting up the section and sets its ready bit.
Sections 2 to 6 become ready one by one, then 7 to 10 together at the start-up trace mark `5_1`.

Stage 0 starts the drivers, the watchdog, power control, the battery check and the buttons. Stages 2 to 5 start the
sequencer and exposure tasks after section 2, and focus, recording and USB after section 4. The main program's card
updater server starts after section 10 is ready.

## 1. Before the main program

A small loader runs before the main program. It lives in a boot area at the start of flash, which our firmware files
never touch. It has two stages.

The first stage always runs. A hardware step puts its first few kilobytes into the chip's on-chip memory before the
processor starts. That part sets up the clocks and the main memory, then loads the rest of the stage. The rest reads
the board straps, loads the flash bad-block table and checks whether OK is held. If OK is not held, it copies the
first 60 KB of the main program into memory and jumps to its entry point. It does not check the main program.

With OK held, stage 1 checks [bit 9](../firmware/recovery.md#bit-9-and-the-power-off-path) of an always-on
control word. If set, it clears the bit and takes the normal boot path. Otherwise it starts stage 2,
a small system with its own card updater and serial shell. If there is no update file it hands over to the main program the same way. The
[recovery notes](../firmware/recovery.md#the-boot-area-loader) have the detail.

The main program does not check itself either. Nothing on the boot path verifies a checksum or signature. A read error
while loading is only logged. The checksum in the firmware file is checked only by the updater, before it writes
anything.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| entry point | flash 0x40780020 = VMA 0x60021020 | [code] |
| boot area (never written by our files) | flash 0x40000000-0x40060000 | [code] |
| loader first jump, run addresses | 0x47001010, then 0x47001000, 0x60000200 and stage 2 at 0x60030000 | [code] |
| loader's jump to the main program | 0x60001930 | [code] |
| no self-check on the boot path | boot stub, loader 0x60045e2e | [code] |
| main-program updater checks every outer component first | validator 0x60c3aa36 | [code] |

*The entry point and the boot area in flash.*

Sources: [recovery](../firmware/recovery.md#what-checks-what-at-power-on),
[boot and sections](../firmware/boot-and-sections.md#addresses).
</details>

## 2. The first instructions

The entry point does the minimum to get to C code. It masks interrupts, sets up a couple of CPU registers, points the
interrupt vectors at handlers in the part of the program that is about to be copied, prepares two RAM ranges, sets
the stack pointer into a small block of on-chip memory, and jumps to the boot stub.

Pointing the vectors at code that is not in RAM yet is safe because interrupts stay masked until the copy is done.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| mask interrupts | `and 0xf0ff,psw` at 0x60021020 | [code] |
| vector words | eight half-words to 0x8000-0x801c = low halves of handlers 0x60030020-0x60030080 | [code]; that they are vectors [inferred] |
| RAM set-up | 0x60021486 over 0x61f22900-0x61f27670 and 0x62527100-0x626b0888 | [code]; "clears them" [inferred] |
| stack | sp = 0x470007fc | [code] |

*What the first instructions set up.*

Source: [what the boot stub does](../firmware/boot-and-sections.md#boot-stub).
</details>

## 3. The boot stub

The boot stub copies everything that every later step depends on from flash into RAM, then starts the operating
system. It runs four steps.

1. **Debug serial port set-up**, by writing hardware registers.
2. **The copy.** Six blocks go from flash to RAM:
   - the **always-ready code**, 642 KB, which holds the operating system, the section loader, the interrupt handlers
     and the start-up stages
   - four blocks of **initialised data** (global variables with starting values), about 230 KB in total
   - one small 6 KB block
3. Two more initialisation steps, whose purpose isn't known yet.
4. **Start the operating system**, by jumping into the code just copied.

From here on the CPU runs from RAM. Everything outside the always-ready code is still only in flash.

The stub prints a short trace mark at the start and end of each step, which is how we can follow it. Each mark is
two letters naming the step plus S (start) or E (end): RCS/RCE, F0S/F0E, GIS/GIE, DSS/DSE, and OIS (the jump to the OS
has no end mark). Olympus doesn't spell out the abbreviations. We matched steps to marks by what the code between them
does: F0 is the copy, and OI is the operating system start. RC, GI and DS are not known yet, so the steps above are
described by what their code touches, not by their names.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| boot stub | 0x600210f9 | [code] |
| trace print | 0x60023bbc | [code] |
| step 1, debug serial port set-up (marks RCS/RCE) | 0x600213a9; registers 0x8ff0005c, 0x988001xx, 0x987000xx | [code] (corrected 2026-11-23: it sets up the debug UART, see os-and-framework) |
| step 2, the copy (marks F0S/F0E) | copy routine 0x60022180 | [code] |
| always-ready code | flash 0x4078f000 → RAM 0xa0030000 (VMA 0x60030000-0x600d0800); length immediate at 0x600211af | [code] |
| initialised data | 0x409af000 → 0xa1e8b540 (0x32d10), 0x409e7000 → 0xa1ec3540 (0x48c4), 0x409ef000 → 0xa1ecb540 (4), 0x409f3000 → 0xa1ecf540 (0x2d2c) | [code]; "initialised data" [inferred] |
| small block | 0x41be2000 → 0xa1483000 (0x1800) | [code] |
| step 3 (marks GIS/GIE, DSS/DSE) | 0x6006783d, 0x600547de | [code]; purpose [open] |
| step 4, OS start (mark OIS) | `jmp` 0x6003009c → 0x60032696 | [code]; "OS start" [inferred] |

*The boot stub's steps, the blocks it copies, and the trace marks of each step.*

Source: [what the boot stub does](../firmware/boot-and-sections.md#boot-stub).
</details>

## 4. The operating system and the first tasks

The main program runs **μITRON**, a real-time operating system, with Olympus's own layer on top
([OS and framework](../firmware/os-and-framework.md)). Start-up is done in numbered stages. Each prints numbered trace tags as it goes (`0_1`, `0_3`, ... for stage 0,
`1_1`, `1_2`, ... for stage 1), which is how they can be told apart.

**Stage 0** initialises the drivers and debug support, then starts the first tasks. Their names say what they are
for.

- **PER_WDT**, the watchdog keeper. The watchdog itself lives in a small always-on part of the main chip (the [power block](../hardware/power-block.md)) and resets the camera if it
  isn't "kicked" regularly. Boot sets its timeout to 10 (unit not confirmed) and PER_WDT kicks it every 3 seconds.
- **PER_PCONT**, power control.
- **BCHK_MAIN**, battery check.
- **PER_IN**, the buttons and dials.

**Stage 1** logs USTART_L, USTART_L1 and USTART_L2 around three task starts and waits for section 1 to be ready.
The [section loaders](../firmware/boot-and-sections.md#section-loader-tasks) are USRSTART_LOAD_1 and USRSTART_LOAD_2.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| stage 0 | 0x60045103 (tags `0_1` ... `0_v`) | [code] |
| task start call | `OlyTaStCpu` 0x6005185f | [code] |
| watchdog set-up and task | 0x600741b2; PER_WDT task id 25, entry 0x600741c0, kick every 3 s; timeout set to 10 | [code] |
| watchdog hardware | always-on power block (not a sub-CPU, 2026-11-23), 0x98e0008c via 0x600226e1 | [code] |
| stage 1 | 0x60045841 (tags `1_1` ... `1_8`); waits with 0x60045eb3(1) | [code] |
| task starts near the USTART_L names | ids at 0x60040b68, 0x60041132, 0x60041294 | [inferred] |

*Start-up stages 0 and 1, and the watchdog.*

Sources: [start-up stages 0 and 1](../firmware/boot-and-sections.md#start-up-stages-0-and-1),
[recovery](../firmware/recovery.md#what-checks-what-at-power-on).
</details>

## 5. Background section loading

The rest of the main program is ten sections, loaded from flash in number order by two loader tasks, one on CPU1 and one
on CPU2 ([CPU1 and CPU2](../hardware/cpu1-cpu2.md#start-up)). CPU1 reads sections 1 and 7, waiting for CPU2 to finish
section 6 before reading 7. CPU2 reads the other eight sections.

The loaded bit records the copy. The waiter sets the [ready bit](../firmware/boot-and-sections.md#ready-bits)
after memory and cache set-up and section initialisation. Code that needs the section waits for that second bit.

The hardware access monitor covers sections still awaiting finalisation, even if already copied.
After the last section, the monitor's driver loads a permanent guard table for the address
ranges that hold no memory or device. The monitor is one more reason never to use a later section before it is ready.

Each section ends in a stretch of unused space, filled with `0xff` bytes, up to the next one. That slack is where our own code goes:
raising a section's end value in the loader table makes the loader copy our code along with the section.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| loader | `boot_ram_section_loader` 0x60045e2e; table 0x600272a4; end switch 0x60045dc5 | [code] |
| loader task | entry 0x60045513 (tags `M_0`, `M_e`, `M_*`) | [code] |
| ready / loaded bits | 0xa26565c0 / 0xa26565c4; section n is bit n-1 | [code] |
| wait for a section / test it | 0x60045eb3(n) / 0x60045d92(n) | [code] |
| access monitor | 0x99700040.., driver 0x60065a6a, built at 0x60045f0c..0x60045f40, permanent table loaded via 0x60065f63 | [code] |
| earlier reading of the order | 1, 7, 2, 3, 4, 5, 6, 8, 9, 10 | [correction in History](../firmware/boot-and-sections.md#history) |
| section ranges | [table on the reference page](../firmware/boot-and-sections.md#the-ten-sections) | [code] |

*The section loader, its ready bits and the access monitor.*

Source: [sections load in the background](../firmware/boot-and-sections.md#sections-load-in-the-background).
</details>

## 6. Stages 2 to 5

Code in section 1 continues the start-up in stages 2 to 5. Each stage waits for the sections it needs and then starts
the tasks whose code lives there.

1. When section 2 is ready, it starts the flash (strobe) sequencer (STB_SEQ), exposure (TAKE_EXPOSE), the image-engine
    tasks (DSP0 and DSP1), movie recording and the display output. See
    [flash metering](../firmware/exposure.md#flash-metering-is-separate) for why STB_SEQ is the flash sequencer.
2. Section 3.
3. When section 4 is ready, it starts focus (FCS), face detection, recording (REC), USB and the image sequencer (ISEQ).
4. Sections 5 and 6.
5. Sections 7 to 10 become ready together at `5_1`.

The "user start" steps (USRSTART2 to USRSTART5) run along the way. The card updater's server task starts in USRSTART5,
after all ten sections are ready, so the main program's updater needs almost the whole boot. The boot-area updater,
described under [Before the main program](#1-before-the-main-program), starts on its own.

How the camera gets from here to the first live-view frame on the screen is not traced yet.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| stage 2 | 0x6019c9b9 (tag `2_1`) | [code] |
| stages 3-5 | 0x6019cdfe (tags `3_4` at 0x6019cf39, `4_1`, `5_1`, `5_4`) | [code] |
| section 4 ready point | trace `3_4`, 0x6019cf48 | [code] |
| card updater server | FIRMUP_SRV id 18, entry 0x60c3a638, started in USRSTART5 (0x6019de8a) | [code] |
| card updater client | FIRMUP_CLI id 88, entry 0x60c3a1b3 | [code] |

*Stages 2 to 5 and the card updater tasks.*

Sources: [boot order](../firmware/boot-and-sections.md#boot-order-and-why-hooks-need-a-guard),
[card updater](../firmware/recovery.md#the-main-program-updater).
</details>

## 7. Failures

**Racing the loader.** A patch that sits in an early section and jumps into code in a later section can run before that
code is in RAM. On our Live ND builds this gave intermittent "dead at power-on" and "live view, then reset" failures. We
have not seen stock code do this. The fix is a **boot guard**: a few instructions in the always-ready code that test the
target section's ready bit and fall back to the original instructions if it isn't set. With guards, ten out of ten boots
succeeded.

A [menu getter](../firmware/settings-and-menus.md#adding-a-row-to-a-top-level-tab) worked in om-emu, which
doesn't model the access monitor. On our E-M5 III running test firmware based on 1.7, the getter and an option
hash jumped from section 2 into section 7 too early. The camera [boot-looped](../firmware/boot-and-sections.md#loaded-is-not-usable)
and the card updater recovered it. We don't know exactly what the monitor traps.

**Resets and hangs.** A bad address or illegal instruction can lead to a non-maskable interrupt (NMI).
The NMI handlers save registers and print a message. Like "COMMON Reboot", they set the watchdog to one second
and spin. The camera resets about a second later. Whether the saved data [survives the reset](../firmware/recovery.md#open-questions)
is unresolved. A fault that recurs on every start produces a boot loop. A stalled task can instead leave the
camera frozen while PER_WDT keeps kicking the watchdog. One Live ND test build needed a battery pull.

**Writing into the program.** Other projects found that storing into the loaded program's own memory restarted the
E-P7 and OM-5 II, and kept restarting them if the change was saved as a setting. We keep state out of the program
image.

**Recovery and the boot.** The main program's own card updater starts late, so it can't rescue a build that fails before
then. Holding OK at power-on can run a second updater in the boot-area loader instead, which needs no main program as
long as the boot area is intact. Stage 1 must see bit 9 clear, and stage 2 must
[find and read the file](../firmware/recovery.md#stage-2-exits). We still keep the boot path stock and run a pre-flash check suite
on every build ([recovery](../firmware/recovery.md)).

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| guard test | 0x60045d92(n), guards in 0x600d06a4-0x600d0800 | [code]; 10/10 boots [camera] |
| deliberate reboot | "COMMON Reboot" 0x6005849f; NMI handlers → 0x60069f5a | [code] |
| writes outside data windows reset the camera | flash guard 0x600c4680 | [code] |
| stores into the program image (other bodies) | E-P7, OM-5 II | [camera] (their reports) |

*Boot guards, deliberate resets and the flash guard.*

Sources: [boot and sections](../firmware/boot-and-sections.md#boot-order-and-why-hooks-need-a-guard),
[recovery](../firmware/recovery.md), Atlas-linked projects.
</details>

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-P7, E-M10 IV and TG-7. Mostly the same on the E-PL7 and E-P5. The E-PL7 has no section loading and no USTART_L loader tasks. [All cameras](../bodies/cameras.md).*

Each step checked against the firmware of other bodies. Nothing is assumed. "Not checked" means we don't know. The
last column holds what other projects (linked from the OM Firmware Atlas) report for their bodies, which we have not
re-checked ourselves.

| step | E-M5 III 1.7 | OM-5 1.2 | E-M1 III 1.6 | OM-5 II 1.1 | OM-1 | PEN-F | other projects |
|---|---|---|---|---|---|---|---|
| main program at VMA 0x60021020 | yes | **confirmed** | **confirmed** | **confirmed** | **different** entry: header address 0x50000000, jumps to 0x600210c5 | **confirmed** (same base) | — |
| boot stub copies always-ready code | yes | not checked | not checked | not checked | not checked | not checked | — |
| ten background sections + ready bits | yes | not checked | not checked | **confirmed**: same access-monitor step in the loader | not checked | not checked | OM-3: section 6 end word 0x60045e9c raised and run on camera |
| watchdog reset in the NMI handlers | yes | not checked | not checked | not checked | not checked | not checked | E-P7: same NMI → 1 s watchdog pattern |
| card updater inside the main program | yes (FIRMUP_CLI) | not checked | not checked | not checked | not checked | reported (FIRMUP_CLI) | E-P7: same task design |

*Each boot step on other bodies, from their firmware files and from other projects' reports.*

Sources: [boot and sections](../firmware/boot-and-sections.md), Atlas-linked projects,
oly_fw_analysis notes.

## Further reading

- [Boot and section loading](../firmware/boot-and-sections.md), the detailed reference for this guide.
- [Recovery](../firmware/recovery.md), what can go wrong and how to get back.
- [CPU1 and CPU2](../hardware/cpu1-cpu2.md), the two cores that load the sections.
- [Operating system and framework](../firmware/os-and-framework.md), the operating system the boot starts.
