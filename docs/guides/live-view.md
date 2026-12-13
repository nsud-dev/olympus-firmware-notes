# Live view

<!-- house style -->

*New to these guides? Read [Before you start](before-you-start.md) first.*

Switch on an E-M5 III running firmware 1.7 and the sensor starts sending small raw frames, about 60 a second in our
measured run, to the movie-recorder task. At the other end, the display driver supplies picture addresses to the display
controller. The frame notification and display update are traced. The exact hand-off from the image pipe's output to the
display request is still open.

## Key points

- In our measured run, live view reached the frame task about 60 times a second, and about 30 times a second during
  continuous autofocus.
- The stock preview appears to come from the fixed-function image pipe, not a programmable image-engine job. Our Live
  ND port adds such a job, which averages raw frames before the image pipe sees them.
- The display driver sets the addresses for the first image plane. The display controller combines that picture with
  separate GUI overlays.
- The final picture writer, the choice of display buffer and the picture stride in each mode are still open.

## Components

- **The live-view component.** Olympus calls live view the "through image", so this component is named
  `CapThr_ThroughImage`. It is generated C++. It manages live-view start, stop and pause. The exact triggers and their
  hand-off to the frame task are still open.
- **The live-view module** (C). It is the movie-recorder task, which runs on the third CPU core (CPU2). It waits for a
  frame-ready flag, then processes or releases the frame according to the task state.
- **The image pipe.** Fixed-function imaging hardware processes raw pixels for the preview. The display path takes
  a YC picture with separate brightness and colour addresses.
- **The display driver** (C, always loaded early). Tells the display controller where the newest picture is.
- **The GUI.** Draws menus, icons and shooting information into overlay layers, using a separate 2D drawing engine.
- **The display controller** (VSC). Mixes the picture and the overlay layers and drives the screen, the EVF or HDMI.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| live-view component | `CapThr_ThroughImage.cpp` ~0x608c8556; singleton `getInstance` 0x608ca1b8, state word 0x61e9cd1c | [code] |
| live-view module task | MVR_MAIN 0x6034804e, task 0x2002 on CPU2 | [code] |
| per-frame routine | 0x603491c6 (frame record getter 0x60325a99) | [code] |
| display driver | request switch 0x6017f904; `display_update_through_image` 0x601907cb | [code] |
| GUI drawing | `osddraw` 0x60c1xxxx → 2D engine at 0x9c100000 | [code] |
| display controller | VSC registers 0x9c000000, 0x4000 bytes per channel | [code] |

*The live-view components and where their code or registers are.*

Sources: [OS and framework](../firmware/os-and-framework.md#source-file-and-module-names),
[graphics pipeline](../hardware/graphics-pipeline.md), [display](../hardware/display.md).
</details>

## 1. The sensor in live-view mode

When live view starts, the firmware asks the sensor for its live-view mode at 120 frames a second. The movie-recorder
task received frames about 16.7 ms apart, or about 60 a second. Each autofocus press in the request log asked for
live-view mode again, then for a separate focusing mode at 30 or 60 frames a second. During the measured C-AF run,
frames reached the task about 33 ms apart. The screen's own refresh rate was not measured.

The sensor driver raises a frame event. A capture callback fills a frame record and signals the movie-recorder task on
CPU2. The task handles that signal as its frame event. The interrupt that makes the driver raise the event is still
open. The traced path has no every-other-frame skip after the driver raises the event.

In both cases the task ran at half the requested rate. Our reading of the exposure tables and sensor driver gives a
likely reason. In dim light the live-view exposure can be longer than one sensor frame, and the driver then reports one
picture every second frame. A sensor-timing readout, taken using XF2 test firmware, showed the sensor at the requested
rate in one focusing mode. A High frame-rate setting picks tables that stop at 1/128 s. Whether it restores the full
rate still needs a camera check.

The sensor returns to live-view mode when focusing ends. Why autofocus requests its own mode and what changes in
its readout remain open.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| live-view sensor mode | mode 9 (MSPD), 120 fps in the request | [camera] (request log) |
| live-view module rate | per-frame hook at 0x6034931b: 361 calls in 6 s, 16.7 ms apart | [camera] |
| auto exposure in live view | AE id 323 | [camera] |
| each AF press (S-AF or C-AF) | requests mode 9 at 120 fps, then mode 0 (HSSC) at 30/60 fps | [camera] (request log) |
| frame spacing while focusing | ~33 ms at the per-frame hook during C-AF | [camera] |
| frame event chain | sensor driver event 0x10 → frame setter 0x6031f297 → cross-core call to CPU2 → flag bit 0 → live-view task event 13 | [code] |
| sensor timing registers | VD cycle 0x9b00008c, HD cycle 0x9b000094 (printed by shell `cam cycle`) | [code] |
| frame counters | shell `cam dbginfo` (`ext tg`, `read img`) | [code] |

*Sensor requests and task cadence measured on the camera, with the frame-event path read in firmware.*

Sources: [sensor](../hardware/sensor.md#sensor-mode-requests), [Live ND](../features/live-nd.md).
</details>

## 2. The raw frame in memory

The measured live-view frames alternated between the first two slots of a four-buffer raw pool. The frame record carries
the handle for the slot. Reading the bytes on the camera, we take each frame to be 1456 × 1088 pixels at 9 bits per
pixel, packed 14 pixels into 16 bytes. That matches the OM-5's preview settings and the crop table's 1456 × 1088 to
1440 × 1080 entry. A full still frame is 5240 × 3912 pixels at 12 bits.

A second raw pool exists, and we have not found what uses it. In our Live ND port, white lines appeared during C-AF and
went away when the port skipped frames taken in the focusing mode. Which buffer those frames use is still open.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| live-view raw pool | pool 0x0700: 4 × 0xfe4c00 bytes at 0xaa91d340; slots 0 and 1 (handles 0x0701 / 0x0702) alternate | [camera] |
| frame layout | row pitch 1664 bytes; 16-byte units of 14 pixels × 9 bits, lowest bits first; 1088 rows (1080 image + 8 filler) | [camera] bytes, [inferred] geometry |
| frame handle | frame record +16 | [camera] |
| second pool | pool 0x3900 at 0xc4000000-0xc7f93000; user unknown | [code] |
| white lines in the Live ND preview during C-AF | fixed by skipping frames by requested sensor mode | [camera] |

*The live-view raw pool and the frame layout.*

Sources: [Live ND](../features/live-nd.md) (live-view raw frame format, 2026-11-12),
[memory map](../hardware/memory-map.md#image-buffer-pool-map).
</details>

## 3. From raw frame to picture

The movie-recorder task passes the frame record to the live-view processing routine and updates per-frame values such as
exposure and white balance. The stock preview path appears to use the fixed-function image pipe. A trace of the matching
builder in the OM-5 II firmware found no programmable image-engine submission for the conversion. Autofocus has separate
engine jobs.

The frame routine and the display-request builders are known. Between them, the processing order, which hardware writes
the final YC picture, which buffer it uses in each mode and its row stride are still open. The frame records hold only
display sizes (720 × 480, 360 × 240, 640 × 480 and 720 × 404).

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| frame records | 1032 bytes each at 0xa26591f4; index words 0xa26591a6..ac | [code] |
| frame routine hand-on | 0x6034931b passes the frame record to 0x6034cd4e | [code] |
| display sizes in records | 720×480, 360×240, 640×480, 720×404 | [camera] |
| live-view exposure output | AE 0x6041e1ce, copied to the output record at 0x60427c71 | [code] |
| stock picture conversion | fixed-function image pipe (OM-5 II builder trace) | [code] (OM-5 II), [inferred] (E-M5 III) |

*The frame records and the per-frame hand-on.*

Sources: [Live ND](../features/live-nd.md) (E-M5 preview hook point, 2026-11-12),
[image engine](../hardware/image-engine.md).
</details>

## 4. The picture on screen

The live-view builders prepare a display request and send it across cores. The display driver handles the request once
per active display. It takes the picture base from the request, applies the crop offset and updates the brightness and
colour addresses of the controller's first image plane. It also records those addresses in RAM. No pixels are copied in
this step. Because of the crop offset, the saved addresses point at the displayed window, which need not be the start of
the buffer.

The display controller has two channels. Channel 0 serves the rear screen or the viewfinder, and channel 1 serves
HDMI. Each channel has three image planes and three GUI overlay planes. Plane changes are latched at a frame boundary.
How the eye sensor switches channel 0 between the rear screen and the viewfinder is still open.

The controller also supplies hardware for histogram, highlight and shadow warnings, and focus peaking. These act on
the display side of the image path. Which histogram element the live-view GUI uses and which routine writes the
peaking controls remain open.

One of our probe builds hooked the display update to read pixels, and the camera reset about a second after the hook was
armed. We suspect the pixel reads or the hook's extra calls, but have not proven which.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| display request | builders 0x6033f098, 0x6033f8cc and 0x6033fc6b use 0x603404ed and send via 0x60181117 | [code] |
| set the image plane | `display_vscdrv_update_set_through_addr` 0x60194e50: Y address → 0x9c000038 + ch×0x4000, C → +0x3c | [code] |
| "current frame" pointer | RAM 0xa26538c4 + ch×0xe28 (C address in the next word) | [code] |
| channel selector | 0x6004404f; active displays word 0xa2653720 (bit 0 screen, bit 1 EVF) | [code] |
| planes | IMG1-3, OSD1-3; enable bits DMA7 +0x30; latched copies at +0x400 | [code] |
| histogram, highlight/shadow, peaking | VSC blocks HIST1-3 +0x244.., HILIGHT1-4 +0x250.., PEAK1-14 | [code] |
| probe reset | hook 0x60190ab1 reading 32×32 Y samples → reset ~1 s after arming | [camera]; cause [inferred] |

*The display controller's image planes, channels and display features.*

Sources: [display](../hardware/display.md#display-controller-vsc),
[graphics pipeline](../hardware/graphics-pipeline.md#display-controller-vsc),
[live-view probe](../hardware/display.md#the-live-view-probe-builds).
</details>

## 5. The overlays

The GUI queues rectangles, block copies and bitmaps such as glyphs and icons. The hardware 2D engine runs the list and
writes into overlay buffers in memory. A menu redraw in the emulator took about 140 commands. The engine has no line
command, so straight lines are drawn as thin rectangles. How the GUI draws diagonal lines is still open.

Each overlay pixel is a 7-bit colour number looked up in a palette, and colour 127 means transparent, so the live
picture shows through. The three layers are stacked in a fixed order on top of the picture.

With display sync enabled, the GUI update waits for the next live-view frame. The recorded emulator layouts show
a 720 × 480 rear-screen window at 1:1 and a 640 × 480 viewfinder overlay scaled to 1024 × 768.

<p class="shot">
<a href="../images/shooting-screen.webp"><img src="../images/shooting-screen.webp" alt="The shooting screen" width="480"></a>
</p>

*The shooting screen. Everything except the landscape is overlay drawn by the GUI. The emulator does not produce a live picture, so a generated landscape stands in for it. Emulator screenshot.*

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| 2D engine | 0x9c100000: list base +0x18, start +0x24, status +0x04; commands FILL 0x10, COPY 0x20, BITMAP 0x30, LUT 0x40/0x41 | [code] (om-emu for the command set) |
| overlay layers | pools 0x0b00 / 0x0c00 / 0x0d00, 4 × 896 × 600 bytes each | [code] |
| palette | 128 entries per plane, `alpha<<24 \| Cr<<16 \| Cb<<8 \| Y`; index 127 transparent | [code] (om-emu) |
| commit | `gpiUpdateDisplay` 0x60c9588b; display sync on at start | [code] (om-emu) |
| screen sizes | TFT 720×480 at (30, 8), no scaling; EVF 1024×768, OSD scaled from 640×480 | [code] (om-emu run) |

*The 2D engine, the overlay layers and their palette.*

Sources: [graphics pipeline](../hardware/graphics-pipeline.md#osd-drawing-engine),
[OSD drawing](../hardware/osd-drawing.md).
</details>

## Live ND changes

On the OM-5, the Live ND preview averages recent raw frames before normal picture processing. The E-M5 III test
port hooks the corresponding point in the frame task. The hook runs programmable image-engine job 12 to update
a running average as frames enter and leave the window. In the camera-tested port the average is written into the
current raw slot, where the stock processing path picks it up. The port keeps its history in borrowed still-photo
buffers. Its dial-controlled window was tested up to 240 frames, using every second input frame with Live View
Simulation enabled.

Details: [Live ND](../features/live-nd.md).

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| hook point | E-M5 III 0x6034931b; OM-5 twin 0x60359e31, which first calls its preview 0x6035d032 | [code] |
| job 12 on live view | proven on camera: add, slide and average; window up to 240 at 30 fps | [camera] |
| OM-5 ring | pools 0x6700/0x6800, 248 × 0x1ba000 | [code] |

*The Live ND preview hook and the OM-5's frame ring.*

Source: [Live ND](../features/live-nd.md).
</details>

## Other cameras

The checks below cover individual components on other bodies. See [All cameras](../bodies/cameras.md) for the body
index.

| step | E-M5 III 1.7 | OM-5 1.2 | E-M1 III 1.6 | OM-5 II 1.1 | OM-1 | PEN-F |
|---|---|---|---|---|---|---|
| live-view module | 0x603491c6 | **confirmed** same module (same debug strings), plus the Live ND preview call | not checked | not checked | not checked | not checked |
| live-view raw pool 0x0700 | 4 × 0xfe4c00 | **different**: 4 × 0x4e6400, plus pool 0x5c00 | not checked | not checked | not checked | not checked |
| display controller and planes | VSC at 0x9c000000 | not checked | not checked | not checked | not checked | not checked |
| overlay 2D engine | 0x9c100000 | command set from om-emu’s OM-5 family model | not checked | not checked | not checked | not checked |
| frame event chain | event 13 | not checked | not checked | **same chain**, frame is event 9 | not checked | not checked |
| live view in om-emu | not modelled | not checked | not checked | not checked | modelled (om-emu drives live view only on the OM-1) | not checked |

*Firmware comparisons and emulator observations for the steps checked.*

Sources: [Live ND](../features/live-nd.md), [memory map](../hardware/memory-map.md),
[graphics pipeline](../hardware/graphics-pipeline.md).

## Further reading

- [Display and live-view frames](../hardware/display.md), the detailed reference for this guide.
- [Graphics pipeline](../hardware/graphics-pipeline.md), the display controller and the 2D engine.
- [Live ND](../features/live-nd.md), the feature that hooks into live view.
- [Taking a photo](taking-a-photo.md), what happens when the shutter button is pressed.

## History

- 2026-12-13: The stock picture conversion is described as fixed-function processing. The programmable averaging job
  belongs to the Live ND preview port on the E-M5 III.
- The raw frame was first described as 2912 × 544 pixels with a 3328-byte row. The same bytes read as 1456 × 1088 with
  a 1664-byte row match the image engine and the crop table. The old reading put two sensor rows in one.
- The per-frame routine was first given as starting one byte later. It starts at 0x603491c6.
- The live-view module was once said to run on CPU1. It is the movie-recorder task on CPU2.
