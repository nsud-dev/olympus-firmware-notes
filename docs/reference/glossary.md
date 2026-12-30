# Glossary

<!-- human page -->
<!-- house style -->

## Key points

- The firmware uses its own internal names, often Japanese-English abbreviations.
- Our notes add shorthand of their own.
- The table below explains both, grouped roughly by topic: hardware, firmware structure, Live ND, other features and
  our build process.

| term | meaning |
|---|---|
| **TruePic VII/VIII/IX/X** | marketing name for the whole image-processor SoC (control CPUs + image engine + more), not one core |
| **dc13** | the SoC's device-tree name (`panasonic,dc13`, later `ntcj,dc13`) |
| **ntcj** | DT vendor prefix on newer bodies; probably Nuvoton Technology Japan (ex-Panasonic chips) |
| **MN103 / AM33-2** | Panasonic control CPU family running the main program |
| **CPU0..CPU3** | MN103 cores; OM-1 adds CPU3 (drives the DML) |
| **DML** | deep-learning hardware block on OM-1 (`CLKDML`) |
| **DSP / image engine / job** | our name for the engine that runs microcode "jobs" (job 11 = Live ND merge, ...) |
| **image pipe** | the fixed hardware that develops a normal photo, separate from the image engine ([two engines](../firmware/still-develop.md#two-engines)) |
| **bank 6 / resource 0x8007** | block-2 resource holding job programs |
| **ISC** | Inter System Communication, Panasonic mailbox between MN103 and ARM |
| **CA9** | the Cortex-A9 ARM core (`TSK_CA9PWR_MNGR`) |
| **VSC** | the display controller that mixes live view and GUI layers and drives the TFT, EVF and HDMI |
| **OSD** | on-screen display: the GUI layers drawn over live view, by a hardware draw engine at 0x9c100000 |
| **LV / through image** | live view, the moving picture before a shot |
| **IS / IBIS / bc** | image stabilisation (in-body); "bc" (Blurring Correction) is the main-program module that drives the IS sub-CPU |
| **LUKE** | block 3 of the firmware file, very likely the IS sub-CPU's program. See [Stabiliser controller](../hardware/is-controller.md) |
| **PDAF** | phase-detect autofocus using pixels on the sensor |
| **S-AF / C-AF** | single and continuous autofocus |
| **infinity pre-drive** | moving the lens to its stored infinity position before focusing |
| **Dual IS** | Panasonic's scheme for combining lens and body stabilisers |
| **SoC** | system-on-chip: the one main chip that holds the control CPUs, the image engine and the other blocks |
| **NMI** | non-maskable interrupt, which the CPU takes even with interrupts locked |
| **KCB** | kernel control block, the operating system state kept for each core |
| **EVF** | electronic viewfinder |
| **SLVS** | the fast serial standard that carries picture data from the sensor to the main chip |
| **EFS** | electronic first curtain shutter |
| **STB** | strobe, the firmware's name for flash |
| **ECC** | error correction on flash reads |
| **EMC** | the DRAM controller |
| **UDF** | user-defined function unit, the MN103 maths helper for multiply and floating point |
| **IAGR** | the MN103 register that names the interrupt group being served |
| **VID / PID** | vendor ID and product ID, the numbers a USB device reports so the computer knows what it is |
| **PTP** | Picture Transfer Protocol, which cameras use for tethering through numbered operations |
| **MTP** | Media Transfer Protocol, the USB mode in which the camera shows as a media device |
| **UVC** | USB Video Class, the standard USB webcam protocol |
| **HID** | human interface device, the USB class for keyboards and simple remote controls |
| **CIC** | the hardware block that packs and unpacks raw sensor data for raw (ORF) files |
| **ORF** | Olympus raw format, the camera's raw file |
| **DCF** | Design rule for Camera File system, the standard for the DCIM folder and file names |
| **IFD** | image file directory, one block of tags in an EXIF or TIFF header |
| **MPO** | Multi-Picture Object, a file that holds several pictures |
| **DPOF** | Digital Print Order Format, the print order file on the card |
| **PictBridge** | standard for printing from a camera straight to a printer over USB |
| **C4K / FHD** | Cinema 4K (4096 x 2160) and Full HD (1920 x 1080) movie sizes |
| **UAC** | USB Audio Class, the standard USB microphone and speaker interface |
| **ETTR** | exposing to the right: as bright as possible without clipping highlights |
| **doorbell** | a register write that raises an interrupt on another core |
| **c3d** | the firmware's name for the tasks that drive the [vector GPU](../hardware/c3d-gpu.md) |
| **fd1 / fd2** | the two pixel-defect map stores in flash. fd1 also holds the phase-detect AF tables |
| **μITRON** | the RTOS on the MN103 |
| **OXF / Rhapsody** | IBM Rhapsody framework generating the C++ state machines |
| **olycompress** | LZ4-block compressed sections in some block0s |
| **block0..5** | container blocks: main program, GUI, resources, loader, data, sub-CPU |
| **section 1-10** | RAM load units of block0, loaded in the background at boot |
| **slack / cave** | `0xff` space after a section's end, used for our code once the end constant is raised |
| **boot guard** | our check that a target section is ready before a hook jumps into it |
| **ready bit** | the per-section flag that says a block0 section has been loaded and can be used |
| **join point** | a place where ported code calls native code, or native code enters ported code |
| **setting id** | the number the menu code uses to name one setting |
| **card mod** | a change our mod loader applies in RAM at start-up from a file on the SD card |
| **preflash check** | our static check, run on every build before it goes on the camera |
| **hook / trampoline** | a native jump or call redirected into our code / the small wrapper that saves and restores registers around it |
| **donor** | the newer body we port code from (OM-5 1.2) |
| **property** | a numbered value in the camera's settings store |
| **APEX** | the photographic log2 scale for exposure: each step of 1 is one stop. The firmware stores APEX × 256 |
| **Tv / Sv / Av** | APEX shutter time (time value), sensitivity (ISO, speed value) and aperture (aperture value) |
| **exposure record** | the one struct per shot holding its shutter time, sensitivity and aperture, filled at StlRdy1 |
| **shooting sequencer** | the C state machine (34 states, table 0x6044f9e4) that runs a shot from half-press to cleanup |
| **route** | 0-4 per shot, from the Standby message; picks the take state (4 burst stream, 3 high-speed sequential, else single) |
| **frame pool** | a fixed set of same-size image buffers handed out by id (main pool = 20 raw slots of 32.8 MB) |
| **interrupt context** | code running inside a hardware interrupt handler: it must not wait, lock or touch files |
| **development** | the camera's word for turning a raw frame into a finished picture |
| **DIGITAL_ND / DigitalNd / iseq_nd** | Live ND (states DigitalNd/DigitalNdDarkRdy/DigitalNdEnd; image-sequencer module iseq_nd) |
| **iseq_ndlv** | Live ND live-view preview (job 12) |
| **digital_nd_tv / real_tv** | Live ND displayed total time vs per-frame shutter time |
| **frame_max** | LV-preview frame count (30 × digital time) |
| **light / dark frames** | exposures vs dark frames for NR in the ND/GND modules |
| **DIGITAL_GND / iseq_half_nd** | Live GND (OM-1 II engine; OM-5 II UI only) |
| **pixshift SR / iseq_pixshift_sr** | High Res Shot; handheld = HHHR (state PixShiftSrHandHeldEnd) |
| **HHHR** | Handheld High Res |
| **mdet** | motion-detect module (tracking, HHHR motion estimation, DL subject detect on newer bodies) |
| **LAF / EMS / PDT** | parts of the mdet tracker: `mdet_laf` = the tracker; EMS1 (0x9b500000) = block motion search unit, EMS2 (0x9b600000) = colour/size search unit; PDT = phase-detect depth tracker ([autofocus](../features/autofocus.md)) |
| **Astro AF / fcs_astro** | star autofocus (Starry Sky AF in the camera's menus) |
| **fcs** | focus control task / module |
| **take_focus** | AF sequencer layer |
| **copt** | cooperative IS (Sync IS) flag reported by the lens |
| **ColorCreator2 / MonochromeCreator** | PEN-F Color / Monochrome Profile Control |
| **StlUhs** | still "ultra-high-speed" burst state (route 4) we use for Live ND frames |
| **HsContTake / HsContEnd** | high-speed continuous states (route 3) |
| **StlTake / StlTakeCave** | native single take state / our copy at state 34 |
| **Standby / route byte** | shot message at Standby; byte 10 (OM-5 11, "continue_mode") picks route 0-4 |
| **HSSC / MSPD / STILL** | sensor modes: half-press 60 fps / live view 120 fps / still capture |
| **type-7 request** | the message that switches the sensor's mode (live view, half-press, still) and its frame rate and exposure; type 7 of the camera's request messages, sent through 0x601fce30 |
| **kind 0x400** | OM-5 Live ND sensor request kind (allows fps 0 = long frames) |
| **prop / setting** | property id (value store) vs menu setting id; mapped by a table |
| **MODE_*** | settings key names in block 2 |
| **PRM_*** | factory calibration entries |
| **camecon / pcmlink / TPC** | USB camera-control class / PCM-recorder-HID class / USB personality class |
| **M block** | Live ND's RAM log/state area 0xa07b4800 |
| **LNDM3.ARM / LND3B7** | Live ND request file on card / log file written by the next silent single |
| **armed** | our gate: request file + S/M mode; hooks do nothing unless armed |
| **XF2** | our test firmware: the OM-5 II 1.1 software running on the E-M5 III. We don't share XF2 builds or installation instructions. Installing firmware meant for another camera model can leave a camera unable to start |
| **Take lease** | our name for holding the ARM powered via the camera's CA9 power manager (owner "Take") |
| **[camera] / [code] / [inferred]** | how a fact is known: seen on the camera / read in the firmware / follows from evidence but not tested |

*Terms used in these notes and in the firmware, grouped by topic.*

## Further reading

- [Overview](../overview.md)

## History

- 2026-12-29: we said a pair of tasks owns the vector GPU. Three tasks drive it.
