# Live view

<!-- house style -->

*New to these guides? Read [Before you start](before-you-start.md) first.*

Live view is the moving picture you see in the viewfinder or on the back of the camera as you compose a photograph.

Even if you only ever take stills, you keep the E-M5 III's movie-recorder task busy. It handles each new frame of
live view. That gave us a convenient place to count them. On our camera, running test firmware based on version 1.7,
we counted [361 calls to its live-view routine in six seconds](#1-the-sensor-in-live-view-mode).

<span id="key-points"></span>

By the time the recorder hears about a frame, the raw pixels are already in memory. A flag wakes the task
on the third CPU core (CPU2). It picks up a [frame record](#2-the-raw-frame-in-memory) with a handle that
identifies the buffer holding the pixels. Our [Live ND preview](#live-nd-changes) can put an average of several
frames in that buffer and leave the rest of the camera to process it as usual.

## Components

Olympus calls live view the “through image”. The generated C++ component `CapThr_ThroughImage` manages start,
stop and pause. The exact triggers and how they reach the recorder are still open. The recorder itself,
`MVR_MAIN`, is written in C. The display driver, also in C, loads early and handles the [request to show a picture](#4-the-picture-on-screen).

*Where in the firmware · E-M5 III 1.7*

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

## 1. The sensor in live-view mode

When the sensor driver signals that a frame is ready, a capture callback checks whether to skip it. For a frame
it accepts, the firmware fills one of five records, queues a pointer to it with flags and signals CPU2. The recorder
waits for the frame-ready flag and, depending on its state, either processes the frame or releases it. We haven't
identified the interrupt behind the sensor driver's signal.

On the E-M5 III the 361 calls at the recorder's hand-off were about 16.7 ms apart, or about 60 a second.
An earlier log showed the camera asking the sensor for 120 frames a second at live-view start.
Was something discarding every other picture?

We found no such pattern between the driver's signal and the recorder. The exposure tables suggest another
explanation. At 120 frames a second, each interval lasts just over 8 ms. In dim light the camera can choose
1/100 s, which takes 10 ms. The driver can then allow two intervals for one picture. That would account for
60 pictures a second, but we didn't measure exposure and count frames together. The High frame-rate setting
chooses tables that stop at 1/128 s. Whether it restores the full rate still needs a camera check.

In the E-M5 III 1.7 request log, each autofocus press asked for live-view mode again, then a focusing mode
(HSSC) at 30 or 60 frames a second. The sensor returned to live-view mode when focusing ended. Why autofocus
requests its own mode and what changes in its readout remain open.

In a separate continuous autofocus (C-AF) run with Live ND we measured about 33 ms between calls, or about
30 a second. We don't know the corresponding request for that run. Neither count measures how often the
screen refreshes.

On our E-M5 III using XF2 test firmware, we could also read the sensor timing directly. In HSSC we saw
2200 lines per frame and 182 clocks per line. If the clock was 24 MHz, that works out to 59.94 frames a
second, consistent with the request for 60. The order of the readings suggests the camera was idle when we
read HSSC. We haven't confirmed that or measured the recorder's rate on XF2.

*Where in the firmware · E-M5 III 1.7*

| what | where | known from |
|---|---|---|
| live-view sensor mode | mode 9 (MSPD), 120 fps in the request | [camera] (request log) |
| live-view module rate | per-frame hook at 0x6034931b: 361 calls in 6 s, 16.7 ms apart | [camera] |
| auto exposure in live view | AE id 323 | [camera] |
| each AF press (S-AF or C-AF) | requests mode 9 at 120 fps, then mode 0 (HSSC) at 30/60 fps | [camera] (request log) |
| frame spacing while focusing | ~33 ms at the per-frame hook during C-AF with Live ND | [camera] |
| frame event chain | sensor driver event 0x10 → callback 5 → frame setter 0x6031f297 → cross-core call to CPU2 → flag bit 0 → live-view task event 13 | [code] |
| sensor timing registers | VD cycle 0x9b00008c, HD cycle 0x9b000094 (printed by shell `cam cycle`) | [code] |
| frame counters | shell `cam dbginfo` (`ext tg`, `read img`) | [code] |

*Sensor requests and task cadence measured on the camera, with the frame-event path read in firmware.*

Sources: [sensor](../hardware/sensor.md#sensor-mode-requests), [Live ND](../features/live-nd.md).

## 2. The raw frame in memory

We logged the [buffer handle](frame-pools-and-memory.md#4-frame-pools) in each frame record along with
the count. It read `0x0701`, then `0x0702`, then `0x0701` again. The camera had set aside four raw buffers.
In this run it kept using the first two in turn.

Finding the start of a frame was easier than finding the start of its second row. Our first reading gave us a
picture 2912 pixels across and only 544 high. Start a new row every 3328 bytes and you get that long, narrow
picture. Start one every 1664 bytes and you get 1456 × 1088. Either way you use exactly the same number of bytes.

We could try both because we were porting the OM-5's [Live ND preview](../features/live-nd.md#live-view-preview).
Its averaging program has a reset pass that should give us back the picture we put in. At 2912 pixels across,
we got gaps and zeroes. With the OM-5's 1456-pixel rows, the samples we checked matched the input byte for byte.
The [crop table](../hardware/sensor.md#image-pipeline-crop-per-mode) also has an entry for 1456 × 1088 trimmed
to 1440 × 1080. It looks as though we'd put two sensor rows side by side.

We read the live-view data as groups of 14 nine-bit pixels packed into 16 bytes. A full still frame is
5240 × 3912 pixels at 12 bits.

We haven't found what uses the second raw pool. In our Live ND port, [white lines](../features/live-nd.md#focusing)
appeared during C-AF and went away when the port skipped frames taken in the focusing mode. Which buffer those
frames use is still open.

*Where in the firmware · E-M5 III 1.7*

| what | where | known from |
|---|---|---|
| live-view raw pool | pool 0x0700: 4 × 0xfe4c00 bytes at 0xaa91d340; first two slots (handles 0x0701 / 0x0702) alternate | [camera] |
| frame layout | row pitch 1664 bytes; 16-byte units of 14 pixels × 9 bits, lowest bits first; 1088 rows (1080 image + 8 extra rows of unknown content) | [camera] bytes, [inferred] geometry |
| frame handle | frame record +16 | [camera] |
| second pool | pool 0x3900 at 0xc4000000-0xc7f93000; user unknown | [code] |
| white lines in the Live ND preview during C-AF | fixed by skipping frames by requested sensor mode | [camera] |

*The live-view raw pool and the frame layout.*

Sources: [Live ND](../features/live-nd.md) (live-view raw frame format, 2026-11-12),
[memory map](../hardware/memory-map.md#image-buffer-pool-map).

## 3. From raw frame to picture

The movie-recorder task passes the frame record to the live-view processing routine and updates per-frame values such as
exposure and white balance. To show the picture, the camera still has to turn those raw readings into colour
and size the picture for the display. We think the E-M5 III uses fixed-function hardware for that conversion.
In the matching OM-5 II firmware routine we found no request for the programmable image engine to do that work.
Autofocus has separate engine jobs.

The raw buffer handle gets us only as far as the input. We know where the firmware builds a display request,
but we haven't traced the order of processing in between, the final picture writer, or the buffer and pixel format
it uses in each mode. The frame records give display sizes (720 × 480, 360 × 240, 640 × 480 and 720 × 404).
A width alone can't tell us [how far apart the rows are in memory](../hardware/display.md#row-spacing).

*Where in the firmware · E-M5 III 1.7*

| what | where | known from |
|---|---|---|
| frame records | 1032 bytes each at 0xa26591f4; index words 0xa26591a6..ac | [code] |
| frame routine hand-off | 0x6034931b passes the frame record to 0x6034cd4e | [code] |
| display sizes in records | 720×480, 360×240, 640×480, 720×404 | [camera] |
| live-view exposure output | AE 0x6041e1ce, copied to the output record at 0x60427c71 | [code] |
| stock picture conversion | fixed-function image pipe (OM-5 II builder trace) | [code] (OM-5 II), [inferred] (E-M5 III) |

*The frame records and the per-frame hand-off.*

Sources: [Live ND](../features/live-nd.md) (E-M5 preview hook point, 2026-11-12),
[image engine](../hardware/image-engine.md).

## 4. The picture on screen

The live-view builders prepare a display request and send it across cores. The display driver handles the request once
per active display. It can use the picture base directly or add a crop offset, so the first visible pixel can lie
partway through the buffer. The driver copies no pixels here.

The display controller (VSC) uses its first image plane (IMG1) for live view. The driver saves the
[requested address](../hardware/display.md#live-view-image) in RAM. For zero it disables IMG1 and saves zero without rewriting the address register.
We haven't identified a camera operation that sends zero. In this update only requests with the HDMI flag
can change the next RAM word, so it may be stale.

The display controller has two channels. Channel 0 serves the rear screen or the viewfinder, and channel 1 serves
HDMI. Each channel has three image planes and three overlay planes for the graphical user interface (GUI).
Plane changes take effect at a frame boundary. How the eye sensor switches channel 0 between the rear screen
and the viewfinder is still open.

The display controller counts pixels for the [live histogram](../features/histogram.md#channels). It measures
brightness over the main area and the smaller zoom-frame area in turn. Highlight and shadow warnings and focus
peaking also work on the displayed picture.

When a live-view request enables [focus peaking](../hardware/vsc-display-controller.md#peaking), the driver
calls `set_peaking_thresh` to set the threshold and `exe_peaking` to apply the colour through
`set_peak_color_palette`. A later request with peaking enabled can overwrite a custom threshold or colour.

One of our probe builds hooked the display update to read pixels, and the camera reset about a second after the hook was
armed. We don't know whether it finished reading even one 32 × 32 grid. The reads and the extra calls are
both suspects. Keep both out of the hook while the cause remains open.

*Where in the firmware · E-M5 III 1.7*

| what | where | known from |
|---|---|---|
| display request | builders 0x6033f098, 0x6033f8cc and 0x6033fc6b use 0x603404ed and send via 0x60181117 | [code] |
| set the image plane | `display_vscdrv_update_set_through_addr` 0x60194e50: nonzero first address (Y for brightness) → 0x9c000038 + ch×0x4000, colour (C) → +0x3c only for format 2 with both addresses nonzero | [code] |
| last requested IMG1 address after any crop (may be zero, +4 may be stale) | 0x601907cb saves it in RAM at 0xa26538c4 + ch×0xe28 | [code] |
| next RAM word (may be stale) | with HDMI flag 0x4, format 2 saves C even if zero and a switch from 2 to 1 clears it. Otherwise unchanged | [code] |
| channel selector | 0x6004404f; active displays word 0xa2653720 (bit 0 screen, bit 1 EVF) | [code] |
| planes | IMG1-3, OSD1-3; enable bits DMA7 +0x30; latched copies at +0x400 | [code] |
| histogram, highlight/shadow, peaking | VSC blocks HIST1-3 +0x244.., HILIGHT1-4 +0x250.., PEAK1-14 | [code] |
| probe reset | hook 0x60190ab1 designed to sample a 32×32 brightness (Y) grid. Reset ~1 s after arming | [camera]; cause [inferred] |

*The display controller's image planes, channels and display features.*

Sources: [display](../hardware/display.md#display-controller-vsc),
[graphics pipeline](../hardware/graphics-pipeline.md#display-controller-vsc),
[live-view probe](../hardware/display.md#the-live-view-probe-builds),
[address writes](../hardware/display.md#live-view-image).

## 5. The overlays

The GUI queues rectangles, block copies and bitmaps such as letters and icons. The hardware 2D engine runs the
list and writes into overlay buffers in memory. A menu redraw in the emulator om-emu took about 140 commands.
The known command set has no line command. Thin rectangles serve as horizontal and vertical lines.
How the GUI draws diagonal lines is still open.

Each overlay pixel holds a 7-bit colour number. The controller looks it up in a palette. In the stock palettes
colour 127 is transparent, so the live picture can show through. In om-emu we saw six orders for the three
layers, with layer 2 above 1 above 0 by default.
On the camera we saw the profile editor labels over the colour wheel, which tells us only that the GUI was
above the wheel.

With display sync enabled, the GUI update waits for the next live-view frame. The recorded emulator layouts show
a 720 × 480 rear-screen window at 1:1 and a 640 × 480 viewfinder overlay scaled to 1024 × 768.

<p class="shot">
<a href="../images/shooting-screen.webp"><img src="../images/shooting-screen.webp" alt="The shooting screen" width="480"></a>
</p>

*The shooting screen. Everything except the landscape is overlay drawn by the GUI. The emulator has no sensor behind it, so a generated landscape stands in for the live picture. Emulator screenshot.*

*Where in the firmware · E-M5 III 1.7*

| what | where | known from |
|---|---|---|
| 2D engine | 0x9c100000: list base +0x18, start +0x24, status +0x04; commands FILL 0x10, COPY 0x20, BITMAP 0x30, LUT 0x40/0x41 | [code] (om-emu for the command set) |
| overlay layers | pools 0x0b00 / 0x0c00 / 0x0d00, 4 × 896 × 600 bytes each | [code] |
| layer order | om-emu draws stock OSD1 code 3 with GUI layers 2, 1, 0 from top to bottom | [inferred] (om-emu, all six orders) |
| profile editor | GUI labels over the IMG2 wheel | [camera] |
| palette | 128 entries per plane, `alpha<<24 \| Cr<<16 \| Cb<<8 \| Y`; index 127 transparent | [code] (om-emu) |
| commit | `gpiUpdateDisplay` 0x60c9588b; display sync on at start | [code] (om-emu) |
| screen sizes | TFT 720×480 at (30, 8), no scaling; EVF 1024×768, OSD scaled from 640×480 | [code] (om-emu run) |

*The 2D engine, the overlay layers and their palette.*

Sources: [graphics pipeline](../hardware/graphics-pipeline.md#osd-drawing-engine),
[OSD drawing](../hardware/osd-drawing.md), [stacking tests](../hardware/osd-drawing.md#stacking).

## Live ND changes

On the OM-5, the Live ND preview averages recent raw frames before normal picture processing. Our E-M5 III
port hooks the corresponding point in the frame task. In the first working preview we put the average of eight
frames back in the raw slot where the recorder expected the latest frame. The stock processing path picked it
up there and we could see the blur as we composed the shot.

The hook runs programmable image-engine job 12 to update the average as frames enter and leave the window.
The port keeps its history in borrowed still-photo buffers. With Live View Simulation enabled, we used every
second input frame and [tested the dial-controlled window](../features/live-nd.md#what-we-built) up to 240 frames.

*Where in the firmware · E-M5 III 1.7*

| what | where | known from |
|---|---|---|
| hook point | E-M5 III 0x6034931b; OM-5 twin 0x60359e31, which first calls its preview 0x6035d032 | [code] |
| job 12 on live view | proven on camera: add, slide and average; window up to 240 at 30 fps | [camera] |
| OM-5 ring | pools 0x6700/0x6800, 248 × 0x1ba000 | [code] |

*The Live ND preview hook and the OM-5's frame ring.*

Source: [Live ND](../features/live-nd.md).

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
| live view in om-emu | shows a scene you supply | shows a scene you supply | not checked | shows a scene you supply | modelled | not checked |

*Firmware comparisons and emulator observations for the steps checked.*

For the E-M5 III, OM-5 and OM-5 II, the om-emu row comes from the om-emu project's own notes, read on 29 December 2026. We
haven't repeated its tests. The scene goes straight onto the display plane, with no model of the sensor or of the
processing that turns raw frames into a picture.

Sources: [Live ND](../features/live-nd.md), [memory map](../hardware/memory-map.md),
[graphics pipeline](../hardware/graphics-pipeline.md).

## Further reading

- [Display and live-view frames](../hardware/display.md), the detailed reference for this guide.
- [Graphics pipeline](../hardware/graphics-pipeline.md), the display controller and the 2D engine.
- [Live ND](../features/live-nd.md), the feature that hooks into live view.
- [Taking a photo](taking-a-photo.md), what happens when the shutter button is pressed.

## History

- 2026-12-29: the table said om-emu ran live view only on the OM-1. That described the November version. It can now show
  a supplied scene on the E-M5 III, OM-5 and OM-5 II.
- 2026-12-16: the XF2 timing calculation assumes a 24 MHz clock. The readout doesn't establish a focusing
  rate. The live-view driver sets the peaking threshold only when the request enables peaking.
- 2026-12-16: the request and frame count came from separate runs. We can't establish a two-to-one ratio
  during continuous autofocus. The display update saves the requested address even when it disables IMG1.
- 2026-12-13: The stock picture conversion is described as fixed-function processing. The programmable averaging job
  belongs to the Live ND preview port on the E-M5 III.
- The raw frame was first described as 2912 × 544 pixels with a 3328-byte row. The same bytes read as 1456 × 1088 with
  a 1664-byte row match the image engine and the crop table. The old reading put two sensor rows in one.
- The per-frame routine was first given as starting one byte later. It starts at 0x603491c6.
- The live-view module was once said to run on CPU1. It is the movie-recorder task on CPU2.
