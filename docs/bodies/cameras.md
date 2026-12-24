# Cameras

<!-- house style -->
<!-- catalogue -->

*Last reviewed 2026-12-13.*

*Other camera pages: every page for one camera in [Pages by camera](by-camera.md), which features each body has in [Camera comparison](comparison.md), which bodies share code in [Firmware source lineage](lineage.md), how the firmware grew in [Firmware history](firmware-history.md), the hardware the E-M5 III, OM-5 and OM-5 II share in [E-M5 III family hardware](om5-family-hardware.md) and the E-M5 III and OM-5 II side by side in [E-M5 III and OM-5 II compared](em5iii-and-om5ii.md).*

These notes were written on the E-M5 III. This page shows how far they hold on 24 other cameras in the same firmware family.[^fw1] For the OM-5 and OM-5 II the code is the same as the E-M5 III's in most places, and the tables say where it differs.[^fw2] For the other cameras the results are desk checks. We read each camera's firmware but did not run it.

Six cameras were read by hand: OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7 and E-P5. The others were matched by a tool. Every result is in one file, [cameras.csv](cameras.csv), one row per page and camera. Corrections are welcome.

## Summary

| Topic | OM-5, OM-5 II | E-M1 III, E-M1X | OM-1, OM-1 II, OM-3 | E-M10 IV, E-P7 | E-M1 II, E-M10 III, E-PL9, TG-5, TG-7 | PEN-F, E-M5 II, E-M10 II, E-PL8 | E-M5, E-M1, E-M10, E-PL7, E-P5, TG-4 |
|---|---|---|---|---|---|---|---|
| [Boot and firmware files](#boot-and-firmware-files) | Yes | Yes | Mostly | Mostly | Mostly | Partly | Partly |
| [Operating system and processors](#operating-system-and-processors) | Yes | Yes | Mostly | Yes | Yes | Mostly | Mostly |
| [Memory and storage](#memory-and-storage) | Yes | Yes | Yes | Yes | Yes | Partly | Mostly |
| [Settings and menus](#settings-and-menus) | Yes | Yes | Yes | Yes | Yes | Mostly | Mostly |
| [Taking a picture](#taking-a-picture) | Yes | Yes | Mostly | Yes | Yes | Mostly | Mostly |
| [Sensor and image engine](#sensor-and-image-engine) | Yes | Yes | Mostly | Yes | Mostly | Partly | Partly |
| [Autofocus and detection](#autofocus-and-detection) | Mostly | Mostly | Mostly | Mostly | Little | Little | Little |
| [Live ND, Live GND and High Res](#live-nd-live-gnd-and-high-res) | Mostly | Mostly | Mostly | Little | Little | Little | Little |
| [Movie and sound](#movie-and-sound) | Yes | Mostly | Partly | Mostly | Mostly | Partly | Partly |
| [Screen and drawing](#screen-and-drawing) | Yes | Yes | Mostly | Yes | Mostly | Mostly | Mostly |
| [Playback and printing](#playback-and-printing) | Yes | Yes | Mostly | Yes | Yes | Yes | Yes |
| [Stabiliser and lenses](#stabiliser-and-lenses) | Yes | Yes | Mostly | Mostly | Partly | Partly | Partly |
| [Connections and shells](#connections-and-shells) | Yes | Yes | Mostly | Mostly | Mostly | Partly | Partly |
| [Power and heat](#power-and-heat) | Yes | Yes | Mostly | Yes | Mostly | Mostly | Mostly |

*How much of each topic holds on each group of cameras. Yes means the same design. Mostly and Partly mean some pages differ or could not be confirmed. Little means the feature or design is mostly not there.*

## What the words mean

- **same:** the same code or design, sometimes with other numbers.
- **mostly:** most of the page holds, some details differ.
- **differs:** the design differs in a way that matters for the page.
- **older form:** the feature is there in an older or smaller form.
- **has it:** the feature's own names are in that camera's firmware. The details were not checked by hand.
- **code found:** the tool found that camera's version of the code, but did not confirm the details.
- **partly found:** we found only some of what the page describes. For a feature, that doesn't mean the camera lets you use it.
- **not in:** the feature is not in that camera's firmware.
- **not found:** the tool found no matching code. It may be there in another form.
- **not checked:** nothing on the page could be compared for that camera.

## Boot and firmware files

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Boot and section loading](../firmware/boot-and-sections.md) | same | same | same | same | code found | same | code found | code found | mostly | not checked |
| [Firmware file format](../firmware/container-format.md) | same | same | same | same | partly found | partly found | partly found | partly found | not checked | not checked |
| [Recovery](../firmware/recovery.md) | same | same | same | same | code found | code found | code found | code found | same | not checked |
| [Boot, a walk-through](../guides/boot.md) | same | same | same | same | code found | same | code found | code found | mostly | mostly |
| [Firmware files and updates](../guides/firmware-file.md) | same | same | same | same | code found | code found | code found | code found | same | same |
| [Modifying the firmware](../firmware/patching-techniques.md) | same | same | not checked | not checked | same | code found | same | code found | not checked | not checked |

*Boot and firmware files: ten representative cameras. The others are in cameras.csv.*

## Operating system and processors

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Operating system and framework](../firmware/os-and-framework.md) | same | same | same | same | code found | same | same | code found | same | same |
| [Operating system](../guides/operating-system.md) | same | same | same | same | code found | code found | same | code found | same | same |
| [Core communication](../guides/cores.md) | same | same | same | same | code found | same | same | code found | same | same |
| [CPU1 and CPU2](../hardware/cpu1-cpu2.md) | same | same | same | same | code found | same | same | code found | same | same |
| [MN103 control CPU](../hardware/mn103-cpu.md) | same | same | same | same | same | same | same | code found | same | same |
| [MN103 primer](../guides/mn103-primer.md) | same | same | same | same | same | same | same | same | same | not checked |
| [Interrupts, timers and DMA](../hardware/interrupts-timers-dma.md) | same | same | same | same | same | same | same | code found | same | same |
| [Caches and the access monitor](../hardware/caches.md) | same | same | same | same | code found | same | same | code found | same | same |
| [Chip overview](../hardware/soc-overview.md) | same | same | same | same | code found | same | same | same | same | not checked |

*Operating system and processors: ten representative cameras. The others are in cameras.csv.*

## Memory and storage

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Memory map](../hardware/memory-map.md) | same | same | same | same | code found | same | code found | partly found | same | mostly |
| [Memory and storage controllers](../hardware/memory-and-storage.md) | same | same | same | mostly | code found | same | same | code found | same | mostly |
| [Flash and hot shoe](../hardware/flash.md) | same | same | same | same | same | same | same | code found | same | mostly |
| [Frame pools and memory](../guides/frame-pools-and-memory.md) | same | same | same | same | same | same | same | code found | same | same |
| [Maintenance layer](../firmware/maintenance.md) | same | same | same | same | same | same | same | code found | same | same |

*Memory and storage: ten representative cameras. The others are in cameras.csv.*

## Settings and menus

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Settings and menus](../firmware/settings-and-menus.md) | same | same | same | same | same | same | same | code found | same | same |
| [Settings and menus, a walk-through](../guides/settings-and-menus.md) | same | same | same | same | same | same | same | code found | same | same |
| [OM-5 settings map](settings-map-om5.md) | same | same | same | same | same | same | same | same | same | same |
| [OM-5 II settings map](settings-map-om5ii.md) | same | same | same | same | same | same | same | same | same | same |

*Settings and menus: ten representative cameras. The others are in cameras.csv.*

## Taking a picture

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Shooting sequencer](../firmware/shooting-sequencer.md) | same | same | same | same | code found | same | same | code found | same | same |
| [C++ shooting layer](../firmware/cpp-shooting-layer.md) | same | same | same | same | code found | same | same | code found | same | same |
| [Exposure and white balance](../firmware/exposure.md) | same | same | same | same | code found | same | same | code found | same | mostly |
| [Still image back end](../firmware/still-backend.md) | same | same | same | same | code found | same | same | code found | same | mostly |
| [Taking a photo](../guides/taking-a-photo.md) | same | same | same | same | code found | same | same | code found | same | mostly |
| [Buttons](../guides/button-press.md) | same | same | same | same | code found | same | code found | code found | same | same |
| [Shutter](../hardware/shutter.md) | same | same | same | same | same | same | same | code found | same | mostly |

*Taking a picture: ten representative cameras. The others are in cameras.csv.*

## Sensor and image engine

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Image engine](../hardware/image-engine.md) | same | same | same | same | code found | code found | same | code found | not checked | not checked |
| [Sensor and calibration](../hardware/sensor.md) | same | same | same | same | code found | same | same | code found | differs | not checked |
| [Sensor control link](../hardware/sensor-link.md) | same | same | same | same | partly found | same | code found | partly found | not checked | not checked |
| [Motion search unit](../hardware/motion-unit.md) | same | same | same | mostly | same | same | code found | partly found | not checked | not checked |
| [Live view](../guides/live-view.md) | same | same | same | same | code found | same | same | code found | same | same |

*Sensor and image engine: ten representative cameras. The others are in cameras.csv.*

## Autofocus and detection

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Autofocus and tracking AF](../features/autofocus.md) | same | same | same | older form | has it | has it | older form | older form | older form | older form |
| [Face and eye detection](../features/face-detect.md) | same | same | same | same | has it | has it | has it | has it | same | mostly |
| [Face and subject AF options](../features/af-detect.md) | not in | not in | not in | not checked | has it | not in | not in | not in | not in | not in |
| [Subject detection](../features/subject-detection.md) | partly found | partly found | partly found | not checked | has it | partly found | not in | not in | not in | not in |
| [Subject tracking](../features/subject-tracking.md) | same | same | same | older form | has it | has it | not in | not in | not in | not in |
| [Star autofocus](../features/starry-sky-af.md) | same | same | same | not in | has it | has it | not in | not in | not in | not in |

*Autofocus and detection: ten representative cameras. The others are in cameras.csv.*

## Live ND, Live GND and High Res

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Live ND](../features/live-nd.md) | same | same | same | same | has it | not in | not in | not in | not in | not in |
| [Live GND](../features/live-gnd.md) | not in | not in | not in | not in | not in | not in | not in | not in | not in | not in |
| [Handheld High Res Shot](../features/hhhr.md) | same | same | same | same | has it | not in | not in | not in | not in | not in |

*Live ND, Live GND and High Res: ten representative cameras. The others are in cameras.csv.*

## Movie and sound

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Movie recording](../features/movie.md) | same | same | same | same | partly found | same | same | code found | same | not checked |
| [Movie encoder stack](../firmware/movie-stack.md) | same | same | same | same | partly found | same | same | code found | same | not checked |
| [Audio](../hardware/audio.md) | same | same | same | same | same | code found | code found | code found | mostly | mostly |
| [USB webcam](../features/webcam.md) | same | same | not in | not in | not in | not in | not in | not in | not in | not in |

*Movie and sound: ten representative cameras. The others are in cameras.csv.*

## Screen and drawing

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Display and live-view frames](../hardware/display.md) | same | same | same | same | code found | code found | same | code found | same | same |
| [Display controller](../hardware/vsc-display-controller.md) | same | same | same | same | partly found | code found | code found | partly found | mostly | not in |
| [Drawing on the GUI layers](../hardware/osd-drawing.md) | same | same | same | same | same | same | same | code found | same | same |
| [Graphics pipeline](../hardware/graphics-pipeline.md) | same | same | same | same | code found | same | same | code found | same | same |
| [Vector GPU](../hardware/c3d-gpu.md) | same | same | same | same | code found | same | code found | code found | same | not checked |
| [Drawing to the screen](../guides/drawing-to-the-screen.md) | same | same | same | same | same | same | same | same | same | same |
| [Drawing your own graphics](../guides/drawing-your-own.md) | same | same | same | same | same | same | same | code found | same | same |
| [Using the vector GPU](../guides/vector-gpu.md) | same | same | same | same | code found | same | same | code found | same | not checked |
| [Screen pictures and colour tables](../firmware/screen-pictures-and-colour.md) | same | same | same | same | code found | same | same | code found | same | mostly |
| [Histogram](../features/histogram.md) | same | same | same | same | has it | has it | same | has it | same | same |
| [Color and Monochrome Profiles](../features/pen-f-profiles.md) | partly found | partly found | partly found | partly found | partly found | has it | not in | has it | not in | not in |

*Screen and drawing: ten representative cameras. The others are in cameras.csv.*

## Playback and printing

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Playback and in-camera editing](../firmware/playback.md) | same | same | same | same | code found | same | same | code found | same | same |
| [Printing](../features/printing.md) | same | same | same | same | same | same | same | same | same | same |

*Playback and printing: ten representative cameras. The others are in cameras.csv.*

## Stabiliser and lenses

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Image stabiliser](../hardware/stabiliser.md) | same | same | same | mostly | code found | code found | code found | partly found | not checked | not checked |
| [Stabiliser controller](../hardware/is-controller.md) | same | same | same | not checked | not found | not found | not found | not found | not checked | not checked |
| [Lens communication](../hardware/lens-communication.md) | same | same | same | same | code found | same | same | code found | same | same |
| [Sync IS with Panasonic lenses](../features/sync-is-panasonic.md) | same | same | same | same | same | code found | same | partly found | mostly | not checked |

*Stabiliser and lenses: ten representative cameras. The others are in cameras.csv.*

## Connections and shells

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [USB](../hardware/usb.md) | same | same | same | same | code found | code found | partly found | partly found | mostly | mostly |
| [ARM link](../hardware/isc-link.md) | same | same | same | same | has it | has it | has it | not in | not in | not in |
| [ARM co-processor](../hardware/arm-coprocessor.md) | same | same | same | same | differs | has it | has it | not in | not in | not in |
| [Wi-Fi debug shell](../features/wifi-debug-shell.md) | same | same | same | same | same | same | same | has it | same | older form |
| [Geotagging and the hot shoe](../features/geotagging-and-hotshoe.md) | same | same | older form | older form | has it | older form | older form | older form | older form | older form |
| [User shell commands](../features/shell-commands.md) | same | same | same | same | has it | same | same | same | same | same |

*Connections and shells: ten representative cameras. The others are in cameras.csv.*

## Power and heat

| Page | OM-5 | OM-5 II | E-M1 III | E-M1X | OM-1 | E-P7 | E-M1 II | PEN-F | E-PL7 | E-P5 |
|---|---|---|---|---|---|---|---|---|---|---|
| [Power and watchdog block](../hardware/power-block.md) | same | same | same | same | code found | same | same | same | same | same |
| [Heat and battery limits](../hardware/thermal.md) | same | same | same | same | code found | same | code found | code found | same | not checked |
| [Sleep, standby and power-off](../firmware/sleep-and-power-off.md) | same | same | same | same | same | same | same | same | mostly | same |
| [Small body devices](../hardware/small-devices.md) | same | same | same | same | code found | same | code found | code found | mostly | same |

*Power and heat: ten representative cameras. The others are in cameras.csv.*

## Sources and dates

[^fw1]: Desk check of the main-CPU firmware of 24 cameras against the E-M5 III 1.7, 2026-12-07. Feature names were checked as text in each firmware, 2026-12-09.
[^fw2]: The OM-5 1.2 and OM-5 II 1.1 columns come from reading those firmwares by hand against the E-M5 III 1.7, 2026-11-24 to 2026-12-07. Both use the update-file format described in [Firmware file format](../firmware/container-format.md), and our test firmware, based on the OM-5 II software, is built with the methods in [Modifying the firmware](../firmware/patching-techniques.md).
