# Drawing your own graphics

<!-- house style -->

*New to these guides? Read [Drawing to the screen](drawing-to-the-screen.md) first.*


Open the E-M5 III shooting screen and the focus frame and grid sit over the preview. They are drawn into GUI
overlays, so the camera can move or clear them without changing the preview pixels. On the emulated shooting
screen running stock 1.7 firmware, the same drawing calls can put a box and a label into a spare overlay.

## Key points

- Drawing calls queue work for the 2D engine. The display update makes the resulting buffers visible.
- Each overlay pixel selects a palette entry. A screen change can replace the palette and change what that pixel looks
  like.
- Your drawing disappears when the GUI redraws that buffer, so it must be drawn again.
- The direct drawing examples ran in om-emu with stock 1.7 firmware. Their timing and behaviour on the camera are
  still open.

## Overview

Choose an overlay buffer the current screen leaves available, then pick a palette entry that is visible in that
layout. Open a draw batch, fill a small rectangle, close the batch and request a display update. Once the box
appears, open a new batch for a label or picture. If a redraw clears the box, add the drawing to the screen's
redraw path so it returns with the rest of the interface.

Three rules matter throughout. A pixel is a palette number, not a colour. Nothing shows until the display update. The
engine has no diagonal line, curve or circle, so build those from dots or short bars.

## 1. Draw batches

A batch starts with `drawOsdStart`. The calls inside it queue requests for shapes, pictures or text. At
`drawOsdEnd`, the drawing library turns the requests into engine commands and starts the 2D engine. Then
`gpiUpdateDisplay` asks the display task to show the chosen buffers. With display sync enabled, the GUI update
waits for the next live-view frame. The controller latches the new plane settings at a frame boundary so the
buffer does not change partway through a scan.

Calls outside a batch are refused, and so is a second start while a batch is open. The GUI draws through the same
bracket, so draw from the GUI task (a screen's redraw handler or a GUI timer), not from an interrupt.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| start / end | `drawOsdStart` 0x607f6de0 / `drawOsdEnd` 0x607f6e55 | [code] + [emu] |
| show | `gpiUpdateDisplay` 0x60c9588b; d0 0 selects the current index, nonzero selects index xor 2 | [code] + [emu] |
| refused outside the bracket | queue 0x60c1db46, error 303 | [code] + [emu] |

*Draw batches in the firmware.*

Sources: [OSD drawing](../hardware/osd-drawing.md#the-draw-calls).
</details>

## 2. Layers and buffers

On the E-M5 III, the GUI has three layers, each with four 896 × 600 buffers and one byte per pixel. The rear screen shows a
720 × 480 window. The default layout puts layer 2 above layer 1 above layer 0, with the live picture below
them. A screen with a c3d wheel puts it on the second image plane, beneath the GUI overlays in the tested layout.

- **Layer 1** carries most of the icons, menus and shooting information.
- **Layer 0** carries dimming boxes and can be empty.
- **Layer 2** is empty on the emulated shooting screen, which makes it a place to try an overlay there. Check who
  owns it on the screen you are drawing into before clearing it.

Each draw call takes a **vinfo**, a record that describes the destination buffer's address, format and dimensions.
Select the record for the buffer you intend to change. Six order codes restack the GUI layers. We've seen all
six only in the emulator. On the camera we've seen the GUI over the wheel, which doesn't tell us the order of the GUI
layers.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| buffer records, 16 bytes {address, format, …, width 896 at +8, height 600 at +10} | layer 0: 0x621d9674 + 16 × buffer; layer 1: 0x621d96b4 + 16 × buffer; layer 2: 0x621d9634 + 16 × buffer | [code] + [emu] |
| layer order | `GPISetOsdOrder` 0x60c95b1b, codes 0-5; default 3 (2 over 1 over 0) | [code] + [emu] |

*Layers and buffers in the firmware.*

Sources: [OSD drawing](../hardware/osd-drawing.md#the-three-gui-layers).
</details>

## 3. Colours and transparency

The low seven bits of each byte select one of 128 palette entries. An entry holds brightness and colour (YCbCr)
and an opacity from 0 (invisible) to 31 (solid). Drawing with entry 127 clears the overlay pixels to transparent.

Opacity blends a layer with the layers under it, not with what you drew earlier on the same layer. A half see-through
box drawn over another box on the same layer replaces those pixels.

The GUI loads a fresh palette for each kind of screen (shooting, menus, playback, Super Control Panel), so a colour that
is white on one screen can be something else on another. You can set your own entries with `GPISetPalette`. Pick entries
the current screen does not use. On the shooting screen, setting layer 1's entries 120 to 126 also recoloured the AF
frame and the grid lines, because they use those entries. `GPISetPalette` accepts only the first 32 entries on layer 0
and the first 64 on layer 2. On layer 1 it accepts all 128. A palette change reaches the controller on the next display
update.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| set entries | `GPISetPalette` 0x60c94f90: d0 first, d1 count, a1 array of 0xAARRGGBB (alpha stored as alpha >> 3) | [code] + [emu] |
| settable entries per layer | table 0x60ea5c78: 32 / 256 / 64 | [code] + [emu] |

*Palette calls in the firmware.*

Sources: [OSD drawing](../hardware/osd-drawing.md#colours-and-transparency).
</details>

## 4. Shapes

- **Box.** `gpiDrawOsdRectangle` fills a box with one palette index.
- **Line.** `gpiDrawOsdLine` takes the same arguments and also fills a box. A horizontal line is a box one pixel high.
- **Dot.** `gpiDrawOsdDot` sets one pixel.
- **Curves and circles.** Compute the points yourself and draw dots, or short bars for thick lines. A sine curve of
  150 dots drew cleanly in the emulator. For smooth edges, the c3d vector path is a separate option. Its renderer
  draws into a surface owned by the c3d execution task. See [Using the vector GPU](vector-gpu.md).
- **Copy.** `gpiDrawOsdBlockCopy` copies an area from one buffer to another, which is how you save and restore what was
  under something you draw.

The E-M5 III's 896 × 600 buffer size describes storage. The GUI checks shapes against its 800 × 1200 drawing canvas, which
spans two buffers. After adding the draw offset, the right and bottom edges must satisfy `x + width ≤ 800` and
`y + height ≤ 1200`. Keep the shape within the visible window if you want the whole thing on screen.

<details><summary>Where in the firmware</summary>

| call | address | arguments |
|---|---|---|
| `gpiDrawOsdRectangle` | 0x60c952fb | d0 x, d1 y, a1 width, a0 vinfo; stack: height, colour, layer |
| `gpiDrawOsdLine` | 0x60c951f0 | as the rectangle |
| `gpiDrawOsdDot` | 0x60c95123 | d0 x, d1 y, a0 vinfo, a1 colour; stack: layer |
| `gpiDrawOsdBlockCopy` | 0x60c9540a | d0 source x, d1 source y, a0 source vinfo, a1 target vinfo; stack: width, height, target x, target y, layer |

*The shape calls and their arguments. All [code] + [emu].*

Sources: [OSD drawing](../hardware/osd-drawing.md#the-draw-calls).
</details>

## 5. Pictures

The camera has about 8,000 stored pictures, including screen icons. You draw one with
`gpiDrawBitmap`, at any position on a layer.

To find a picture, start from the stored table base and look up the slot at base + 4 × picture number. The
slot holds a pointer to the 24-byte picture header. Pass header + 24 to the draw call. That points at the picture
stream, which starts with its own dimensions.

You can also pass a colour table, which swaps each of the picture's colours for a palette entry you choose. Mapping
every colour to white makes a silhouette. Remapping lets the GUI reuse an icon for its normal, selected and disabled
appearances.

Pictures are stored in one of two compressed formats. Both start with a four-byte stream header. It stores height minus
one and width minus one in 12 bits each, followed by the format byte.

- **4 bit** (format 0x0a). Each byte is one run of pixels. The top four bits pick one of 16 colours, and the bottom
  four give the run length minus one. Add one to this low nibble to get 1 to 16 pixels. A run never crosses the end of
  a row. Large plain shapes, such as the grid behind the tone curve, use this format because long runs pack well.
- **12 bit** (format 0x0b). Small tokens are packed five to a 64-bit word. Detailed icons, such as the "640" icon,
  use this format.

The colour table is optional. The tone-curve grid is drawn without one, so its colour numbers 0 to 15 go straight
into the layer and pick the layer's first 16 palette entries.

To make your own 4-bit picture, cut each row into runs of at most 16 pixels, one byte per run, then put the four-byte
stream header and the 24-byte picture header in front. Pictures of our own have shown on the camera through [picture
widgets](drawing-to-the-screen.md#7-methods-tried). We have no recorded test of one passed straight to `gpiDrawBitmap`, in the emulator
or on the camera. [Drawing on the GUI layers](../hardware/osd-drawing.md#pictures) has the details.

The om-emu version we used in November 2026 skipped 4-bit pictures that arrive without a colour table, so we patched it
to draw the stock grid. Newer versions draw such pictures themselves.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| `gpiDrawBitmap` | 0x60c95576: d0 x, d1 y, a0 vinfo, a1 header + 24; stack: 0, 0, 0, colour table or 0, layer | [code] + [emu] |
| picture table | table base stored at 0x61eb7628; slot at base + 4 × number holds the header pointer (lookup 0x60c934bb) | [code] + [emu] |

*Picture calls in the firmware.*

Sources: [OSD drawing](../hardware/osd-drawing.md#pictures).
</details>

## 6. Text

`DrawText` is the function the menus use. It takes a style (colour, edge colour, alignment), a string in UTF-16 and a
box, and draws the string in the camera's own antialiased font. Given the GUI's menu text context, it draws on
layer 2. Four lines of custom text drew on the emulated shooting screen this way.

Two things to know. The font's edges use a run of palette entries next to the colour you choose, so on layer 2 some
colours come out with odd fringes. Colour 5 drew with clean edges in that setup. The tested accented characters and
arrow (Ä, ß and →) did not draw with the loaded English font. Text in other scripts needs the matching language font
loaded.

Under `DrawText`, each character’s drawn shape, or glyph, goes into a cache and is drawn with `gpiDrawCharactor`, one
call per character. Use `DrawText`. The per-character call needs a cached glyph.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| `DrawText` | 0x60c89f5b: d0 style, d1 string, a0 text context, a1 box {x0, y0, x1, y1}; native frame [d2,d3,a2,a3] 252 | [code] (om-emu's E143 map) + [emu] |
| style, 24 bytes | colour, 0x10, 0x10, horizontal and vertical alignment bytes, margins at +14, edge colour at +22 | [code] (om-emu) + [emu] |
| menu text context | 0x621fd480 (draws on layer 2) | [emu] |
| one character | `gpiDrawCharactor` 0x60c95682 | [code] + [emu] |

*Text calls in the firmware.*

Sources: [OSD drawing](../hardware/osd-drawing.md#text).
</details>

## 7. Animation

For animation, draw the next frame into a buffer that is off screen, then ask the display task to show it. When
reusing a buffer, erase the shape at its old position in that buffer with entry 127 or copy back the saved
background. Drawing and showing alternate buffers is called **double buffering**.

On the emulated shooting screen, the current buffer index is 0 and its partner is 2. The flip selects the
partner by applying `index xor 2`. The update switches all three GUI layers together, so check that each layer's
paired buffers hold the intended content before flipping. With display sync enabled, the update waits for the
next live-view frame. A GUI timer can schedule redraws. The rate the drawing path can sustain on the camera is
still open.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| double buffering on layer 2 | buffers 0 and 2, `gpiUpdateDisplay` 0 / 1 | [emu] |
| GUI timers and redraw requests | timers 0x60e1cc60, redraw 0x60c8799f | [camera] (looks) |
| flip latches at the next frame | display commit command 17 | [code] + [inferred] |

*Animation in the firmware.*

Sources: [OSD drawing](../hardware/osd-drawing.md#showing-it-double-buffering-and-animation).
</details>

## 8. Touch and buttons

Drawing a box and a label on layer 2 gives you the visible part of a button. Whether it responds to a touch
depends on the screen's handler.

The E-M5 III's [panel controller](../hardware/small-devices.md#where-gestures-are-decided) recognises gestures
and reports up to two points to the touch task. The driver filters the events and passes on one point in
720 × 480 screen coordinates. GUI message 107 carries that point and the kind of event (touch, long touch,
release, tap, double tap, slide or flick).

In om-emu, posting a touch at the Wi-Fi icon on the shooting screen lit its box. In the test profile editor the
[touch handler](../hardware/osd-drawing.md#touch) object was null, so the GUI dropped message 107 before any
screen code ran. Whether the panel driver keeps reporting touches while a menu is open is still unknown.

On the shooting screen the handler routes the point to the screen's list of touch areas. Each area has a
rectangle and an action number. A hit sends the action on. For a button on a screen that uses this filter, an
area entry lets the GUI do the hit test. A screen with its own touch handler can check the point against the
box itself. Keys and dials (UP, DOWN, OK and the two dials) arrive separately as control events.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| post a touch | `sendEvent` 0x60d539e0(a0 0, a1 {107, 0, kind, x, y, 0, 0, 0}); kinds 1-7 | [code] + [emu] |
| touch filter | 0x60e2dbed; area lists through 0x6110e548; area = {x, y, w, h, hit test or 0, action} | [code] |
| touch driver | init 0x60197420, task 0x60197536, open 0x6019779c, gesture mask 0x60197925 | [code] (om-emu facts) |
| key and dial events | UP 0x9004, DOWN 0x9006, rear dial 0x9031, front dial 0x9032 | [camera] (looks) |

*Touch and key input in the firmware.*

Sources: [OSD drawing](../hardware/osd-drawing.md#input).
</details>

## 9. Emulator testing

om-emu can call the firmware's drawing functions and capture the resulting screen. Our small Python driver for om-emu
opens a batch, submits the drawing, ends the batch and updates the display before taking a screenshot.

<p class="shot">
<a href="../images/own-2d-overlay.webp"><img src="../images/own-2d-overlay.webp" alt="Our own overlay on the shooting screen" width="480"></a>
</p>

*An overlay drawn with the camera's own GUI calls: a text box, a tone curve, a histogram and a dial. Emulator screenshot.*

The November version of om-emu left the E-M5 III's live view and image planes out of its picture. We patched it to show
IMG2, and a JavaScript OpenVG stand-in let Color Creator redraw its wheel or run a custom renderer. A separate mode
captured native commands without drawing them. [Newer versions](../hardware/graphics-pipeline.md#om-emu-since-then) can
show the image planes, a scene you supply in place of live view and, as an option, Color Creator through a model of the
GPU. They don't model the sensor, and the real GPU may draw differently.

A screenshot shows what the emulator drew. Engine timing and how an overlay shares the real camera's redraw path still
need camera checks. The picture widgets in the profile editors, by contrast, have run on the camera ([Drawing to the
screen](drawing-to-the-screen.md#8-example-the-profile-editors)).

## 10. Limits

- Three GUI layers, four buffers each, 8-bit storage and 7-bit palette indices. Layers 0 and 2 accept fewer custom
  palette entries.
- No diagonal, curve or circle primitive.
- No blending inside a layer.
- Palettes change with the screen, so your colours can change under you.
- Text only in the loaded language font.
- Updates at most once per display frame.
- Drawing done once is not kept. When the screen redraws itself (on a timer, a key or a status change), its next
  update replaces your drawing. In one emulator test, a panel on the profile editor was gone 300 ms later. Draw from
  the screen's own redraw path, or draw again after each GUI update.

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P5 and 7 other cameras. [All cameras](../bodies/cameras.md).*

| step | E-M5 III 1.7 | OM-5 1.2 | OM-5 II 1.1 | OM-1 1.9 | E-M5 II 4.1 | PEN-F | E-M5 (Mark I) 2.3 |
|---|---|---|---|---|---|---|---|
| boxes | 3 layers drawn | 3 layers drawn (rect 0x60d52e49) | 3 layers drawn (rect 0x60d54d22) | layer 0 seen | 3 layers drawn (rect 0x60baf748) | 3 layers drawn (rect 0x60bccf1b) | emulator unavailable |
| start / end bracket | used for drawing | used for drawing | used for drawing | used for drawing | used for drawing | used for drawing | names found in firmware |
| update call | used for drawing | used for drawing | used for drawing | used for drawing | draw into the shown buffer | draw into the shown buffer | not checked |
| pictures, text, touch | exercised in om-emu | not checked | not checked | not checked | not checked | not checked | not checked |

*Drawing and display checks in om-emu, with firmware name checks identified separately.*

Sources: [OSD drawing on other cameras](../hardware/osd-drawing.md#other-cameras).

## Credits

The emulator is om-emu, by the om-emu contributors (MIT licence). Its notes on the OM-1's text, touch and display paths
gave us the names and the shape of the text and touch calls, which we then found on the E-M5 III. The picture format and
the palette lessons come from our looks editor work.

## Further reading

- [Drawing on the GUI layers](../hardware/osd-drawing.md) has the reference notes behind every section.
- [Drawing to the screen](drawing-to-the-screen.md) explains the hardware these calls drive.
- [Using the vector GPU](vector-gpu.md) covers smooth shapes on the c3d layer.
- [Graphics pipeline](../hardware/graphics-pipeline.md) describes the whole display path.

## History

- 2026-12-29: corrected. The guide said the camera had confirmed the default order of the GUI layers. We've only seen
  the GUI over the wheel there. We also overlooked the camera test that showed a custom picture through a picture widget.
- 2026-12-29: dated the emulator limits to the version used in the tests.

