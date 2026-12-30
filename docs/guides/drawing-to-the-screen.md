# Drawing to the screen

<!-- house style -->

*New to these guides? Read [Before you start](before-you-start.md) and [Live view](live-view.md) first.*

Turn a dial in Color Creator on the E-M5 III running firmware 1.7 and the wheel redraws alongside its labels.
The wheel and the labels arrive at the display controller in separate buffers. A buffer holds pixels in memory.
The display controller reads several such buffers as **planes**, scales them and combines them for the rear screen,
viewfinder or HDMI.

## Key points

- The display driver supplies the live-view picture addresses, and the display controller combines that picture with
  overlays.
- The graphical user interface (GUI) queues drawing commands for the 2D engine, which fills three indexed overlay
  layers.
- The c3d task uses a vector graphics processor (GPU) for Color Creator, Art Filter selection, Part Color and the scene screens on
  the E-M5 III, OM-5 and OM-5 II. When enabled, its output occupies the second image plane.
- Our Color and Mono Profile editors, running as test firmware on the E-M5 III, use both drawing systems.

## Overview

```mermaid
flowchart TD
  GUI["GUI screens and widgets"] -- "draw requests" --> ENG["2D draw engine"]
  ENG --> GL[("three 8-bit GUI layers")]
  C3D["c3d task, OpenVG library, vector GPU"] --> CL[("c3d colour layer")]
  LV[("live-view picture from the image pipeline")]
  GL -- "OSD1–3" --> DC["display controller"]
  CL -- "IMG2 when enabled" --> DC
  LV -- "IMG1" --> DC
  style DC stroke-width:3px
  DC --> OUT["screen, electronic viewfinder (EVF) or HDMI"]
```
*The three paths into the display controller (bold).*

## 1. The display controller

Each output channel has three image planes and three on-screen display (OSD) planes. Channel 0 serves the rear screen
or viewfinder, and channel 1 serves HDMI. The first image plane takes the live-view picture. The display driver can use
the picture address directly or add a crop offset. It copies no pixels in this update. The [address setter](../hardware/display.md#live-view-image)
writes a separate colour address only for format 2 with both addresses nonzero. The display controller also has
hardware for histogram, highlight and shadow warnings, and focus peaking on the display side.

The stock preview appears to come from the fixed-function image pipe. Which hardware writes the final picture, which
buffer it writes to and what row stride it uses in each mode are still open. [Live
view](live-view.md#3-from-raw-frame-to-picture) covers that hand-off.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| display controller registers | 0x9c000000 + channel × 0x4000; channel 0 rear screen or EVF, 1 HDMI | [code] |
| six planes, latched at the frame boundary | IMG1-3, OSD1-3; enables at +0x30 | [code] |
| live-view plane address | 0x60194e50 writes nonzero addresses to DMA9. Zero disables IMG1 without changing DMA9. The caller saves either value in RAM at 0xa26538c4 + channel × 0xe28 | [code] |

*The display controller in the firmware.*

Sources: [graphics pipeline](../hardware/graphics-pipeline.md), [display and OSD](../hardware/display.md).
</details>

## 2. The GUI layers

The GUI keeps four buffers per layer so it can draw into one while another is on screen. Each buffer is 896 × 600 pixels
and stores one byte per pixel. The low seven bits select one of 128 entries in that layer's palette. Entry 127 is
transparent, so the live picture or another layer below shows through.

The recorded emulator layouts show a 720 × 480 rear-screen window at 1:1 and a 640 × 480 viewfinder overlay
scaled to 1024 × 768.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| layers | GUI layer 0: pool 0x0c00 / OSD2; layer 1: pool 0x0d00 / OSD3; layer 2: pool 0x0b00 / OSD1; 4 × 896 × 600 bytes per pool | [code] |
| palette | 128 entries per layer, index 127 transparent, colours stored as YCbCr with alpha | [code] (om-emu) |
| EVF scaling | 640 → 1024 | [code] (om-emu) |

*The GUI layers in the firmware.*

Sources: [graphics pipeline: OSD buffers and palettes](../hardware/graphics-pipeline.md#osd-buffers-and-palettes),
[OSD layers](../hardware/osd-drawing.md#the-three-gui-layers), [live-view overlays](live-view.md#5-the-overlays).
</details>

## 3. The 2D draw engine

The GUI doesn't set pixels itself. Its drawing library turns each request (fill a rectangle, copy a block, draw a bitmap
or a run of text) into a command for a hardware 2D engine, queues the commands in a list, and starts the engine on the
list through the firmware’s OSD drawing module. The engine has only a few commands: fill, copy, bitmap and palette
lookup. There is no line command, so a line is drawn as thin fills.

One menu redraw in the emulator used about 125 bitmaps (character shapes and icons), 13 copies and one fill. When the
drawing is ready, it asks the display task to show the new buffers. With display sync enabled, the GUI update waits for
the next live-view frame. The display controller applies plane changes at a frame boundary, so the overlay never changes
partway through a frame. How the GUI draws diagonal lines is still open.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| 2D engine | registers 0x9c100000: list base +0x18, start +0x24, status +0x04 | [code] |
| commands | 0x10 fill, 0x20 copy, 0x30 bitmap, 0x40/0x41 palette, 0x60 bitmap 2, 0xff end | [code] (om-emu) |
| drawing library | `osddraw` 0x60c1xxxx; dot 0x60c1f04c, line 0x60c1f13e, rect 0x60c1f252, bitmap 0x60c1f466, font 0x60c1fb0a | [code] |
| show the new buffers | `gpiUpdateDisplay` 0x60c9588b, waits for the next live-view frame with display sync enabled | [code] (om-emu) |
| a menu redraw | ~125 bitmap + ~13 copy + 1 fill | [code] (om-emu run) |

*The 2D draw engine in the firmware.*

Sources: [graphics pipeline: GUI drawing](../hardware/graphics-pipeline.md#osd-drawing-engine).
</details>

## 4. Screens, widgets and pictures

Above the drawing library sits the GUI framework. Every screen (a menu page, the shooting screen, an editor) is an
object made from a table. The screen has a list of **child widgets**, and each child is described by a fixed record
(its class, its rectangle for each screen layout, and what it shows). Two widget classes do most of the work:

- **Picture widgets** show one of a few stored pictures. They have **up to eight states**, one picture each, and the
  screen's redraw code picks the state and shows or hides the child.
- **Text widgets** show strings from the language table.

Many things that look like text are pictures. Examples include slider digits and signs and the labels beside the colour
wheel. Pictures are stored in the graphics block of the firmware, compressed as runs of palette colours, and found by
number through a table.

Screens are found by id through a hash table with free slots, so a new screen is a new row plus a small constructor.
Keys reach the screen as events, and the screen's controls decide what each key does.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| screen table | hash 0x60eb8690, 512 slots, 298 used; lookup 0x60cb467a | [code] |
| child records | 88 bytes: class, rectangles for the 640 and 720 layouts, picture list per state | [code] + [emu] |
| show/hide, pick state | 0x60dfcd4e(child, 0/1) / 0x60dfcd72(child, n) | [code] + [emu] |
| picture widget states | 8 at most (cached at object +172) | [camera] |
| picture lookup | 0x60c934bb; header {14, w, h, 8, 0, size, data, 7}; stream at header + 24; 4-bit runs or packed 12-bit tokens | [code] |

*Screens, widgets and pictures in the firmware.*

Sources: [profile editor](../features/pen-f-profiles.md#on-camera-editor), [settings and menus](settings-and-menus.md),
[OSD picture formats](../hardware/osd-drawing.md#pictures).
</details>

## 5. The c3d layer

The stock Color Creator wheel comes from c3d, a separate drawing task. Its vector GPU draws with **OpenVG**, a
standard interface for paths, paints and images. **EGL** sets up the drawing surface. The library also includes
extensions from the GPU maker, DMP.

1. The GUI asks the background controller to start a **draw kind**, which selects the renderer for a particular tool.
2. c3d takes a work buffer, loads the kind's **texture sheets** (its artwork) and sets up the surface. The c3d
   execution task owns that surface and its OpenVG context.
3. When the editor sends new values, the renderer draws into one of two 256 × 256 buffers for the wheel. Each pixel
   stores alpha first, followed by three colour bytes. Art Filter selection and the scene screens use a surface of
   720 × 480 instead.
4. The c3d execution task passes the buffer and layout to the display task, which positions the wheel on IMG2, the
   second image plane. [Layer on the screen](../hardware/c3d-gpu.md#layer-on-the-screen) follows that hand-off. A
   frame-done message lets c3d answer the GUI after a draw.
5. When the editor closes, the GUI sends an end request and c3d releases the work buffer.

The GUI waits for c3d's reply before it can handle the next input. [Using the vector GPU](vector-gpu.md) covers the
drawing context and the parts of the GPU command format that remain open.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| OpenVG + EGL library | 95 `vg*` names, DMP extensions, no shader names | [code] |
| start / update / end | background controller API 0x10308 / 0x10301 / 0x10313 → c3d mailbox 0x60041054 | [code] |
| draw dispatcher | 0x60c25ed9, nine draw kinds, five with stock drawing code | [code] |
| work buffer | by draw kind (table 0x60e55a94); our profile wheels need 10-12 MB | [camera] |
| texture sheets | block 2 graphics groups, loaded at start (0x60c27449); pixel order is the GPU's own, copied as bytes | [code] |
| draw buffers | 256 × 256 × 4 bytes, alpha first | [camera] |
| debug | user shell `c3d dbginfo` / `c3d dbgall` | [camera] |
| the GPU's registers and command format | DMP SMAPH-F at 0x9c200000, command lists at +0x10d0; [list format](../hardware/c3d-gpu.md#list-format) read, register meanings partly inferred | [code] + [inferred] |

*The c3d layer in the firmware.*

Sources: [graphics pipeline: c3d and OpenVG](../hardware/graphics-pipeline.md#the-c3d-vector-engine),
[c3d display hand-off](../hardware/c3d-gpu.md#layer-on-the-screen),
[profile editor](../features/pen-f-profiles.md#on-camera-editor).
</details>

## 6. Layer composition

The layout tells the display task which GUI layers stay enabled and where to place the c3d buffer. The stock Color
Creator layout keeps the GUI overlays above the wheel. Without that layout setup, the renderer can finish a wheel in
memory while IMG2 stays off.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| layout calls | display API 0x10035 (even layouts, with GUI buffers) / 0x10043 (odd layouts) | [code] |
| layout per draw kind and device | table 0x60e57198, 240 bytes per kind | [code] |
| Color Creator | layout 4, GUI layers on | [camera] |
| `disp get` shows which planes are on | user shell | [camera] |

*Layer composition in the firmware.*

Sources: [profile editor](../features/pen-f-profiles.md#on-camera-editor).
</details>

<span id="7-proven-methods"></span>

## 7. Methods tried

| goal | way | status |
|---|---|---|
| add a screen | new row in the screen table, a copied constructor and child list | camera |
| add an icon, a label or a digit | a picture widget child with up to eight states, using stock or own pictures | camera |
| new label text that is a picture | hook the picture lookup and serve your own picture | camera |
| a slider | the stock slider pictures as children, one marker per value | camera |
| lines and boxes on the shooting screen | the drawing library's line and rectangle in the GUI redraw path | drawn in om-emu over a stand-in picture; camera check pending |
| run an existing wheel renderer | start the draw kind, size the work buffer, load its sheets, pick the layout | camera |
| draw your own vector graphics with OpenVG | supply a renderer for a draw kind whose stock renderer is empty | drawn through the emulator stand-in; camera check pending |

*Drawing methods tested on the E-M5 III with test firmware or in its emulated environment.*

Sources: [profile editor](../features/pen-f-profiles.md#on-camera-editor), [OSD drawing](../hardware/osd-drawing.md),
[c3d GPU](../hardware/c3d-gpu.md), [vector GPU emulator tests](vector-gpu.md#5-emulator-testing).

## 8. Example: the profile editors

We added Color and Mono Profile editors to our E-M5 III with test firmware based on stock 1.7. In them, c3d draws the
wheel and ordinary picture widgets draw the side bar, labels and sliders. The editors reuse the Color Creator screen
design under a new screen ID, with separate draw kinds for the two wheels.

Each wheel needs 10 to 12 MB of working memory for its renderer and artwork. The original table allowed 6 to 7 MB
for those kinds. With enough memory, the wheel drew into its buffer, but the GUI still skipped the display setup for
kinds that stock screens never request. Enabling that setup let IMG2 show the wheel beneath the side bar.

The labels and slider digits use picture widgets. A widget caches up to eight pictures, one per state. When a digit
widget with twelve states reached the ninth value, the camera reset. The emulator read zeros and kept running.

The emulator runs the GUI and the 2D engine well. For these editors we used a patched version that shows the wheel's
plane and draws it with a stand-in for the GPU. om-emu now has [its own model of the
GPU](../hardware/c3d-gpu.md#the-gpu-model-in-om-emu), checked with stock Color Creator only. Anything that depends on the
real GPU or live view still needs the camera.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| editor screen | 0x6110, cloned from Color Creator 0x6081 | [camera] |
| profile wheel renderers | test firmware supplies renderers for the two stock placeholders | [camera] |
| display setup for the profile draw kinds | GUI skipped setup until test firmware enabled it | [camera] |
| eight-state limit | 0x60cc9888 reads +172 + 4 × state | [camera] |

*The profile editors on our E-M5 III.*

Sources: [profile editor](../features/pen-f-profiles.md#on-camera-editor).
</details>

## Our features

- **The Color and Mono Profile editors** use both systems. c3d draws the wheel, and picture widgets make the side bar,
  labels and sliders.
- **The dev settings page** is an ordinary GUI list page, drawn by the stock list view.
- **The Live ND test port** averages raw frames before stock preview processing, changing the picture on the first
  image plane. See [Live ND changes](live-view.md#live-nd-changes).
- **Planned overlays** (frame lines, focus or motion markers) would use the drawing library on a GUI layer.

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P5 and 16 other cameras. [All cameras](../bodies/cameras.md).*



| step | E-M5 III 1.7 | OM-5 1.2 | E-M1 III 1.6 | OM-5 II 1.1 | OM-1 1.9 | PEN-F 3.1 | other projects |
|---|---|---|---|---|---|---|---|
| `osddraw` drawing library | yes | name found | name found | name found | name found | name found | — |
| c3d task | yes | name found | name found | name found | name found | name found | — |
| OpenVG library | 95 names | name found (94) | name found (94) | name found (94) | name found (95) | **different**: 8 names, older | — |
| profile wheel renderers | placeholders | **different**: none | yes, but no stock screen found that reaches them | **different**: none | close relatives | older version | — |
| profile editor screens | none | none | none | not checked | not checked | **yes**, the only one found in this comparison | — |
| profile wheel artwork (texture sheets) | none | not checked | placeholders | not checked | not checked | yes | — |

*Each step checked on other bodies' firmware.*

In the first three rows, "name found" means the name is in that firmware. The code itself was not compared for this table.

The last three rows are about the Color and Mono Profile editors. Stock Color Creator is on the OM-5 and OM-5 II too,
and draws there in om-emu ([draw kinds by camera](../hardware/c3d-gpu.md#other-cameras)).

Sources: [graphics pipeline](../hardware/graphics-pipeline.md), [profile editor](../features/pen-f-profiles.md#on-camera-editor),
[body comparison](../bodies/comparison.md).

## Further reading

- [Graphics pipeline](../hardware/graphics-pipeline.md) has the reference notes behind every section.
- [Using the vector GPU](vector-gpu.md) covers the c3d layer's processor in depth.
- [Drawing your own graphics](drawing-your-own.md) shows how to draw boxes, text and pictures on the GUI layers.
- [Profile editor](../features/pen-f-profiles.md#on-camera-editor) describes the editors built in section 8.

## History

- 2026-12-29: corrected. The guide said the GPU's commands weren't decoded. We can read the list format, and some
  register meanings are inferred. The 10 to 12 MB work buffer is for our profile wheels.

