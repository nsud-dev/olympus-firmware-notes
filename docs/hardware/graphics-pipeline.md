# Graphics pipeline

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

To draw a line on the E-M5 III, you tell the camera how wide it is and how tall it is.
[`gpiDrawOsdLine`](osd-drawing.md#the-draw-calls) takes the position of one corner and the dimensions of
a rectangle. Make either dimension one pixel and you get a horizontal or vertical line. Running firmware 1.7
in the third-party emulator om-emu, we tried making both dimensions larger. The routine filled the whole
rectangle.[^emu10]

That makes the border of the INFO histogram easy to pick out in a [list of drawing commands](#osd-drawing-engine).
The long rectangles are 266 pixels wide and one high. The upright ones are a single pixel wide and 50 high.
The bars inside the box are fills too.[^emu2]

[Plane assignments](#control-cpu-tasks) · [Display update](#when-the-screen-updates) · [Address reference](#address-reference)

<span id="summary"></span>

Where do the heights of those bars come from? The display controller (VSC) counts pixels in each brightness
range as the processed picture passes through it. The graphical user interface (GUI) uses those counts to draw
the graph on a separate layer. We can follow the [counts into memory](../features/histogram.md#reading-the-counts)
and see the rectangles, but we haven't traced how the stock firmware turns one into the other.[^fw6][^inf3]

The same controller lays the finished graph over the moving picture in the viewfinder. That's why
a copy of the [live-view picture](#live-view-frames) alone would leave out the graph.[^fw1]

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P5 and 6 other cameras. [All cameras](../bodies/cameras.md).*

## Overview

Each picture the controller reads from memory has its own place in the controller, called a plane. On the
E-M5 III the live picture goes on IMG1. A 2D drawing engine supplies the menus and icons on three on-screen
display planes (OSD1 to OSD3). Open Color Creator and there's a third source. The [c3d vector engine](#the-c3d-vector-engine)
supplies the wheel on IMG2 while the GUI draws the labels above it.[^fw1][^fw3][^emu4]

We think the E-M5 III uses a fixed-function image pipe to convert the raw frame for live view, as the OM-5 II does.[^inf4] We haven't traced which block writes the final picture or how its address reaches the
[display request](../guides/live-view.md#4-the-picture-on-screen).

```mermaid
flowchart TD
  IP["Fixed-function image pipe?"]
  FR[("Live-view picture")]
  CPU["Control CPU tasks"]
  OE["OSD draw engine"]
  OB[("OSD buffers")]
  DB[("c3d draw buffers")]
  VSC["VSC"]
  P["Panels"]
  IP -. "writer unknown" .-> FR
  CPU -- "command list" --> OE
  OE -- "pixels" --> OB
  CPU -- "plane setup" --> VSC
  FR -- "IMG1" --> VSC
  OB -- "OSD1-3" --> VSC
  DB -- "IMG2" --> VSC
  VSC -- "picture" --> P
  style VSC stroke-width:3px
```

*The display controller has the bold outline. The dotted arrow marks the inferred path to the picture buffer.
The [transfer table](#control-cpu-tasks) lists the known initiators.*

### Control CPU tasks

A menu redraw involves two requests. One asks the drawing engine to put pixels in a buffer. The other asks the display
task to show that buffer.

```mermaid
flowchart LR
  subgraph CPU["Main SoC: control CPU"]
    GUI["GUI task"]
    OD["osddraw"]
    DT["Display task"]
    LV["Live-view driver"]
  end
  OE["OSD draw engine"]
  VSC["VSC"]
  GUI --> OD
  OD --> OE
  GUI --> DT
  DT --> VSC
  LV --> VSC
```

*The GUI asks for a redraw and a display update separately. The live-view driver supplies the picture address.*

The GUI and VSC number the same buffers differently. Take GUI layer 0. The drawing engine writes it into pool
`0x0c00`. VSC reads that pool through DMA13, so **GUI layer 0 appears on OSD2**. The other two
[pool assignments](osd-drawing.md#the-three-gui-layers) put layer 1 on OSD3 and layer 2 on OSD1.

| from | to | what moves | path | started by | how often |
|---|---|---|---|---|---|
| final writer unknown | live-view picture buffer | format unconfirmed, possibly YC 4:2:x after demosaic, picture mode, gamma and resize[^inf1] | candidate pools `0x0a00`, `0x0e00` or `0x0f00`, 1920 × 1080 slots, choice unconfirmed | unknown[^inf1] | not stated |
| live-view driver | VSC | nonzero IMG1 address after any crop, control bits for zero | `set_through_addr` | live-view driver | every frame[^fw1][^fw7] |
| GUI task | osddraw | `gpiDraw*` calls, queued as 108-byte requests | function calls | GUI task | per draw[^fw1] |
| osddraw | OSD draw engine | command list | list base register, start register = 1 | osddraw | per batch[^fw1] |
| OSD draw engine | OSD buffers | 8-bit palette pixels (index 127 = transparent) | GUI layers 0, 1, 2 = pools `0x0c00`, `0x0d00`, `0x0b00`, 4 × 896 × 600 each | engine, running the list | per list, interrupt when done[^emu1] |
| GUI task | display task | `gpiUpdateDisplay` | call to the display task | GUI task | per update[^emu3] |
| display task | VSC | commit: plane addresses, palette bank | latched registers | display task | held until the next live-view sync when enabled[^emu3] |
| display task | VSC | DISP_SET_LAYER_CUSTOM, sets IMG2 (the c3d layer) | display task command | c3d | per layer set-up[^fw3] |
| live-view picture buffer | VSC | picture, layout unconfirmed | plane IMG1 | VSC | not stated |
| OSD buffers | VSC | palette indices through 128-entry palettes | planes OSD1-3 | VSC | not stated[^emu1] |
| c3d draw buffers | VSC | 256 × 256, 4 B per pixel, byte 0 alpha | plane IMG2, format 3, per-pixel alpha | VSC | not stated[^cam1][^emu4] |
| VSC | panels | mixed picture | channel 0: TFT 720 × 480 (OSD 1:1) or EVF 1024 × 768 (from 640 × 480). Channel 1: HDMI | VSC panel timing | not stated[^fw1][^emu2] |

*Picture, drawing and display transfers.*

The plane number doesn't tell you which overlay covers another. In om-emu we drew
overlapping boxes in [six stacking orders](osd-drawing.md#stacking). With stock code 3 the emulator puts GUI
layer 2 (OSD1) on top, then layer 1 (OSD3), then layer 0 (OSD2).[^emu4] On the camera we saw the profile
editor's labels over the wheel. That shows how the GUI sits over IMG2, but leaves the order among the three
GUI layers unresolved.[^cam3]

## OSD drawing engine

In one E-M5 III menu redraw in om-emu we saw about 125 BITMAP commands, mostly letters and icons, about 13 COPY
commands and a single FILL. From start-up to the menu the engine ran about 2600 commands with zero errors.
Every command in that trace used a stride of 896 bytes. That's the distance between rows in memory, even
when the rear screen shows only 720 pixels across.[^emu2]

The GUI queues the drawing requests. At the end of a batch, `drawOsdEnd` gets `osddraw` to build the command
list and start the 2D engine. In the E-M5 III emulator run the list was in uncached RAM at `0xaf8c2840`.[^emu1][^emu10]
The code that starts the list makes 39 register stores. At base `0x9c100000`, `+0x18` holds the list address.
Writing 1 to `+0x24` starts the list and writing 1 to `+0x04` clears status. The [register table](#address-reference)
also gives the enable bit's register and the sync trigger mask.[^fw1]

The engine's commands, from om-emu's reading of the OM-5 family:[^emu1]

| opcode | command |
|---|---|
| `0x10` | FILL |
| `0x20` | COPY |
| `0x30` | BITMAP (packed glyphs and icons, optional colour table, scaling) |
| `0x40`, `0x41` | LUT (colour table) |
| `0x60` | BITMAP2 |
| `0xff` | END |

*OSD engine commands. The engine works on 8-bit pixels, has a FIFO mode and raises an interrupt when done.*

There's no line command in this set. `osddraw_exec_line` queues a 108-byte request with stride 896.[^fw1]
The [drawing functions](display.md#osd-the-gui-layers) also include dot, rect, bitmap, font and copy.
A diagonal might take a series of short runs and be expensive to draw. We haven't traced it.[^inf1]

The E-M5 III INFO trace shows a 266 × 50 frame made of 266 × 1 and 1 × 50 FILLs. The bar FILLs were
3 or 4 pixels wide.[^emu2] The stock drawing routine works through 128 horizontal positions per pass in
drawing modes 0 and 2. Drawing mode 3 uses 32.[^fw6]

Even at three pixels apiece, 128 bars laid side by side would take up 384 pixels. A bar could paint columns
0, 1 and 2 and the next could start at 2. We'd need the coordinates of consecutive fills to tell whether they
share an edge. The number of positions alone tells us neither how many fills were issued nor how many counts
stock live view requested. We haven't traced how it converts the counts to heights.[^inf3] In our own
[live RGB experiment](../features/histogram.md#live-rgb-histogram) we repeated each of 32 heights four times.[^cam6]

## OSD buffers and palettes

When we tried drawing [colour histograms in live view](../features/histogram.md#colours), we could see
straight through the curves. We'd used the playback colour numbers. Each pixel in an OSD buffer holds a number
that VSC looks up in a palette, and the GUI changes palettes between screens. We suspect that explains the
transparent curves. With entries 3, 4 and 5 from the live palette on layer 2, we could see them clearly.[^cam4]

- The three GUI layers are pools `0x0b00`, `0x0c00` and `0x0d00`, with four `0x83400`-byte buffers each. `0x83400` is
  896 × 600 bytes at 8 bits per pixel.[^fw1] om-emu reads the same layout for the E-M5 III. It reads a GUI screen of
  800 × 1200 that spans two buffers, with front and back pairs synced by COPY.[^emu1]
- Pixels are 7-bit palette indices. **Index 127 is transparent** in the stock palettes. Other entries
  can also have zero opacity.[^emu1][^emu10]
- Each OSD plane has a 128-entry palette in VSC space. It is double-buffered, and the bank flips at commit.[^emu1]
- Palette entries are `alpha(0..31) << 24 | Cr << 16 | Cb << 8 | Y`. They are converted from the GUI's RGB by
  BT.601.[^emu1]
- The OSD1 **register** selects the stacking order. For the value 3 in the dump below, om-emu puts GUI layer 2 on top.[^emu1][^emu4]
- For the EVF the GUI draws a 640 × 480 canvas, and the VSC scales it to the 1024 × 768 panel area (RSZ18/24/30 = `0x11`,
  step `0x9fc`).[^emu3]

The register dump below was taken at the shooting screen in om-emu on the E-M5 III.[^emu2]

| register | TFT | EVF | meaning |
|---|---|---|---|
| AREA22/23/24 (`+0xf8`/`+0xfc`/`+0x100`) | `0x1e02d0` / `0x80008` / `0x1e0` | `0x300400` / `0x260026` / `0x300` | video area: TFT 720 × 480 at (30, 8). EVF 1024 × 768 at (48, 38) |
| DMA12/13/14 (`+0x44`/`+0x48`/`+0x4c`) | `0xafef9800` / `0xafcec800` / `0xafadf800` | same | OSD1/2/3 buffer = pools `0x0b00`/`0x0c00`/`0x0d00`. Flips by `0x106800` (two records) to `0xafdf3000`/`0xafbe6000`/`0xaf9d9000` |
| DMA18/19/20 (`+0x5c` to `+0x64`) | `0xe` | `0xe` | OSD stride 14 × 64 = 896 B |
| DMA7 (`+0x30`) | `0x7` | `0x7` | only OSD1-3 enabled (no live view in this run) |
| RSZ18/24/30 | 0 (1:1) | `0x11`, step `0x9fc` | OSD scaling: none on the TFT, 640 to 1024 on the EVF |
| OSD7-9 (`+0x2e0` up) | `0x100` (100%) | `0xcc` (80%) | OSD plane level |
| SYNC2 / SYNC8 | `0x1ef` (495 lines) | SYNC8 `0x339` (825 lines) | vertical totals |
| OSD1 / OSD4 / BG1 | 3 / `0x111111` / `0x80800b` | same | stacking / mix / black background |
| `0xa2653720` (RAM) | 1 | 2 | active display mask: bit 0 TFT, bit 1 EVF |

*VSC registers at the shooting screen, from an om-emu run on the E-M5 III.*

So on the TFT the OSD is shown 1:1. The GUI's 896-wide buffer is cropped to a 720 × 480 window.[^emu2]

## Display controller (VSC)

The display controller (VSC) can scale the planes (RSZ) and mix them over a background (BG1) before sending
the picture to the panel. Its display effects leave the recorded image alone.[^fw1]

- Channel 0 serves the rear screen (TFT) and the electronic viewfinder (EVF), one at a time. Channel 1 serves HDMI.
  A selector maps device mask bits 0 and 1 to channel 0 and bits `0xff000004` to channel 1.[^fw1]
- There are six planes per channel. IMG1 to IMG3 are image planes. IMG1 carries live view and IMG2 can carry the colour
  wheel. OSD1 to OSD3 are the GUI layers. Their enable bits are in DMA7.[^fw1][^emu1]
- Registers have latched copies at `+0x400` (`*_VL`) that take effect at the frame boundary. INTST1 bit 0 is the frame
  interrupt.[^fw1][^emu1]
- The histogram (HIST1-3), highlight and shadow (HILIGHT1-4), peaking (PEAK1-14), colour matrix (COLMAT), gamma (GAM),
  colour gains (ROT) and resize (RSZ) are VSC blocks. So they act on the displayed picture, not on raw.[^fw1] ROT is
  the saturation for the display colour mode, not a rotation.[^fix1]
- The background BG1 is `0x80800b`, black in YCbCr.[^emu1]
- The plane level OSD7-9 is 2 × floor(p × 128 / 100) for a level of p percent.[^emu1]

The [VSC register map](vsc-display-controller.md) gives the writers and fields.[^fw4]

## When the screen updates

In a [later histogram test](../features/histogram.md#status) the screen flickered between our stack of little
graphs and the camera's single large graph.[^cam5] When can a drawing become visible?

With a menu, there can be a moment when the new drawing is complete and you're still looking at the old one. The GUI draws
in one pair of buffers while the controller reads the other pair. COPY can keep the pairs in sync, though
the menu command count alone can't tell us what each copy moved.[^emu1][^emu2]

`drawOsdEnd` starts the drawing engine. [`gpiUpdateDisplay`](osd-drawing.md#showing-it-double-buffering-and-animation)
asks the display task to switch to the new buffer addresses and palette bank. The E-M5 III turns display sync
on at start (`guiUtility::setDispSync`), so the switch waits for the next live-view sync for that device.[^emu3][^emu10]

A GUI redraw can overwrite an overlay we add ourselves. Draw after the GUI's update, from task context.[^inf1]
The switch tells us when the controller can start showing a new buffer. We didn't measure when it read the
histogram area relative to the two drawings, so we can't pin the flicker on that timing.

## Live-view frames

On the OM-5 II the traced live-view builder uses the fixed-function image pipe. We found no submission to the
programmable image engine for that conversion. We infer the same for stock E-M5 III live view. The final writer, picture
geometry, format, pool and stride remain [open questions](#open-questions).[^inf4]

In the E-M5 III 1.7 display update the CPU passes addresses without copying pixels. The driver can use
the base in the [display request](../guides/live-view.md#4-the-picture-on-screen) directly or add a crop offset
that depends on the pixel format. It writes a nonzero result to DMA9. For zero it disables
IMG1 and leaves DMA9 alone. The [last requested IMG1 address](display.md#live-view-image) in RAM records either
result.[^fw1][^fw7] We haven't verified that value on the camera.

The next word can be stale. This live-view update can change it only with the HDMI flag set. Format 2 saves
the colour address even if zero, and a switch from format 2 to 1 clears it.[^fw7] Keep pixel reads and extra calls out
of the display-update hook while the [camera reset](display.md#the-live-view-probe-builds) remains unexplained.

## The c3d vector engine

The rainbow wheel in Color Creator looks like a good job for a vector graphics processor. Olympus supplied
the wheel as a picture. Look instead at the little dots running out to the rim. In a redraw in om-emu the
firmware asked OpenVG for positions along a path eight times. The dots and handle are pictures too. The
geometry tells the camera where to put them.[^emu4]

On the E-M5 III, OM-5 and OM-5 II, the `c3d` task has code to use the vector processor for Color Creator, Art Filter
selection, Part Color and the two scene-mode screens. The [draw kinds](c3d-gpu.md#other-cameras) differ by
camera.[^fw8] The Color and Mono Profile editors we added to the E-M5 III use it too. The [profile editor](../features/pen-f-profiles.md#on-camera-editor) shows how the GUI
starts it and how its layer reaches the screen.

- Block0 carries an **OpenVG 1.x** library with **EGL**, from Digital Media Professionals (DMP). It has 95 `vg*`
  names (vgCreatePath, vgDrawPath, vgCreateImage, vgCreatePaint, vgClear and others) and EGL calls (eglCreateContext,
  eglCreateWindowSurface and others).[^fw2]
- The DMP extensions include `vgCreateImageDataDMP`, `vgCreatePathDataDMP`, `VG_DMP_multi_draw_image`,
  `VG_DMP_image_native_format` and `EGL_DMP_commandbuffer_attributes`. There are no shader or OpenGL ES drawing
  names.[^fw2]
- So c3d draws with OpenVG paths, paints and images into an EGL surface. For Color Creator the result goes into a pair of
  256 × 256 buffers with 4 bytes per pixel. The renderers we ported call this library.[^fw2][^inf2]

The [c3d GPU reference](c3d-gpu.md) gives the registers, command lists, task commands, 147 library entry points
and display path. The layer is VSC **IMG2**, set by DISP_SET_LAYER_CUSTOM.[^fw3]

| body | `osddraw`, `c3d` and EGL names | OpenVG names |
|---|---|---:|
| E-M5 III | yes | 95 |
| OM-1 | yes | 95 |
| OM-5, E-M1 III, OM-5 II | yes | 94 |
| PEN-F | yes | 8 |

*Graphics library names by body. String scan of each body's block0.[^fw2]*

The PEN-F firmware suggests an older library, still with `vgCreateImageDataDMP`. On the OM-5, E-M1 III and OM-5 II this
scan missed names that sit in the compressed parts of the firmware, such as `gpiUpdateDisplay`. A later check found all
nine draw-kind names on the OM-5 and OM-5 II.[^fw2][^fw8]

## om-emu and the display

On the E-M5 III, stock om-emu at `ccfe2e0`, from November 2026, could show the labels for Color Creator while leaving
the space for the wheel empty. To see the wheel we had to make the emulator display IMG2 and supply the pixels to put
there. Testing those two changes separately let us check the position of the wheel before we could draw it.[^emu4][^emu5]
The tests in this section used that version. [What om-emu does now](#om-emu-since-then) comes after this list.

- **Stock om-emu** runs the GUI, `osddraw` and the display task natively. It models the OSD engine and VSC
  kind 2 registers, latches, OSD planes, palettes, scaling and stacking. We save the composed frame with a script of
  our own. We use findings from this third-party emulator, without copying its code.[^emu1]
- **Our compositor patch** adds 32-bit IMG planes with per-pixel opacity. It can display an existing buffer
  without running a graphics processor. We used a buffer from our ported editor on the camera.[^emu4]
- **Our JavaScript replacement for OpenVG** lets the camera's own Color Creator code draw the wheel and
  respond to keys. It substitutes for library calls. The stand-in doesn't model the GPU itself.[^emu4]

At `ccfe2e0` om-emu drove live view only on the OM-1. On the E-M5 III even our patch left live view (format 0)
undrawn, and histogram measurement, highlight and shadow warnings and peaking were skipped. We could test
an overlay such as frame lines, but not a routine that reads the live picture.[^emu1][^emu4][^inf1]

### om-emu since then

The version we read on 29 December 2026 (`9aa22f3d`) does more on the E-M5 III, OM-5 and OM-5 II.[^up1]

- **The c3d layer.** It draws IMG planes in format 3 without our patch. With an option, a
  [model of the GPU](c3d-gpu.md#the-gpu-model-in-om-emu) draws Color Creator's wheel from the firmware's own commands.
- **Live view.** The live-view plane is black unless you give the emulator a scene to show. There is no sensor or
  camera image processing behind that scene.
- **Measurements.** The histogram counts are modelled. Warnings and peaking can be switched on, and how they mark the
  picture is assumed. Of these three cameras, the listed peaking tests cover the OM-5 and OM-5 II.
- **Pictures.** Run-length pictures sent without a colour table are drawn, by an inferred rule.

None of it is a camera result. Colours, timing and whatever the real GPU does still need the camera.

### Showing the c3d layer in om-emu

On the E-M5 III at `ccfe2e0`, the stock VSC compositor (`emu/src/dev/vsccompose2.mjs`, kinds 2 and 3)
skipped every enabled IMG plane as “not modelled”. It drew only the OSD planes. The DMP OpenVG library and
c3d task also stayed dormant. The OM-3 notes of that version (`docs/hle-gaps.md` 4.12) described the same empty wheel
layer on that body.[^emu5]

**What the layer is on the E-M5 III.** It is two flipping 256 × 256 draw buffers with 4 bytes per pixel. Byte 0 is
alpha, and bytes 1-3 are colour, decoded as BGR. It is shown at (432, 112) on the rear screen.[^cam1] It is VSC plane
**IMG2**, with c3d layer format 4.[^fw3] See the [c3d layer](c3d-gpu.md#layer-on-the-screen).

The VSC sees it as IMGPLANE2 = `0x301100`. That is **format 3** (bits 20-23), per-pixel alpha (bit 12) and level
`0x100`.[^emu4] On the OM-3 we infer that the same kind of wheel uses IMG2 in format 3 (`R8G8B8a8`, per-pixel alpha).[^emu1][^inf2]

**IMG plane registers.** The VSC writes when stock Color Creator opens in om-emu (E-M5 III) give the kind-2 IMG plane
registers. Plane p is 0 for IMG1 up to 2 for IMG3.[^emu4][^cam1]

| register | for plane p | IMG2 value |
|---|---|---|
| address | DMA9 + 4p | `+0x3c` = `0xa4423ec0`, c3d draw buffer A |
| stride, in 64-byte units | DMA15 + 4p | `0x10` = 1024 B |
| area, in the OSD areas' three-word form | AREA1 + 12p | `0x1ce0100` / `0x780078` / `0x100` = 256 × 256 at (432, 112) in the 720 × 480 window |
| control | IMGPLANE1 + 4p | `0x301100` |
| enable | DMA7 bit 5 - p | `0x7` to `0x17` |

*IMG plane registers as written when Color Creator opens in om-emu.*

- Pixels are straight (not premultiplied) alpha. 5,788 pixels of the camera's dump have a colour byte above
  alpha.[^cam1]
- DMA10 (`+0x3c`) holds IMG2's address in this run.[^emu4] The [two-plane live-view path](display.md#live-view-image)
  writes a colour address there only for request format 2 with both addresses nonzero.[^fw7] The emulator models
  format 0 as interleaved, so IMG1 might need only one address.
  This run can't tell us which layout live view uses on the camera.[^inf2]

**Drawing tests.** With our patch, om-emu draws format-3 IMG planes at 1:1. The camera's own profile-editor buffer
dump, poked into buffer A, shows the wheel in the camera's place under the stock labels.[^emu4]

- om-emu redraws only when the GUI does, so poke before a key press.
- Open Color Creator (SCP > Picture Mode, INFO) and write any 256 × 256 picture to draw buffer A (`img2poke.py`).

**OSD over IMG2, and the order codes.** With the c3d layer showing and three overlapping gpi boxes on GUI layers 0, 1
and 2, om-emu draws all OSD layers over IMG2 under every OSD1 order code.[^emu4]

| order code | stacking, top to bottom |
|---:|---|
| 0 | L1 > L0 > L2 |
| 1 | L0 > L1 > L2 |
| 2 | L1 > L2 > L0 |
| 3 (stock) | L2 > L1 > L0 |
| 4 | L0 > L2 > L1 |
| 5 | L2 > L0 > L1 |

*GUI layer stacking per OSD1 order code, from om-emu's own order table and plane order.*

All six orders come from om-emu's inferred `ORDER_CODES` table and plane order.[^emu4] The camera showed
the profile editor labels over the IMG2 wheel. That observation can't distinguish the six orders.[^cam3]

**Drawing the wheel.** At `ccfe2e0` the stock emulator substituted for the GUI's background drawer. Its module
acknowledgement code (S-MODACK, `emu/src/lab/camapp.mjs`, queue C3D) answered at the bridge without running
the c3d tasks. The GUI waits for c3d's completion reply to clear its busy word (`0x61600ba0`), so an editor
can stall after the first key.[^emu4][^emu6]

Our stand-in runs the tasks and handles the `vg*` and `egl*` calls they use. It clears the surface, fills
and strokes paths, draws transformed images and swaps surfaces. The first tests used traced CC2, MC and SC
renderer calls up to the final c3d submit. Stock Color Creator now draws a wheel and redraws on each key.[^emu4]
The [Color Creator call trace](c3d-gpu.md#running-it-in-om-emu) also describes a separate experiment running
the real library to capture its command lists without rendering them.

- **Dormant tasks.** `c3d_main` (task 67) and task 70 are dormant in om-emu. Start them with `act_tsk`, take queue 158
  out of S-MODACK and pass the GUI's synchronous sends to it to the native kernel.
- **CPU-1 tasks.** `c3d_exe` (queue `0x100f`) and `c3d_sub` (queue `0x1002`) are CPU-1 tasks, so posts to them ring
  the CPU-1 doorbell. Run each post on CPU 0 as one pass of the task loop (`lab.task_message`). `c3d_exe`'s init runs
  once. Skip the DMP driver task it creates (priority 55).
- **Frame done.** `c3d_main` answers the GUI's command 46 late. It saves the request and replies on command 48.
  `c3d_sub` posts command 48 when it gets command 3 (the GPU's frame-done) while `c3d_exe`'s draw flag is set. Without
  a GPU, post command 3 to `c3d_sub` after each draw that swapped.
- **Sprite sheets** come from the resource reader (category `0x8006`). That version ran no resource loader for the E-M5 III, so
  our stand-in serves them from block2.
- **GPU registers.** Treat the DMP GPU registers as plain stub memory. The DMP memory manager is given two pools
  (`0xa46ce6c0` + `0x80000`, `0xa474e6c0` + `0x680000`), and allocations come from the second.
- **Not in our stand-in:** gradient paints, dashes, blend modes other than source-over, and masks.
- There is no stock-versus-camera pixel comparison yet. The camera dump we have is from the ported editor, not stock
  Color Creator.

We met three more limits of that version while building the profile editors. 4-bit pictures without a colour table were
missing until our patch 0004 ([OSD drawing, pictures](osd-drawing.md#pictures)). The histogram was drawn as a stand-in
block. The editor closed after about 6 s without keys.[^emu4][^emu7]

**More screens and a stand-in live view.**[^emu4]

- With our stand-in for OpenVG, the ART carousel matches the camera's artwork, checked by eye. Part Color (SCP, ART14)
  draws.
- Patch 0003 adds `OM_BACKDROP` (`session.mjs`) and `BACKDROP` (`c3drun.mjs`). These draw a 720 × 480 RGB picture
  under every plane, so OSD and IMG2 transparency show. The picture comes from `c3d/backdrop.py`: a generated
  lake-at-dusk landscape by default, a hard-edged test scene with `--test`, or a photo.
- `mode:N` turns the mode dial (2 ART, 3 SCN). SCN screens get START and END but no UPDATE. Why is open.

### Missing pictures in om-emu

A missing AF grid can look like a problem with the layer order. Check the bitmap errors first. At `ccfe2e0`, before our
patch 0004, om-emu refused run-length pictures sent without a colour table. It reported `osd-engine ERROR BMP_LUT`
only on stderr, so a screenshot could look complete. om-emu has drawn them itself since pull request #10.[^up1] See the [picture encoding](osd-drawing.md#pictures).[^emu7]

Re-running with 0004 restored the AF target grid and the boxes under its icons. The older ART selection screen
lacked 7 pictures including the translucent title bar under the art name, SCN lacked 2 (title bar) and Color
Creator lacked 1. Whether the exposure-value box was missing on the shooting screen remains unresolved.
`c3drun.mjs` now prints `ENGINE_ERRORS {name: count}` at the end. Any count means the picture is incomplete.[^emu7]

The three patches we used for these pictures applied in order to the MIT-licensed emulator at `ccfe2e0`.[^emu8]
[Our om-emu additions](../tools/om-emu-additions.md) lists every patch.

[Drawing on the GUI layers](osd-drawing.md) gives the calls, arguments, palettes, layer order and animation
examples for the E-M5 III and comparisons with other bodies.

## Open questions

- How does `osddraw` draw a diagonal, and which engine registers lie beyond the mapped range `+0x04` to `+0x50`?
- Which pool, stride and format does live view use in each mode? The [first probe](display.md#the-live-view-probe-builds)
  reset the camera before it could answer.
- Which IMG settings are active during live view on the E-M5 III? The Color Creator trace gives us IMG2 in
  om-emu. We still need to establish whether IMG1 uses one address or separate Y and C addresses on the camera.
- Why do SCN screens get no UPDATE in om-emu?

## Further reading

- [Drawing to the screen](../guides/drawing-to-the-screen.md) is the gentler guide to the same pipeline.
- [Display and OSD](display.md) has the register-level detail and the display's built-in features.

## Address reference

E-M5 III 1.7 block0 addresses unless a body is named.

| item | address |
|---|---|
| OSD draw engine registers | `0x9c100000` |
| status (write 1 to clear), enable | `+0x04`, `+0x08` |
| command-list base, start (1 = run list) | `+0x18`, `+0x24` |
| FIFO mode, sync trigger mask | `+0x28`, `+0x30` |
| command list in the E-M5 III emulator run | `0xaf8c2840` |
| VSC registers, per channel | `0x9c000000` + ch × `0x4000` |
| VSC latched copies (`*_VL`) | register + `0x400` |
| VSC OSD palettes | `+0x800` + `0x800` × plane |
| VSC OSD1 (stacking) | `+0x1a4` |
| VSC DMA7 (plane enable) | `+0x30` |
| VSC DMA9, DMA10 | `+0x38`, `+0x3c`. Live view writes DMA9 for nonzero IMG1, DMA10 only for format 2 with both addresses nonzero.[^fw7] DMA10 holds IMG2’s address in Color Creator in om-emu.[^emu4] |
| DMP GPU registers | `0x9c200000` |

*Registers.*

| item | address |
|---|---|
| `osddraw` module | `0x60c1xxxx` |
| OSD engine kick | `0x60c1dc85` to `0x60c1dcfd` |
| engine register stores (39) | `0x60c1daed` to `0x60c1e6da` |
| `osddraw_exec_line`, its stride store | `0x60c1f13e`, `0x60c1f1e0` |
| `gpiUpdateDisplay` | `0x60c9588b` |
| `display_update_through_image` | `0x601907cb` |
| `set_through_addr` (writes nonzero IMG1 or changes control bits for zero) | `0x60194e50` |
| VSC channel selector | `0x6004404f` |
| last requested IMG1 address after any crop (may be zero, +4 may be stale) | `0xa26538c4 + ch × 0xe28`[^fw7] |
| next RAM word (may be stale) | `+4` from the IMG1 word. With HDMI flag `0x4`, format 2 saves C even if zero and a switch from 2 to 1 clears it. Otherwise unchanged.[^fw7] |
| active display mask | `0xa2653720` |
| GUI busy word | `0x61600ba0` |
| c3d draw buffer A | `0xa4423ec0` |

*Functions and variables.*

| item | address |
|---|---|
| c3d bridge | `0x602fccc9` |
| `c3d_exe_bridge_disp_init` | `0x60c255c3` |
| EGL set-up | `0x60c26187` |
| swap (submit) | `0x60c2639f` |
| eglSwapBuffers | `0x6119e454` |
| vgDrawPath (direct-call entry) | `0x611bc4f8` |
| `c3d_exe` reply | `0x60c25f91` |
| `c3d_main` entry (task 67) | `0x60c279d5` |
| task 70 entry | `0x60c26090` |
| `c3d_exe` entry, init | `0x60c25bde`, `0x60c25b35` |
| `c3d_sub` entry | `0x60c28732` |
| DMP driver task entry | `0x611c6090` |
| saved GUI request | `0x621db678` and up |
| `c3d_exe` draw flag | `0x6253c479` |
| resource reader | `0x60167060` |
| DMP memory manager, allocator | `0x611bea11`, `0x611beb7b` |

*c3d addresses used by the om-emu stand-in. None of the bridge-onward ones were reached before the stand-in.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware, 2026-11-05.
[^fw2]: Read in the firmware, 2026-11-20, by a string scan of each body's block0.
[^fw3]: Read in the firmware, 2026-11-21.
[^fw4]: Read in the firmware, 2026-11-22.
[^fw7]: Read in E-M5 III 1.7 firmware, 2026-12-14. Checked the crop path, address setter and caller in `display_update_through_image`, including the HDMI layout switch.
[^fw8]: Read in the firmware of each camera named, 2026-12-25. See [Vector GPU](c3d-gpu.md).
[^up1]: From the om-emu project's documentation, change notes and test list at [`9aa22f3d`](https://github.com/flatpanda/om-emu/commit/9aa22f3d), read 2026-12-29. We haven't repeated its tests.
[^inf4]: Inferred for the E-M5 III from the [OM-5 II live-view builder trace](../guides/live-view.md#3-from-raw-frame-to-picture), 2026-11-30.
[^cam3]: Seen on our E-M5 III in the profile editor. See the [camera observation and emulator tests](osd-drawing.md#stacking).
[^emu10]: Seen in om-emu on the E-M5 III 1.7 image, 2026-11-21. See [draw calls](osd-drawing.md#the-draw-calls) and [palette opacity](osd-drawing.md#colours-and-transparency).
[^cam4]: Seen on our E-M5 III, 2026-11-22. See the [live RGB palette test](../features/histogram.md#colours). The cause of the transparency is inferred.
[^cam5]: Seen on our E-M5 III using test firmware, 2026-11-22 and 2026-11-23. See [stacked graphs and flicker](../features/histogram.md#status).
[^cam6]: E-M5 III camera log, 2026-11-22, and [our drawing calculation](../features/histogram.md#live-rgb-histogram), checked 2026-12-15.
[^emu1]: om-emu's reading of the firmware, for the OM-5 family unless the E-M5 III is named, facts only, 2026-11-05.
[^emu2]: Seen in an om-emu run on the E-M5 III image, 2026-11-06.
[^emu3]: om-emu's reading for the E-M5 III, 2026-11-05.
[^emu4]: Seen in om-emu with our patches, 2026-11-21.
[^emu5]: Read in om-emu at `ccfe2e0` (2026-11-19), 2026-11-21.
[^emu6]: Seen in om-emu while building the profile editors, 2026-11-19.
[^emu7]: Seen in om-emu, 2026-11-22.
[^emu8]: Checked 2026-11-21 against om-emu `main` at `ccfe2e0` (2026-11-19). The commit window searched starts 2026-11-14. The docs-only pull request is from 2026-11-02.
[^cam1]: Seen on our E-M5 III, 2026-11-19, in a dump of the profile editor's draw buffer.
[^fw6]: Read in E-M5 III 1.7, 2026-12-16. Shooting calls and loop bounds in `draw_Histogram_Parts`.
[^inf3]: Inferred, 2026-12-16. The trace gives fill widths and the firmware gives loop bounds. The stock height lookup remains unresolved.
[^inf1]: Inferred, 2026-11-05.
[^inf2]: Inferred, 2026-11-21.
[^fix1]: Corrected 2026-11-22. See [History](#history).

## History

- 2026-11-05: the GUI was first thought to rasterise in software. It builds command lists for a hardware 2D engine.
- 2026-11-05: we first read one VSC channel each for TFT, EVF and HDMI. Channel 0 serves both TFT and EVF.
- 2026-11-06: answered the TFT panel area and OSD scaling on the rear screen (720 × 480, no scaling), from an om-emu
  register dump.
- 2026-11-21: which VSC plane and format register carry the c3d layer was open. It is IMG2, VSC format 3.
- 2026-11-21: the om-emu stand-in was first blocked at the c3d bridge, with VGImage untraced. Both issues
  were resolved the same day.
- 2026-11-22: the VSC block ROT was read as rotation. It is colour gains, the saturation for the display colour mode.
- 2026-12-16: the 128 positions count drawing steps. The earlier description assumed one fill per measured bin.
- 2026-12-16: the final live-view writer remains unknown. The no-copy observation applies to the display
  update. The camera observation establishes labels above the wheel, leaving the order between GUI layers open.
- 2026-12-29: corrected. The page gave the limits of the November version of om-emu as if they were current, and named
  only Color Creator as a stock use of the vector GPU.

