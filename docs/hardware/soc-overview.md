# Chip overview

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

The E-M5 III is built around a system on a chip (SoC) that Olympus calls TruePic VIII. In the firmware’s
device tree it appears as `panasonic,dc13`.[^inf1][^fw2]

It contains three MN103 control cores, an ARM Cortex-A9 running Linux, a programmable image engine, a vector
GPU and dedicated hardware for tasks ranging from sensor input to JPEG compression and display.[^fw1][^fw-gpu]

We found [much the same architecture](#the-dc13-chip) in the E-M1 III and OM-5, despite both cameras
carrying the newer TruePic IX name.[^fw2][^inf2] The [E-M1X](#e-m1-ii-and-e-m1x-the-same-chip-one-or-two-of-them)
firmware points to two dc13 chips. The second handles subject detection and Handheld High Res Shot.[^fw4][^inf4]

## Summary

| Part of the E-M5 III | Work it does |
|---|---|
| [Three MN103 control cores](#multicore) | Run the menus, respond to buttons, control shooting and divide up the work of recording pictures and movies.[^fw9][^inf-tasks] |
| [ARM Cortex-A9](arm-coprocessor.md) | Runs Linux and handles Wi-Fi and Bluetooth.[^fw1] |
| [Fixed image pipe](../firmware/still-develop.md#two-engines) | Develops a normal still photograph.[^fw-pipe] |
| [Image engine](image-engine.md) | Runs short programs called jobs, for example to align and merge pictures for focus stacking.[^fw1] |
| [Vector graphics processor](c3d-gpu.md) | Draws Color Creator, Art Filter selection, Part Color and the scene screens, from paths, colours and stored pictures.[^fw-gpu2] |
| [On-screen display (OSD) engine](graphics-pipeline.md#osd-drawing-engine) | Draws the menus, text and icons.[^fw-gpu] |
| [Display controller](display.md) | Combines the picture and the graphics for the rear screen, viewfinder or HDMI output.[^fw-gpu] |
| [Memory controller](#memory) | Gives the processors access to about 1 GB of working memory.[^fw-ram][^inf5] |

*The parts of the E-M5 III's main chip and their jobs.*

[Camera comparison](#camera-comparison) · [E-M1X](#e-m1-ii-and-e-m1x-the-same-chip-one-or-two-of-them) · [Address reference](#address-reference)

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7 and 10 other cameras. [All cameras](../bodies/cameras.md).*

## TruePic and the chip's parts

TruePic names the whole chip. The programmable image engine, sometimes called the DSP, is just one
part of it.[^inf1][^fw1]

### Image processing and graphics

On the E-M5 III the [image pipe](../firmware/still-develop.md#two-engines) develops a normal photograph
without calling on the programmable image engine. In [focus stacking](image-engine.md#the-focus-stack-pipeline)
the camera develops each frame first. The control cores then give the image engine a series of jobs to
align the frames and combine the sharp parts into one picture.[^fw-pipe][^fw-stack]

For the Color Creator wheel, the `c3d` tasks use OpenVG to send drawing commands to the vector GPU,
a SMAPH-F designed by Digital Media Professionals (DMP). The finished wheel goes into one of two buffers.
The display controller puts it on the second image plane, above live view on the first. The OSD engine
draws the labels on separate layers above both.[^fw-gpu][^emu-gpu] See
[Using the vector GPU](../guides/vector-gpu.md) for the exchange of messages.

<a id="several-mn103-cores"></a>

## Multicore

The three Panasonic [MN103 cores](mn103-cpu.md) are all the AM33-2 variant. They run the same main program
(block0), each with its own copy of the μITRON operating system and its own list of tasks. At start-up CPU1
and CPU2 load the sections of block0 from flash while CPU0 carries on booting.[^fw9]

The [CPU1 and CPU2 task tables](cpu1-cpu2.md#task-tables) contain 73 and 29 tasks respectively. Their names and the
code around them give us this division of work.[^fw9][^inf-tasks]

| Core | Main tasks on the E-M5 III |
|---|---|
| CPU0 | Buttons, menus, settings, shooting sequence, autofocus control, lens and stabiliser links, main still-record pipeline |
| CPU1 | Image-engine workers DSP0 and DSP1, part of the autofocus processing, c3d and EGL graphics, ARM power, the camera side of Wi-Fi, Bluetooth LE and PTP-IP, movie file writer and Avfw encoder threads |
| CPU2 | Movie recorder, still-record helpers, motion and scene detection, audio |

*Roles of the three MN103 cores, inferred from the firmware.[^fw9][^inf-tasks]*

Some names we first took for tasks, including `MOV_ENC_*_CPU1` and `IMGPRO_MDL_CPUn`, belong to other
kernel objects.[^fw9]

The firmware names the cores in tables such as `sys_callrequest_info[CPUx]`. Our hook code checks that the
[core number register](#cores) reads 0 when a function needs to run on CPU0.[^fw7]

### Communication between cores

When CPU0 asks CPU1 to run an image-engine job, it puts a function and its argument in a shared queue and
signals CPU1 with an interrupt. CPU1's interrupt handler takes the call from the queue. Its DSP workers
submit jobs to the engine.[^fw8][^fw9] [Core communication](../guides/cores.md) follows a call between cores.

The ARM exchanges messages with the control cores through a hardware mailbox Panasonic calls
[ISC](isc-link.md) (Inter System Communication). Most ARM programs send their messages to `cpu=1`. The Handheld High Res Shot helper
`hhhr` returns its results to `cpu=0`.[^fw7]

The mechanisms below come from a static reading of the E-M5 III 1.7 firmware.[^fw8] The functions, tables
and registers are in the [Address reference](#cores).

**Lock bits.** There are 64 one-bit locks in 8 bytes spaced 8 apart in the lock area. Lock n is bit `n & 7` of byte
`8 × ((n >> 3) & 7)` from the start of the area.[^fw8]

- A core takes a lock with `bset`, which sets the bit and reports whether it was already set. It drops the lock with
  `bclr`.[^fw8]
- There are try and release primitives. A lock manager takes d0 = id and d1 = mode (0 try once, 255 spin, logging
  after 8 M tries), with its own release. The id's low 16 bits are the lock number.[^fw8]
- The kernel spins on bits 1 and 2 of byte 0. One routine takes lock 37 (bit 5 of the fifth byte) with interrupts
  masked. The ISC code has its own copy of the lock code, also with interrupts masked.[^fw8]
- That `bset` is atomic across cores is inferred, because the design depends on it.[^inf8]

**Doorbell interrupts.** Each core has a register block. Writing a bit to `+0x08` raises that core's inter-core
interrupt. Its handler reads `+0x08` and acknowledges each bit by writing it to `+0x0c`.[^fw8]

- In CPU0's handler, bit 0 sets event flag u16 with `iset_flg`, and bits 1 and 2 hand messages on.[^fw8] Bit 0 wakes
  the remote-kernel-call server CPUCONN, bit 1 is the reply and bit 2 serves the inter-core message slots.[^fw9] See
  also: [CPU1 and CPU2](cpu1-cpu2.md#how-they-talk-to-cpu0).
- Bits 3, 4 and 5 are a cross-core call from CPU0, CPU1 and CPU2. Each has its own drain routine.[^fw8]
- Each kernel has a config block. There are three, `0x18c` apart, and a field at `+0x13c` of each points to a routine
  that writes 1 to another core's `+0x10`.[^fw8] That this is the kernel's "re-check your ready tasks" kick is
  inferred.[^inf8]
- `+0x00` takes a fault request, see [HHHR](../features/hhhr.md).[^fw8]
- Unexpected interrupts print `!!Dummy IRQ from CPUn`.[^fw8]

**Cross-core calls (`sys_callrequest`).** One function runs a function on another core. It takes d0 = target core,
a0 = function and a1 = argument.[^fw8]

- A 3 × 3 descriptor table has 48 bytes per target and 16 per sender. Each entry holds a write-index byte, a read-index
  byte, a queue base and a doorbell bit. It gives one 32-entry ring of {function, argument} per sender → target pair,
  in uncached RAM.[^fw8][^fix2]
- The caller masks interrupts and checks for a full ring. A full ring logs an error and returns −1. Otherwise the
  caller stores the entry and advances the write index.[^fw8]
- It then reads the shared block, probably to make sure the writes have landed.[^inf8] Finally it writes its bit
  (`0x08`, `0x10` or `0x20`) to the target's `+0x08`, through a table of the three doorbell addresses.[^fw8]
- The target's handler calls `function(argument)` for each entry, in interrupt context.[^fw8]
- The system shell command `syscall` prints the nine rings.[^fw8]
- Tasks `CPUCALL_CPU1/2` and `CPUCONN_CPU1/2` exist. CPUCONN serves remote kernel calls, and CPUCALL runs task-level
  cross-core calls.[^fw9] See also: [CPU1 and CPU2](cpu1-cpu2.md#how-they-talk-to-cpu0).

**Shared kernel data.** All three kernels keep their objects in memory every core can reach. A kernel call on an object
of another core (id = `core << 12 | index`) indexes that core's kernel pointer in the shared block directly, under the
kernel lock. `set_flg` is an example.[^fw8]

## Memory

The E-M5 III's [memory controller](memory-and-storage.md#dram-controller-emc) drives two 16-bit channels.
Stage 1 of the boot code writes the same four settings to the controller and its physical interface (PHY).
The values fit the [DDR3 mode registers](memory-and-storage.md#dram-type), with DDR3-1600 timings. The
firmware names the clocks for the controller (`CLKEMC`) and interface (`CLKDFI`).[^fw-ram][^inf-ram]

The boot code uses fixed settings and never asks how much memory is fitted. We can estimate the capacity
from the space set aside for pictures. The [image buffer map](memory-map.md#how-much-memory-each-camera-has)
extends from `0xa3f25540` to `0xdf02e000`, nearly the whole 1 GB uncached window. That suggests about 1 GB
of external DRAM.[^fw-ram][^fw-map][^inf5] We can't tell from the code whether the memory is in a separate
package or stacked on the main chip, or whether it uses the lower voltage of DDR3L.[^inf-ram]

The OM-5 and OM-5 II also appear to have about 1 GB. The E-M1 III uses a layout consistent with about
2 GB, so the dc13 controller likely supports that capacity. For a RAM upgrade
the E-M1 III firmware would be a useful reference. Both the controller settings and the buffer layout
would have to change.[^fw-map][^inf5]

### OM-1 and OM-1 II memory

The OM-1 and OM-1 II have counters for four memory channels. Their buffer maps suggest about 2 GB of
DRAM. The OM-3 1.1 firmware has the same counters and buffer-pool end address as the OM-1 II,
which suggests a similar controller and capacity.[^fw5][^fw6][^inf6]

The `busmes` debug command in block0 reports `max_latency_ch0` to `ch3` and `sum_latency_ch0` to `ch3`.
It groups the refresh, ZQ calibration and other counters in pairs of channels (`refl`, `refh`, `ddc`, `zqcal`
and the same names with `_ch23`). It prints average bandwidth as `<<average:%5.2f(GByte/sec)>>`. Both
the OM-1 and OM-1 II have these strings. We found none of them in the E-M5 III, OM-5, OM-5 II or E-M1 III block0.[^fw5]

Per-channel ZQ calibration, low and high refresh counters, masked-write loss (`lossmw`) and the channel
pairs fit LPDDR4 or LPDDR4X. Each die would have two 16-bit channels, giving 64 bits across four channels.
Four 32-bit channels would give 128 bits, unusual for a camera SoC.[^inf6] We found no `lpddr`, `ddr4` or
`ddr5` string in any block, the A53 kernel or the root file system.[^fw5]

The OM-1's static image buffer map covers roughly 1.5 GB across the [main pool](#other-bodies) and buffers
below `0xa0000000`.[^fw-map] The update file gives no installed size. As on the E-M5 III, the early boot
code that sets the timings and trains the memory interface sits outside the update file. A board photograph
showing the chip markings could settle the type, capacity and bus width.[^inf6]

## Other processors on the board

The main chip is not the only processor in the camera. The stabiliser, the radio module and, on some bodies, the
power system have processors of their own.

- **Power sub-CPU** (battery, charger, power). The OM-1 and OM-1 II ship its firmware as block 5 of the update file
  (type `0x107`, strings `Scpu` and PBH). The E-M1 III also has a block 5 at the same address. The E-M5 III has no
  block 5.[^fw2] The E-M5 III and OM-5 have no power microcontroller at all. Clock, wake, power-off and watchdog live in
  an always-on block of the main chip, which all four bodies share.[^fw10][^inf9] See also:
  [power block](power-block.md).
- **Wi-Fi and Bluetooth module.** Cypress CYW43455 on the E-M5 III, OM-5, E-M1 III and OM-1. CYW43439 on the
  OM-5 II.[^fw2]
- **Image stabiliser (IS) controller.** The sensor-shift stabiliser has its own IS sub-CPU on a serial link, driven by a
  part of the main program called the "bc" module.[^fw11] See also: [stabiliser](stabiliser.md).

## Camera comparison

TruePic is the name for the whole SoC. Its parts change at different times.[^inf1] The E-M5 III and OM-5
carry different TruePic names but share a vector GPU. The OM-1 keeps the MN103 instruction set and adds a
fourth control core.[^fw-gpu][^fw1]

<a id="staying-with-the-mn103"></a>

One possible reason for keeping the MN103 is the amount of software that runs on it. The main program
has more than 100,000 functions, and the operating system and compiler family go back more than a decade.
Adding dedicated hardware for image processing, JPEG compression and deep learning may have cost less
than moving that software to ARM. We don't know how Olympus made the decision.[^inf7]

| Part | E-M5 III, OM-5, OM-5 II, E-M1 III (dc13) | OM-1, OM-1 II, OM-3 (TruePic X) |
|---|---|---|
| Control CPUs | Three MN103 / AM33-2 cores, CPU0 to CPU2 | Four MN103 cores, CPU0 to CPU3, same instruction set and tools[^fw1][^fw6] |
| ARM co-processor | 32-bit Cortex-A9, Linux 4.4 (5.10 on the OM-5 II) | Two 64-bit Cortex-A53 cores visible to Linux, ARM Trusted Firmware (ATF), Linux 4.14[^fw1][^fw6][^fw-arm] |
| Vector GPU | DMP SMAPH-F | K3000 on the OM-1 and OM-1 II. The OM-3 core is unconfirmed.[^fw-gpu] |
| Image engine | Same generation across all four | New generation. No job programs match the dc13 group.[^fw1][^fw6] |
| Deep learning | No dedicated DML block | CPU3 drives the DML accelerator.[^fw1][^fw6] |
| Tracking | Motion and colour search units, phase depth in software, no dedicated TRC or PDT | CPU3 drives dedicated `TRC` and `PDT` units on the OM-1 and OM-1 II. The OM-5 II program never accesses their registers.[^fw12] |
| Clock names in the firmware | 38 entries on the E-M5 III | 94 entries on the OM-1, including `CLKGPU`, `CLKDSP`, `CLKDML`, `CLKDETA/B`, `CLKIMGA-G` and PCIe clocks.[^fw1] |

*Components identified in the firmware. The clock counts come from the E-M5 III and OM-1 dumps only.*

The clock names for detection (`CLKDETA/B`) and seven image clocks (`CLKIMGA-G`) are clues to the design.
A clock list alone can't tell us how many image pipelines there are. The E-M5 III's GPU is a useful
example. Its driver identifies the core even though the clock dump has no entry called `CLKGPU`.[^fw1][^fw-gpu]

Task names need the same care. The OM-5, OM-5 II and E-M1 III have CPU2 tasks for subject detection
(`MDET_DL_*_CPU2`) but no network executor or weights. No shipped feature uses
those tasks. The E-M5 III has no `MDET_DL` code. On the OM-1, CPU3 works with the DML block and five sets
of weights of about 9.3 MB each.[^fix1][^fw1] See [Face and subject AF options](../features/af-detect.md)
and the [OM-3 comparison](../bodies/comparison.md#om-3-11).

## The dc13 chip

Linux describes the hardware in a device tree (DTB). On the E-M5 III, E-M1 III and OM-5 it names the
chip `panasonic,dc13`. The E-M5 III and OM-5 device trees are identical. The OM-5 II uses `ntcj,dc13`,
while the OM-1 uses `ntcj,nep1`.[^fw2][^fw-arm] The `ntcj` prefix probably stands for Nuvoton Technology Japan,
which took over Panasonic's chip business. That could account for the OM-5 II's change of prefix.[^inf2]

Olympus sold the E-M5 III as TruePic VIII and the OM-5 and E-M1 III as TruePic IX. We compared the
E-M5 III 1.7 and OM-5 1.2 firmware in more detail.[^fw2]

- Of 3,777 peripheral register addresses in matched functions, 3,770 (99.8%) were the same.[^fw2]
- In the first two image-processor resource blocks, all but 26 of about 27,000 non-blank 512-byte chunks
  from the E-M5 III also occur in the OM-5.[^fw2]
- Our E-M5 III ran two of the OM-5's [Live ND](../features/live-nd.md) image-engine programs unchanged.
  Job 11 merges the frames for a photograph and job 12 builds the live-view preview.[^cam1]

The results support a common chip family. We can't tell whether the two cameras use the same die or
different revisions. Moving MN103 control code between them poses a separate problem. Even when the
instructions are the same, the addresses a routine needs can change between firmware versions.[^inf2]

The OM-5 1.2, E-M1 III 1.6 and OM-5 II 1.1 have the same [doorbell registers](#cores) as the E-M5 III.
The table of register addresses sits in a different place in each program. The OM-1 1.9 uses a different map
for its four cores. We found neither the same doorbell addresses nor the lock area there. The PEN-F 3.1 has
the lock-area loads but no matching doorbell table.[^fw8]

## E-M1 II and E-M1X: the same chip, one or two of them

The firmware suggests that the E-M1 II uses one dc13 and the E-M1X uses two. The second chip has
its own control program as well as its own image engine.[^fw4][^inf4]

- **Chip family.** A separate comparison of names in block0 found all 78 E-M5 III clock names in both bodies,
  including the Cortex-A9 clocks. The OM-5 shared 77 and the PEN-F shared 4.[^fw4] This puts the E-M1 II's
  2016 TruePic VIII in the dc13 family.[^inf4] We don't know how this list was selected relative to
  the 38-entry E-M5 III [clock dump](#camera-comparison).
- **E-M1 II leaves the ARM unused.** It has the A9 clocks but no ARM Linux, no device tree and no Cortex-A9 image. Its
  Wi-Fi is a BCM43362 driven by the MN103, as on the PEN-F.[^fw4]
- **E-M1X has two chips.** Block7 (type `0x111`, 4 MB) is a full MN103 program for the second chip. It greets with
  "Hello DC13's Slave System" and has CPU0-CPU2 and its own `iseq` and image-processing code. Block0 powers it on and
  loads it (`sys_sasic_slave_on_*`, `load arm itron slave`). That would give the E-M1X six MN103 cores, two image engines and
  two A9s.[^inf4] Its device tree is `panasonic,dc13`, a different build from the E-M5 III's.[^fw4]
  The second chip also runs Handheld High Res Shot (`imgpro_mdl_handheld_hr_*`).[^fw4]

### E-M1X subject detection: the second chip's job bank and network

The first chip supplies live-view pictures and receives a list of subjects. We can follow the
[exchange between chips](../features/subject-detection.md#e-m1x) in the firmware. Block0 names
`MDET_DL_SND_IMG`, `MDET_DL_RCV_SBJCT`, `deep_learning_sasic` and `RS_USE_SLAVE_SUBJECT`.
The second chip's program in block7 has `DL_START`, `DL_END`, `DSP:%d_DL_CB` and `GET_DL_DTCT_RES`.[^fw4]
Its [load address and program base](#other-bodies) differ. The evidence points to the second chip's
CPUs directing its image engine to run the network.[^inf4]

Block0 has a debug command called "load learning data". Block5 (type `0x10f`, about 6.6 MB of data,
entropy about 5.2) holds both the network weights and the programs for the second image engine.[^fw4]

- **Block5 is the second chip's job bank.** It starts with the same 16-byte table rows as a block2 bank and holds 10
  entries. Entry 3 is the memcpy job, byte-identical to job 8 of every TruePic IX body. Entries 5 and 6 are the E-M1X's
  own handheld high res jobs 14 and 15. Entries 7 and 8 are its own versions of jobs 16 and 17. Entry 4 (432 KB) is a
  new job program, the network job. Entries 0, 1, 2 and 9 are four data blocks of 1,397,760 bytes each.[^fw4]
- **The four data blocks are the network weights.** They are not job code. They read as little-endian 16-bit values,
  about 0.7 million per block, and no two blocks share a line. The firmware loads all four back to back into the second
  chip's memory at start-up (trace name "load learning data").[^fw4] One block per subject type is the likely reading,
  since the E-M1X detects motor sports, aircraft, trains and birds.[^inf4]
- **The network job uses the TruePic IX program format.** It has 6,759 instructions in the 320-bit format, with the
  same start sequence as every TruePic IX job. 98% of its instructions use only field values that the 93 known
  E-M5 III, OM-5, OM-5 II, E-M1 III and E-M1X jobs also use. The rest use a few values seen nowhere else, among them
  one control operation (69) found only in this job.[^fw4]
  The E-M1X and E-M5 III use the dc13 family, and jobs 0–10 on the E-M1X main chip match the E-M5 III's
  byte for byte. That suggests the same engine revision.[^inf4]
- **The second chip drives the engine the same way.** Its engine driver uses the E-M5 III's engine registers, the
  parameter window plus slot and the program register. The network job's setter copies defaults from the end of the
  job program, writes 12 parameter words and starts the program, like the E-M5 III setters.[^fw4]
- **How the two chips work together.** The main chip sends each image over the chip-to-chip link (trace names
  `CCI:%d_WRITE`, `SEND_IMG`). The second chip queues it in one of two image queues, runs the network job, and decodes
  the result into boxes with a position, size and trust score (`us_isp_sort_x/y/size_w/size_h/trust`). Commands and
  results go back over a serial (UART) line (`UART_SEND_SBJ_COMP`).[^fw4]

On our E-M5 III using XF2 test firmware, the [E-M1X 2.4 detection job](../features/subject-detection-older-bodies.md#benchmark)
usually took 57–65 ms per 480 × 480 picture. In a separate test we ran it six times on a synthetic
picture with live view on. Those passes took 57–82 ms each. The live-view picture address changed
20 times in 427 ms, about 47 times a second compared with 55 before and after the test.[^cam-net]
That tells us live view continued. We can't tell how many distinct pictures appeared on the screen
or whether ordinary live view uses the same image engine.[^inf-net]

In a later test we fed the job the camera's own live-view pictures.[^cam-net] We didn't trace which unfamiliar
instructions it executed or test sharing the engine during still capture. The E-M1X's own rate remains unknown.

## Older generations: TruePic VII and VI

The E-M5 II 4.1, PEN-F 3.1 and E-M5 (Mark I) 2.3 firmware give the comparison below.[^fw3][^inf3]

| | E-M5 III (VIII) | E-M5 II, PEN-F (VII) | E-M5 (Mark I) (VI) |
|---|---|---|---|
| control CPU | MN103 / AM33-2, CPU0-2 | same family, CPU0-2 | MN103 family, CPU0-1 named |
| peripheral register constants shared with the E-M5 III | (OM-5: 94%) | 21-22% (E-M5 II vs PEN-F: 98%) | 5% |
| image engine | 320-bit microcode jobs | same program format, older job set | no programs of that format |
| ARM co-processor | Cortex-A9, Linux | none | none |
| Wi-Fi | CYW43455 via the ARM | BCM43362 driven by the MN103 over SDIO | none |
| GPU | DMP, OpenVG | DMP, OpenVG | a GPU, no OpenVG |

*Three chip generations. Measured in each body's firmware. The chip reading is inferred.*

The E-M5 II and PEN-F appear to share a chip family, distinct from both the E-M5 III and the original E-M5.[^inf3]
All three generations put peripherals in the same [address regions](#address-reference), but most registers
have moved within them.[^fw3]

See also: [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Open questions

- How often does the E-M1X itself run [subject detection](../features/subject-detection.md#e-m1x), and how long
  does each pass take on its second chip?
- Which of the unfamiliar instructions did the E-M5 III execute, and how does it handle them?
- How much time would the E-M5 III's image engine have for detection during still capture?
- What type, capacity and bus width do the OM-1 memory chips have?
- Is the E-M5 III's memory in a separate package or stacked on the SoC?

## Further reading

- [Core communication](../guides/cores.md) explains locks, doorbells and cross-core calls between the
  control processors.
- [MN103 primer](../guides/mn103-primer.md) introduces the control processors' instruction set.
- [ARM co-processor](arm-coprocessor.md), [Image engine](image-engine.md) and [Memory map](memory-map.md) cover each
  part in more depth.

## Address reference

E-M5 III 1.7 block0 addresses (base `0x60021020`) unless a body is named. The chip table lists the four
peripheral register regions, the image engine's parameter window and the Synopsys DWC3 USB controller.[^fw2]

### Chip

| item | address |
|---|---|
| peripheral register regions | `0x98xxxxxx`, `0x9axxxxxx`, `0x9cxxxxxx`, `0x8ff0xxxx` |
| peripheral regions shared with the TruePic VII and VI chips | `0x98` to `0x9f` and `0x8ff0` (top address bits) |
| image engine parameter window | `0x9d000000` |
| image engine program register | `0x9d200010` |
| USB controller (Synopsys DWC3) | `0x98f0c000` |
| always-on power block | `0x98e00000` |
| power microcontroller firmware, block 5 header address (OM-1, OM-1 II, E-M1 III) | `0x08000000` |

*Chip-wide addresses.*

### Other bodies

| item | address |
|---|---|
| E-M1X block7 load address (header) | `0x90000000` |
| E-M1X second chip's program base | `0x60000000` |
| OM-1 1.9 `busmes` strings | `0x600925fc` to `0x60092900` |
| OM-1 main buffer pool | `0xb8000000` to `0xff124000` |
| OM-3 1.1 and OM-1 II buffer-pool end constant | `0xff124000` |

*Addresses in other bodies.*

### Cores

| item | address |
|---|---|
| core number register | `0x8050` |
| lock area | `0x8fe00000` (lock n: bit `n & 7` of byte `0x8fe00000 + 8 × ((n >> 3) & 7)`) |
| lock try, release | `0x600587d6`, `0x600587e0` |
| lock manager, release | `0x600587e6`, `0x6005892d` |
| kernel spin on byte 0 bits 1 and 2 | `0x6003870f`, `0x6003871c`, via `0x600368fa`, `0x60031ade`, `0x60031b67` |
| lock 37 (bit 5 of `0x8fe00020`), interrupts masked | `0x600587b3` |
| ISC copy of the lock code | `0x61206b6d` |
| doorbell register blocks CPU0, CPU1, CPU2 | `0x99200400`, `0x99300400`, `0x99b00400` |
| CPU0 inter-core handler | `0x60053f11` |
| event flag u16 (bit 0) | `0x60040f00` |
| message hand-on, bits 1 and 2 | `0x60053d23`, `0x60054218` |
| cross-core call drains, from CPU0, CPU1, CPU2 | `0x600573ee`, `0x60057442`, `0x60057496` |
| kernel config blocks | `0x600413ec`, `0x60041578`, `0x60041704` |
| their `+0x13c` pointer fields | `0x60041528`, `0x600416b4`, `0x60041840` |
| "re-check" kick routines for CPU0, CPU1, CPU2 | `0x600300a1`, `0x600300c3`, `0x600300e5` |
| fault request writer (`+0x00`) | `0x60058333` |
| dummy IRQ message | `0x60054fa8` |
| `sys_callrequest` | `0x6005730b` |
| 3 × 3 descriptor table | `0x60077700` |
| call rings (uncached RAM) | `0xa2623fdc` to `0xa26248f2` |
| interrupt mask | `0x60069e11` |
| shared block read before the doorbell | `0x8ff00000` |
| doorbell address table | `0x60077790`: `0x99200408`, `0x99300408`, `0x99b00408` |
| `syscall` shell command | `0x60057a1d` |
| kernel pointers per core | `0x8ff00004 + 4 × core` |
| `set_flg` | `0x60035b26` |
| CPU1 task table (73 tasks) | `0x6003c460` |
| CPU2 task table (29 tasks) | `0x6003d544` |
| doorbell table in OM-5 1.2, E-M1 III 1.6, OM-5 II 1.1 | `0x6007a7b8`, `0x6007d3a4`, `0x6007b0cc` |

*Core communication: locks, doorbells, cross-core calls and kernel data.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware of each body, 2026-11-05.
[^cam1]: Seen on our E-M5 III using test firmware based on the stock 1.7 software, 2026-10-25 to 2026-11-12. See [Live ND](../features/live-nd.md).
[^fw-gpu]: Read in the firmware, 2026-11-21. See [Vector GPU by camera](c3d-gpu.md#other-cameras) and [graphics pipeline](graphics-pipeline.md).
[^fw-gpu2]: Read in the firmware of the E-M5 III, OM-5 and OM-5 II, 2026-12-25. See [Vector GPU](c3d-gpu.md).
[^emu-gpu]: Seen in om-emu, 2026-11-21. See [Color Creator](c3d-gpu.md#running-it-in-om-emu).

[^fw-arm]: Read in the [ARM device trees and kernels](arm-coprocessor.md#om-1-and-om-1-ii-two-cortex-a53-cores), 2026-11-19 and 2026-11-24.
[^fw-ram]: Read in the E-M5 III firmware and stage 1 boot code, 2026-11-25. See [Memory and storage controllers](memory-and-storage.md#dram-type).
[^inf-ram]: Inferred from the boot settings, 2026-11-25.
[^fw-map]: Read in the firmware, 2026-11-03 to 2026-11-05. See the [buffer maps](memory-map.md#how-much-memory-each-camera-has).
[^inf-tasks]: Inferred from task names and nearby code, 2026-11-25. See [CPU1 and CPU2](cpu1-cpu2.md).
[^fw-pipe]: Read in the firmware, 2026-11-30. See [Still develop](../firmware/still-develop.md#two-engines).
[^fw-stack]: Read in the focus-stack handlers, 2026-12-11. See [Image engine](image-engine.md#the-focus-stack-pipeline).
[^inf1]: Inferred from the firmware, 2026-11-05.
[^fw2]: Read in the firmware.
[^inf2]: Inferred.
[^fw3]: Measured in the E-M5 II 4.1, PEN-F 3.1 and E-M5 (Mark I) 2.3 firmware, 2026-11-21.
[^inf3]: Inferred from those measurements, 2026-11-21.
[^fw4]: Read in the E-M1 II and E-M1X firmware from OM's update server, 2026-11-24.
[^inf4]: Inferred, 2026-11-24.
[^cam-net]: Measured on our E-M5 III using XF2 test firmware, 2026-11-24. See the [benchmark](../features/subject-detection-older-bodies.md#benchmark).
[^inf-net]: Inferred from the picture address changes, 2026-11-24. See the [benchmark](../features/subject-detection-older-bodies.md#benchmark).
[^inf5]: Inferred, 2026-11-05.
[^fw5]: Read in the OM-1 1.9 and OM-1 II firmware strings, 2026-11-19.
[^inf6]: Inferred, 2026-11-19.
[^fw6]: Read in the OM-3 1.1 firmware, 2026-11-24.
[^inf7]: Inferred. A guess, not evidence.
[^fw7]: Read in the firmware and in our hook code.
[^fw8]: Read in the E-M5 III 1.7 disassembly, static only, 2026-11-19. Other bodies by byte search the same day.
[^inf8]: Inferred, 2026-11-19.
[^fw9]: Read in the firmware, 2026-11-25.
[^fix1]: Corrected 2026-11-19. Earlier wording said these bodies "run" the network on CPU2.
[^fix2]: The end of the ring area was corrected on 2026-11-25.
[^fw10]: Read in the firmware, 2026-11-23.
[^inf9]: Inferred, 2026-11-23.
[^fw11]: Read in the firmware. Found 2026-11-06.
[^fw12]: Read in the OM-1 1.9, OM-1 II 1.3 and OM-5 II 1.1 firmware, 2026-11-28.

## History

- 2026-11-06: before the "bc" module was found, it was unknown whether the stabiliser had a separate MCU.
- 2026-11-19: earlier wording said the OM-5, OM-5 II and E-M1 III "run" deep-learning detection on CPU2. The code is
  dead there.
- 2026-11-19: the roles of `CPUCALL_CPU1/2` and `CPUCONN_CPU1/2` were open, and only task-name strings told what runs
  where. Both settled 2026-11-25 by the CPU1 and CPU2 task tables.
- 2026-11-23: the E-M5 III was thought to have a power sub-CPU. It has an always-on block of the main chip instead.
- 2026-11-24: the live-view test settled whether the E-M5 III could run the E-M1X network alongside live view.
- 2026-11-25: the end of the cross-core ring area was corrected.

