# Project overview

<!-- house style -->

## Key points

- This project studies how the Olympus OM-D E-M5 Mark III (E-M5 III) and other cameras' firmware works, for right to repair and to keep an older camera useful.
- The E-M5 III appears to share its chip and sensor with newer bodies such as the OM-5, so their features could, in principle, run on it too.
- Several changes already work on the camera, among them focus stacking with a lens the camera refused, a card mod
  loader and colour and mono profiles.

It started with one patch, and grew into a close study of the whole firmware. "On the camera" means tested on a real
E-M5 III, and "in the firmware" means read in the firmware's code.

## Pace

This is a spare-time project. Progress comes in bursts and can be slow, because of family commitments,
and every change has to be tested by flashing a real camera. Several test builds are ready and waiting in the flash
queue, so some "built, not yet run" items below will stay that way for a while.

## Background

This project grew out of an earlier patch to the focus-stacking lens check. It was made with an old copy of IDA Pro, and a lot of time. At the end of 2026 I tried reproducing this old mod with Claude, and realised how fast it can be done now. This raised the question of what else could be enabled. Next we opened up the firmware
container, rebuilt it byte for byte, and began comparing the E-M5 III with newer bodies. See
[focus stacking](features/focus-stacking.md) and [container format](firmware/container-format.md).

## Firmware studied

We studied thirteen firmware files from twelve bodies. They are E-M5 III 1.7 (the target), OM-5 1.2 (the main donor),
OM-5 II 1.1, E-M1 III 1.4 and 1.6, E-M1X 2.4, E-M1 II 3.7, OM-1 1.9, OM-1 II 1.3, OM-3 1.1, PEN-F 3.1, E-M5 II 4.1 and
E-M5 (Mark I) 2.3. They all share the same file format and control CPU family. All but the E-M5 (Mark I) also share
one load address. That is what makes moving code between them possible. See [camera comparison](bodies/comparison.md)
and [firmware source lineage](bodies/lineage.md). A later desk check compared these notes with the firmware of 24 other
cameras in the same family. [Cameras](bodies/cameras.md) shows how far they hold on each.

## Camera systems

For a start-to-finish read, the [guides](guides/README.md) follow one process at a time through the firmware. They
cover taking a photo, boot, a button press, live view, the operating system and how the cores talk. The table below is
the reference.

| area | what we found | page |
|---|---|---|
| The chip | TruePic is the whole SoC: MN103 control cores, an ARM core running Linux, and an image engine that runs small "job" programs. The E-M5 III and OM-5 firmware use the chip in almost the same way, but we can't tell whether it is the same chip or a revision | [Chip overview](hardware/soc-overview.md) |
| Control CPU | Panasonic MN103/AM33-2. Its unusual call frames, the vendor compiler, instruction traps, a table of useful routines | [MN103 CPU](hardware/mn103-cpu.md) |
| Image engine | where the job programs live, which bodies have which jobs, what the E-M5 III's own jobs 0–10 do, how to submit a job without hanging the camera | [image engine](hardware/image-engine.md) |
| ARM co-processor | Linux 4.4 for Wi-Fi, Bluetooth and an HHHR maths helper. The mailbox between the two sides, booting it from the SD card, a root shell | [ARM co-processor](hardware/arm-coprocessor.md) |
| Memory | memory per body, flash layout, frame pools, and the spare regions our code lives in | [memory map](hardware/memory-map.md) |
| Display | how menus are drawn over live view by a hardware engine, the display controller, where the live frame is | [graphics pipeline](hardware/graphics-pipeline.md), [display](hardware/display.md), [display controller](hardware/vsc-display-controller.md) |
| Stabiliser | a separate stabiliser processor with two cores of its own, apart from the main chip's three control cores. The main program's debug console covers 57 command ids for it, and the processor's own program has handlers for 49. Also what the E-M5 III already has for the OM-5's "IS Level" | [stabiliser](hardware/stabiliser.md), [stabiliser controller](hardware/is-controller.md) |
| Sensor, USB | raw frame layout and calibration. USB modes, and the tethering commands the E-M5 III lacks | [sensor](hardware/sensor.md), [USB](hardware/usb.md) |
| Boot | the main program loads in ten sections in the background, which caused our intermittent boot failures until we added guards | [boot and sections](firmware/boot-and-sections.md) |
| Recovery | what the card updater checks and writes, the two times it brought our camera back, which failures have no tested way back, and the checks we run on every build | [recovery](firmware/recovery.md) |
| Second and third cores | what CPU1 and CPU2 run, their memory, and how they start and hand work to each other | [CPU1 and CPU2](hardware/cpu1-cpu2.md) |
| Lens and shutter | how the body talks to the lens. The mechanical shutter driver and the shutter count | [lens communication](hardware/lens-communication.md), [shutter](hardware/shutter.md) |
| Exposure and colour | metering, the choice of shutter speed, ISO and aperture, and white balance | [exposure](firmware/exposure.md) |
| After the shot | the C++ layer that turns button presses into shooting actions. Development, JPEG, raw and EXIF. The movie encoder | [C++ shooting layer](firmware/cpp-shooting-layer.md), [still image back end](firmware/still-backend.md), [movie encoder](firmware/movie-stack.md) |
| Audio, service, printing | sound for movies and memos. The service data and fault records. Print orders, and code for direct printing that we haven't confirmed can be used | [audio](hardware/audio.md), [maintenance](firmware/maintenance.md), [printing](features/printing.md) |
| Interrupts, timers, DMA | how the chip reacts to hardware events, keeps time and moves data without the processor | [interrupts, timers and DMA](hardware/interrupts-timers-dma.md) |
| Memory and storage | the NAND flash and DRAM controllers, error correction and bad blocks | [memory and storage](hardware/memory-and-storage.md) |
| Sensor link | the serial link that sets the sensor's modes and the receiver for its picture data | [sensor link](hardware/sensor-link.md) |
| Flash and playback | flash metering and the hot shoe. Playback and in-camera editing | [flash](hardware/flash.md), [playback](firmware/playback.md) |
| Power and caches | the always-on block that handles power, the clock and the watchdog. How the three control cores cache memory | [power and watchdog block](hardware/power-block.md), [caches](hardware/caches.md) |
| Small chips | the eye sensor, touch panel, accelerometer, battery charger and buttons, on a few shared serial buses | [small body devices](hardware/small-devices.md) |
| Motion search | the hardware that measures how the live view picture moves between frames, which tracking AF relies on | [motion search unit](hardware/motion-unit.md) |
| Autofocus | the chain from the shooting sequence to the lens drive, phase and contrast detection, and how C-AF predicts | [autofocus and tracking AF](features/autofocus.md) |
| Face detection | the hardware face detector and how autofocus uses faces and eyes | [face and eye detection](features/face-detect.md) |
| Software | μITRON, the Rhapsody state-machine framework, tasks, debug shells. The shooting state machine. Settings and menu tables | [OS and framework](firmware/os-and-framework.md), [shooting sequencer](firmware/shooting-sequencer.md), [settings and menus](firmware/settings-and-menus.md) |

*Camera systems we studied, what we found and the page for each.*

## Features

For a one-line answer to the common questions, see [Can we...?](can-we.md).

Test firmware here is a modified build of the E-M5 III's 1.7 software, unless a row says
[XF2](guides/before-you-start.md#test-firmware). XF2 is the OM-5 II 1.1 software running on the E-M5 III. We don't
share test builds.

| feature | result so far | page |
|---|---|---|
| Saved mod settings and native menu rows | new rows and a page that behave like the camera's own (for example a Live ND Shooting row after High Res Shot), with values kept by the camera's own settings save across power-off. Works on the camera in test firmware | [saved settings and menu rows](features/saved-settings-and-menu-rows.md) |
| Card mod loader | loads small mods from the SD card at start-up, with an Off/On row per mod in a new Custom Menu letter "K. Mods". The loader is flashed once. After that each mod is a file on the card, and mods can be written in C. Works on the camera | [card mods](features/card-mods.md), [C mod kit](features/c-kit.md), [patching techniques](firmware/patching-techniques.md) |
| Mods list | a red night view works, and zebras work in test firmware. A lightning trap that fires Pro Capture works in the emulator | [mods list](features/mods-catalogue.md) |
| Doom | plays on the camera using XF2 test firmware, at about 16 to 20 frames a second | [Doom](features/doom.md) |
| Focus stacking with any lens | We stacked with a lens the stock camera refused. The change skips the list of approved lenses, but a lens-type check remains. A second one accepts 3 to 8 shots, and we tried 5 on the camera. Both run as card mods from our loader | [focus stacking](features/focus-stacking.md) |
| Live ND | Research closed. A full one-press Live ND shot worked on the camera in test firmware (ND2 to ND16, frames at the set shutter speed, merged by the OM-5's own image-engine program), and the live view previewed the blur. With Noise Reduction on, photos saved at ISO 200, though we couldn't see its effect, and the camera reset at ISO 3200. Our fix was never run. The Live ND rows in the shooting menu saved their values, but we never tried the build that lets them control the shot. Some test builds restarted the camera once at every power-on. That stopped in a later build with several changes | [Live ND](features/live-nd.md), [port layers](firmware/live-nd-port-layers.md) |
| Handheld High Res (HHHR) | Our E-M5 III took and combined a handheld shot using XF2 test firmware. In the separate OM-5 1.2 port we loaded the four image-engine programs, checked memory during a tripod shot and powered the ARM between shots. We stopped before running those programs on real frames | [HHHR](features/hhhr.md) |
| USB webcam | The stock E-M5 III has no webcam mode. The OM-5 II's worked on our E-M5 III using XF2 test firmware. Our separate port to the 1.7 software streamed a fixed 160 × 120 test picture but no live view, probably because the camera leaves shooting mode when USB is connected. That port is parked | [USB webcam](features/webcam.md) |
| Wi-Fi debug shell | in the stock 1.7 firmware. A settings file on the card turns on a debug network and shell, with no flashing. Another owner reports it working on 1.7. We used it on our camera, but didn't record the firmware for the first run. It is how we watch test runs live from a laptop. The network has no password, and we can't promise it stays off once the file is removed | [Wi-Fi debug shell](features/wifi-debug-shell.md) |
| Star autofocus | absent on the E-M5 III, present on the OM-5 and OM-5 II. A test build exists but has never run | [star autofocus](features/starry-sky-af.md) |
| Panorama | the camera's image pipeline still accepts the E-P7's sweep panorama requests, but the sweep code is gone. Our own stitcher is the planned route | [panorama](features/panorama.md) |
| Panasonic and Leica aperture rings | we still need to find where the lens reports the ring position | [aperture rings](features/panasonic-aperture-ring.md) |
| Colour / mono profiles (PEN-F style) | working on our E-M5 III in test firmware. One Color and one Mono Profile are selectable in our editor builds, with an on-camera editor and a side bar (colour wheel, sharpness, contrast, per-profile tone curve, live histogram) whose edits reach photos and live view. The controls for hue and lightness work, but their effect on a photo is still to be checked. A Free tone curve can be edited on the camera, but the first version made no difference to live view and possibly none to photos. The processing and saved settings were already in the E-M5 III firmware | [colour profiles](features/pen-f-profiles.md) |
| Open gate video | possible at reduced resolution. 2560 × 1920 at 30p is the best first target | [open gate video](features/open-gate.md) |
| RGB histogram | Both stock live-view curves measure brightness. Our E-M5 III drew separate red, green and blue graphs in test firmware, but the display flickered between those and the stock histogram. A later version meant to cure that drew the three graphs on 8 December, using XF2 test firmware, and still flickered | [histogram](features/histogram.md) |
| Movie 29:59 limit, OM-Log400 | the 30-minute limit is one value set when recording starts, and two 640-wide sizes absent from the manual get 2 hours. A card mod raises it in the emulator and hasn't been tested on the camera. Much of the log profile's plumbing is present | [movie](features/movie.md) |
| Live GND | Research closed. The OM-1 II has a real one, and the OM-5 does not. There is an untested design for the E-M5 III on top of Live ND | [Live GND](features/live-gnd.md) |
| Subject / face / eye AF | face options are portable. The OM-1's own detection networks need its newer hardware | [face and subject AF options](features/af-detect.md) |
| Our own subject detection | On our E-M5 III using XF2 test firmware, our own program and bird model run on the image engine. One pass takes about a quarter of the time of the E-M1X's detection job, with both run on that camera at 480 × 480. The AF point moves to a detected bird, but tracking is not finished | [subject detection research](features/subject-detection-older-bodies.md), [network engine program](features/nn-engine-program.md), [model training](features/model-training.md), [subject tracking](features/subject-tracking.md) |
| Geotagging | the stock camera geotags from the phone app's GPS track. The manual describes it, and we have read the code but not tried it. Real-time Bluetooth geotagging is feasible but a big job, and the hot shoe is a flash bus, not an accessory port | [geotagging and the hot shoe](features/geotagging-and-hotshoe.md) |
| Debug shell commands | what all 58 commands of the hidden user shell do, and which ones must never be used | [user shell commands](features/shell-commands.md) |
| Sync IS with Panasonic lenses | no simple flag. A split body/lens mode is the best bet. Studied only | [Sync IS](features/sync-is-panasonic.md) |
| Menu languages | we found nothing to unlock on the E-M5 III. In the OM-5 II emulator the Japan-only check disabled the Language row. We found no way to change that restriction with a normal firmware update | [destination code](firmware/maintenance.md#destination-sales-region-code) |
| Other ideas | multi-frame noise reduction, bracketing, timelapse ramping, ideas from other makers | [ideas](features/ideas.md) |

*Features we have worked on and where each one stands.*

## Method

- Every absolute address in a build must appear in Olympus's own code or have a documented exception. A script checks it. Every hook is meant to stay
  switched off unless the user asks for the feature. That hasn't always been enough. Several Live ND builds
  [restarted the camera once at every power-on](features/live-nd.md#power-on-restart), even when nobody had switched
  Live ND on. See
  [patching techniques](firmware/patching-techniques.md).
- Each build passes a pre-flash check (container, boot path, section loading, address evidence, a start in om-emu that skips the reset sequence) before
  it goes near the camera. A pass doesn't prove that the build is safe. See [recovery](firmware/recovery.md).
- After every camera run we write down what happened before designing the next build. The mistakes that cost a flash
  are collected in [gotchas](reference/gotchas.md).
- We wrote a Ghidra processor module for the MN103, with decompiler support, and an unpack tool for the firmware
  container.

## Further reading

- [Guides](guides/README.md) follow one process at a time through the firmware.
- [Camera comparison](bodies/comparison.md) compares the firmware of the bodies we studied.
- [Firmware source lineage](bodies/lineage.md) traces which bodies share code, with a timeline.
- [Gotchas](reference/gotchas.md) collects the mistakes that cost a flash.

## History

- 2026-12-29: we said our detection program is more than four times faster than the E-M1X's job. It is about four times, and
  both were timed on our E-M5 III, not on an E-M1X. We also left out that the address rule allows documented exceptions.
- 2026-12-29: we listed direct printing as something the camera does. We have only found code for it.
- 2026-12-29: we said the image-engine back end of the sweep panorama is still in the E-M5 III. We know that its image
  pipeline accepts the requests. Some of the E-P7's engine programs may be only in the OM-5 II.
- 2026-12-29: we said the stabiliser processor has a 57-command set. The main program's debug console covers 57
  ids, and the stabiliser's own program has handlers for 49.
- 2026-12-29: we said the camera behaves as stock unless a feature is asked for. Several Live ND builds didn't.
- 2026-12-23: we said Live ND's dark-frame noise reduction worked at low ISO. The camera merged the dark frames and
  saved the photos at ISO 200, but we couldn't see what the subtraction did.

