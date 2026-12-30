# Using the vector GPU

<!-- house style -->

Turn the dial in Color Creator on the E-M5 III and the cursor moves around a colour wheel. The camera draws the wheel on
a separate layer over live view. The E-M5 III has a small vector graphics processor (GPU) for this and a few other
screens, such as Art Filter selection. It is separate from the engine that draws the GUI. It can draw both pictures and shapes made of lines and curves, and the wheel uses both.
Digital Media Professionals (DMP) designed the GPU and supplied its library. OpenVG is the graphics library that turns
drawing requests into commands for the GPU.

## Key points

- The graphical user interface (GUI) asks the camera's drawing software, c3d, to redraw the wheel and waits
  for a reply.
- Each finished frame goes into one of two buffers. The display controller shows that buffer over live view and beneath
  the GUI layers.
- Our Color and Mono Profile editors used c3d on our E-M5 III with test firmware based on stock 1.7. In the emulator,
  our own renderer drew a panel, dot and arc through the camera's OpenVG calls, shown by a stand-in for the GPU.
- We reproduced the pixel commands for a green rectangle. Whether the GPU would draw it from our lists is open.

## Overview

The c3d driver manages a whole screen element such as the wheel. Inside the driver, a **renderer** describes
one frame using OpenVG. The library turns those calls into **command lists**, instructions the GPU reads
from memory.

[Drawing to the screen](drawing-to-the-screen.md) explains how the display combines the layers.
[Drawing your own graphics](drawing-your-own.md) covers the separate engine for GUI text, boxes and pictures.

## 1. Components

On the E-M5 III 1.7, a request to redraw the wheel passes through several tasks, programs the camera runs alongside
one another.

1. The GUI sends the new selection through its background controller to `c3d_main`. This task copies the update
   and passes the drawing work to `c3d_exe`.
2. The execution task runs the renderer. It owns the **surface**, the area to draw into, and the **context**,
   the drawing settings that OpenVG uses. The companion library EGL manages the surface and context.
3. The library sends work to the render manager, `DMP_RD_MGR`. This driver task starts the GPU, and the
   finished frame goes into one of two areas of memory called draw buffers.
4. On the display side, c3d tells the display task where the finished picture goes. The display controller
   shows that buffer on its second image plane (IMG2), above live view and below the GUI layers. Each pixel has
   its own transparency, so live view can show through around the wheel.

The reply takes a separate path. A frame completion message reaches `c3d_sub`. While a draw is pending, this
task signals `c3d_main`, which can now answer the waiting GUI. We traced that exchange in the emulator.
How the completion message reaches `c3d_sub` from the hardware is still unclear.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| c3d_main / c3d_exe mailboxes | 0x60041054 / 0x6004123c | [code] |
| EGL 1.4 and OpenVG 1.1 name table (147 entries) | 0x6028c1d4 | [code] |
| frame completion | command 3 to c3d_sub, then 48 to c3d_main for pending GUI request 46 | [code] + [emu] |
| GPU registers | 0x9c200000 | [code] |
| render manager task | DMP_RD_MGR, entry 0x611c6090 | [code] |

*The c3d components in the firmware.*

Sources: [c3d tasks and commands](../hardware/c3d-gpu.md#tasks-and-commands),
[frame completion](../hardware/c3d-gpu.md#running-it-in-om-emu), [display
layer](../hardware/c3d-gpu.md#layer-on-the-screen).

</details>

## 2. The Olympus driver

On the E-M5 III the driver has nine **draw kinds**, each with its own surface size, screen position and renderer. Five
of them draw something in the stock firmware. The OM-5 and OM-5 II accept only those five. Only one kind can be active
at a time. Three messages describe the life of the Color Creator wheel.

- **Start.** When the editor opens, c3d reserves working memory, sets up the surface and loads a sheet of artwork.
- **Update.** As the selection changes, the renderer draws the wheel and cursor. A **sprite** is a rectangle
  taken from the sheet. The renderer can move, scale or rotate it. A **path** describes a shape such as the arc
  the cursor follows. A **paint** supplies the colour to fill a shape or draw its outline.
- **End.** When the editor closes, c3d releases the artwork, paths, paints and working memory.

The surface and the picture on screen can differ in size. For instance, the Tough Gear layout stretches a
square surface to a wider rectangle.

| kind | surface | on the rear screen | artwork | update data |
|---|---|---|---|---|
| Part Color wheel | 192 × 192 | at (500, 144) | sheet 0 | 4 bytes (hue) |
| Color Creator | 256 × 256 | at (432, 112) | sheet 0 | 4 bytes |
| Color Creator 2 | 256 × 256 | at (432, 112) | none | 13 bytes |
| Monochrome Creator | 256 × 256 | at (432, 112) | none | 2 bytes |
| Shading Creator | 80 × 352 | at (613, 64) | none | 1 byte |
| Art filter wheel | 720 × 480 | full screen | sheet 1 | 36 bytes |
| Tough Gear | 480 × 480 | 638 × 480 at (160, 0) | none | 4 bytes |
| Scene top | 720 × 480 | full screen | sheet 2 | 4 bytes |
| Select shooting | 720 × 480 | full screen | sheet 2 | 30 bytes |

*The nine draw kinds of the E-M5 III. Positions are on the rear screen.*

Four kinds have no artwork and their stock renderers draw nothing. They are Color Creator 2, Monochrome Creator,
Shading Creator and Tough Gear. Our Color and Mono Profile editors used the first two on the camera. The driver
already knew how to set up the surfaces, switch buffers and answer the GUI.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| surfaces, layer layouts, sheets and sprites | [draw kinds](../hardware/c3d-gpu.md#the-olympus-driver-kind-by-kind) | [code] |
| sprite draw | 0x60c2764e(kind, id, x, y) | [code] |
| empty renderers | CC2 0x60c26bdb, MC 0x60c26beb, SC 0x60c26bfb, TG 0x60c27096 | [code] |

*The driver's kinds in the firmware.*

Sources: [draw kinds](../hardware/c3d-gpu.md#the-olympus-driver-kind-by-kind),
[profile editors](../features/pen-f-profiles.md#on-camera-editor).

</details>

## 3. Custom renderers

The Tough Gear experiment kept the driver and changed what the renderer drew. Our renderer called OpenVG directly
to draw a translucent rounded panel, an orange dot and a white arc. The angle in the update message controlled
the rotation. The GUI sent the angle. Only the execution task could draw, because it owns the drawing context.



Two small details made a visible difference in the emulator. A **stroke** traces the edge of a shape and a **fill**
colours its interior. Mixing up the two left a one-pixel outline where the panel should have been filled.
The stroke width also carried over from one frame to the next because the context stayed in use.

Even clearing a rectangle needed care. The library expects the width and height in address registers, which normally
hold pointers. Our compiler put them in memory, so each call went through a small wrapper that puts its arguments where
the library expects them.

EGL submits the drawing work when it swaps buffers at the end of the frame. Our first example reached that submit
routine the wrong way, returned to the wrong place and crashed in the emulator. Calling eglSwapBuffers itself, as the
stock renderers do, fixed it.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| library lookup table | 44 EGL entries and 103 graphics and utility entries, 147 in all | [code] |
| separate scan for names in the main firmware block | 95 names starting with `vg` | [code] |
| argument registers | [calling convention](../hardware/c3d-gpu.md#calling-convention) | [code] + [emu] |
| eglSwapBuffers / c3d's display and surface | 0x6119e454 / 0x6253c4a0, 0x6253c4ac | [code] + [emu] |
| stock submit (call only) | 0x60c2639f | [code] + [emu] |
| clear rectangle | position in data registers, dimensions in address registers | [code] |

*Library calls in the Tough Gear experiment.*

Sources: [library table](../hardware/c3d-gpu.md#the-openvg-and-egl-library),
[graphics names](../hardware/graphics-pipeline.md#the-c3d-vector-engine),
[calling convention and example](../hardware/c3d-gpu.md#driving-the-library-yourself).

</details>

## 4. Raw command lists

In the Tough Gear capture, the library sent a pair of lists per frame. Clearing the surface went through a separate fill
request. Within a list, each register write starts with a header. The header names the register, which bytes to change
and how many data words follow. It also says whether they go to one register or to consecutive ones. A list can also
carry a small path directly in a block of data called an inline packet.

We infer the roles of the two lists from the values that changed between draws. A matching number, or **tag**,
pairs each shape in one list with its colour in the other.

- The **geometry list** describes the shape. One buffer holds the path segments, such as moves, lines and curves.
  Another holds their coordinates. A matrix, a set of numbers describing a transformation, lets the GPU move or
  rotate the shape while the coordinates stay the same.
- The **pixel list** describes the destination, paint colour and how the new pixels blend with the old ones.
  It also records a clipping rectangle, called a **scissor**, which can limit drawing to part of the surface.

For a check, we made a pair of lists for a green rectangle using a captured frame as a template. The pixel list
matched the library's word for word. The geometry list differed in the addresses of the path buffers and in the
description of the edges. Our lines used absolute positions. The library used horizontal and vertical distances
from the previous point. The comparison tells us how the library describes that rectangle. The emulator
we used in November 2026 had no model of the GPU to turn those lists into pixels. It has one now, and we haven't run the
rectangle on it.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| list registers (address, size in 8-byte units, start) | +0x10d4 / +0x10dc / +0x10d0, second list +0x10e4 / +0x10ec / +0x10e0 | [code] |
| render manager request | 0x611c5fed, list addresses and sizes | [code] |
| format, registers, path buffers | [captured lists](../hardware/c3d-gpu.md#raw-command-lists) | [code] + [emu] + [inferred] |

*Command lists in the firmware.*

Sources: [list format](../hardware/c3d-gpu.md#raw-command-lists), [stages](../hardware/c3d-gpu.md#stages-and-timing),
[rectangle comparison](../hardware/c3d-gpu.md#register-probe).

</details>

## 5. Emulator testing

In November 2026 we used a patched version of om-emu that runs the camera's c3d tasks. Its **compositor**, the part that
combines the screen layers, can show IMG2. The two test modes tell us different things. Neither one draws the command
lists.

- In **stand-in mode**, a JavaScript implementation draws the result of OpenVG calls. It showed the panel, dot
  and arc. It supports DMP tiled images and ordinary red, green, blue and alpha images, with normal blending.
  Gradients, dashed lines, masks and other blend modes are outside this test.
- In **native mode**, the camera's library runs. The emulator captures its requests before they reach the render
  manager. That gave us the lists for comparison.

Since late December om-emu has had [its own model of the GPU](../hardware/c3d-gpu.md#the-gpu-model-in-om-emu), as an
option. It reads the firmware's command lists and draws from them. Color Creator's wheel draws this way with E-M5 III,
OM-5 and OM-5 II firmware. Color Creator is the only screen om-emu's notes list as checked. The model refuses
the lists for Art Filter selection.
How the model rounds, filters and smooths is assumed, so the picture isn't evidence of what the real GPU draws.

<p class="shots">
<a href="../images/stock-color-creator.webp"><img src="../images/stock-color-creator.webp" alt="The stock Color Creator wheel" width="360"></a>
<a href="../images/own-gpu-renderer.webp"><img src="../images/own-gpu-renderer.webp" alt="Panel, dot and arc in the emulator" width="360"></a>
</p>

*Color Creator (left) and the Tough Gear example (right), both drawn by the OpenVG stand-in in om-emu.*

## 6. Limits and open questions

The Tough Gear test used Color Creator's display layer. Its own screen position and the result on a real GPU
remain untested. We also haven't measured how many updates c3d can sustain per second.

Changing one setting at a time across 13 drawings of a square showed which list fields hold the colour, blending, stroke
width, line ends and joins, and the matrix. The changes suggest that edge smoothing samples four times across a pixel.
The clipping rectangle appeared in the pixel list. The probe set the wrong parameter to switch clipping on. That switch
remains unverified. We still lack a complete decoding of the commands, including image draws, dashes, masks and
gradients.

Sources: [c3d and the IMG2 compositor](../hardware/graphics-pipeline.md#showing-the-c3d-layer-in-om-emu),
[emulator tests](../hardware/c3d-gpu.md#running-it-in-om-emu),
[register probe](../hardware/c3d-gpu.md#register-probe), [open questions](../hardware/c3d-gpu.md#open-questions).

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7 and 7 other cameras. [All cameras](../bodies/cameras.md).*

The E-M1 III, OM-1, OM-1 II and PEN-F entries are inferred from their firmware.

| step | E-M5 III 1.7 | E-M1 III 1.6 | OM-5 1.2 | OM-5 II 1.1 | OM-1 1.9 | OM-1 II 1.3 | PEN-F 3.1 |
|---|---|---|---|---|---|---|---|
| GPU core | SMAPH-F | SMAPH-F | SMAPH-F | SMAPH-F | K3000 | K3000 | SMAPH-H, also OpenGL ES 1.1 |
| vgDrawPath in the name table | present | 0x613884f3 | 0x613dacf3 | 0x613dacf3 | 0x617a0910 | 0x617aa910 | no name table |
| c3d draw kinds that draw | 5 of 9 | 9 | 5 | 5 | 9 | 10 | older c3d |
| own renderer in the emulator | confirmed | not checked | not checked | not checked | not checked | not checked | not checked |
| command lists | partly decoded from emulator captures, Color Creator's lists drawn by om-emu's GPU model | not checked | Color Creator's lists drawn by om-emu's GPU model | Color Creator's lists drawn by om-emu's GPU model | not checked | not checked | not checked |

*GPU cores and draw kinds from the firmware, with the scope of the emulator tests.*

Sources: [other cameras](../hardware/c3d-gpu.md#other-cameras), [library addresses](../hardware/c3d-gpu.md#other-bodies-addresses).

## Credits

The om-emu contributors publish their emulator under the MIT licence. We added c3d support and command-list
capture. om-emu's own GPU option includes work adapted from xulfr's fork. The OpenVG and EGL function definitions come
from the Khronos specifications.

## Further reading

- [Vector GPU](../hardware/c3d-gpu.md) gives the register map and the results of the drawing experiments.
- [Drawing to the screen](drawing-to-the-screen.md) explains where the GPU's picture goes on screen.
- [Drawing your own graphics](drawing-your-own.md) covers the other drawing engine.

## History

- 2026-12-29: corrected. The guide said the emulator had no GPU model, which was true of the November version we used.
  It also gave the E-M5 III's nine draw kinds without saying that the OM-5 and OM-5 II accept five.
