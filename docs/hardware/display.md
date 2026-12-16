# Display and live-view frames

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-13.*

In one of our [subject detection tests](../features/subject-detection-older-bodies.md#display), the detector found
the bird, but the boxes we drew on the rear screen sat too far towards its tail. We'd scaled the boxes to fit
the whole picture the detector saw. Comparing that picture with a photograph of the screen, we found the screen
showed roughly the middle 81% of its width, shifted down a little. This was on our E-M5 III using XF2 test
firmware.[^cam2]

The display controller (VSC) can show a rectangular window onto a larger picture in memory. Could that account
for the missing edges? In two later tests the live picture and the display window had the same size and started
in the same place. The window took in the whole live picture. If the settings matched the first test, the crop
had happened earlier, between the detector's picture and the one supplied to the display. We haven't located
that step.[^cam3]

[Live-view address](#live-view-image) · [Row spacing](#row-spacing) · [Histogram](#histogram) · [Address reference](#address-reference)

<span id="summary"></span>

A copy of the live picture would let us compare the two views without photographing the screen. On the E-M5 III
running firmware 1.7 we found where the driver saves the address it requests for the picture. In a separate test,
our [first attempt to sample pixels](#the-live-view-probe-builds) reset the camera. We haven't verified the saved
value on the camera or established that the CPU can safely read pixels there.[^fw5][^cam1]

Menus, icons and focus boxes come from [separate layers](graphics-pipeline.md#overview). The controller combines
them with the live picture as it drives the screen. It also measures the processed picture for the histogram and
marks highlights and shadows after picture mode and gamma.[^fw1] Stock live view measures brightness in two areas.
Picture review measures brightness, red, green and blue in turn.[^fw4]

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P5, E-PL9 and E-M1 II. [All cameras](../bodies/cameras.md).*

## Display controller (VSC)

Addresses here are for E-M5 III 1.7 block0 (base `0x60021020`). Offsets are per channel. The
[VSC register map](vsc-display-controller.md) gives the fields and writers for gamma, zebra, peaking and
the colour blocks, with comparisons across bodies.[^fw3]

The display driver is in section 1, which is always loaded early. It has a request switch for the `DISP_*` requests,
`display_update` and `display_update_through_image`.[^fw1]

The VSC registers start at `0x9c000000`, with `0x4000` bytes per channel. There are two channels. Channel 0 is the rear
screen (TFT) or the electronic viewfinder (EVF), and channel 1 is HDMI. A selector function picks the channel.[^fw1][^fix1]

### Live-view image

On E-M5 III 1.7 the live-view update saves the last address it requested for the first image plane (IMG1) at
`0xa26538c4 + ch × 0xe28` in RAM. Use channel 0 for the rear screen or EVF and 1 for HDMI. This value can point
partway into a buffer or be zero. It hasn't been checked on the camera.[^fw5]

> [!WARNING]
> Keep pixel reads and extra calls out of the display-update hook. Either could have caused the
> [probe reset](#the-live-view-probe-builds).[^cam1][^inf1]

Olympus calls live view the “through image”. The [live-view builders](../guides/live-view.md#4-the-picture-on-screen)
supply the picture's base address at offset `+4` in the request. For each active display,
`display_update_through_image` can pass that address on unchanged or add a crop offset that depends on the
pixel format. Neither path copies pixels.[^fw5]

**A zero request switches off IMG1.** For a nonzero address, `display_vscdrv_update_set_through_addr`
writes the address to DMA9 (`+0x38`). For zero it clears the IMG1 enable bit (DMA7 bit 5) and leaves DMA9
alone. The caller saves zero in RAM. A register dump can therefore give you a perfectly plausible old address
for a disabled plane. We haven't identified a camera operation that sends zero to this routine.[^fw5][^fw6]

There are two places you might look for a separate colour address. They have different rules.

- **DMA10 (`+0x3c`).** On the two-plane path the first address is for brightness (Y). The setter writes the
  colour (C) address to DMA10 only for request format 2 with both addresses nonzero.[^fw5] In om-emu,
  [Color Creator uses the same register for its wheel](graphics-pipeline.md#showing-the-c3d-layer-in-om-emu)
  on IMG2.[^emu1] Neither observation establishes which layout ordinary live view uses in each mode.
- **The next RAM word** (four bytes after the word at `0xa26538c4 + ch × 0xe28`). In the live-view update only a device mask with
  the HDMI flag (`0x4`) can change it. Format 2 saves C even if either address is zero. A switch from format
  2 to 1 clears the word. Other updates, including the rear screen or EVF alone, leave its old value in place.[^fw5]

### Row spacing

Suppose a picture in memory is 100 pixels wide and 80 high and you want a square crop. Leave ten pixels out
on either side. Counting from zero, the first visible pixel is number 10 and the one directly below it is
number 110. You have to pass all 80 visible pixels, ten on the right and another ten on the left of the next
row. With the rows packed together, that step, the **stride**, is 100 pixels.

The E-M5 III controller measures stride in blocks of 64 bytes. With the HDMI flag clear, `vscdrv_image_init`
at `0x60043748` puts `0x3c` into DMA15 (`+0x50`), the IMG1 stride register. That's 60 blocks, or 3840 bytes.
DMA21 (`+0x68`) separately sets how much of each line to read.[^fw6]

One of the [sizes in the frame records](../guides/live-view.md#3-from-raw-frame-to-picture) is 720 × 480.
At two bytes per pixel, the initial stride would allow 1920 pixels per row. Advancing by the visible width
alone would move us 1440 bytes, a full 2400 bytes short of the next row. That's an example of why we need
both numbers. We haven't confirmed the pixel format or measured the stride for that picture.

### Histogram

The display controller counts one channel at a time after picture mode and gamma. `hist_prm_set` sets up the
measurement. At `DISP_HISTOGRAM_CALC_END`, `hist_get_calc_result` reads the packed counts at `+0x2c00`.[^fw1][^fw4]

- **Channel.** The driver numbers Y, R, G and B from 1 to 4. It subtracts one before calling
  `display_vscdrv_hist_targetelement_set` to write bits 24–25 at `+0x248`.[^fw4]
- **Mode.** The [driver request](../features/histogram.md#channels) has five buffer addresses. In continuous mode
  (1), live view alternates between the main and sub-area Y buffers. In single-shot mode (3), the driver takes
  the first non-zero main address in Y, R, G, B order. Picture review starts four separate calculations
  (`Disp_Start_Histogram_Calculation Y/R/G/B`).[^fw4]
- **Bin count.** The driver limits requests to 32–128. The [VSC register map](vsc-display-controller.md#histogram)
  explains the setup codes and packed reads.[^fw4]
- `disp dl hst` only sets the histogram debug level. `disp histogram` and `disp hst` are empty stubs in this build (see
  the [VSC register map](vsc-display-controller.md#console-commands)).[^fix3]

Other interfaces also expose colour channels.[^fw2]

- A `GET_HISTOGRAM` command takes colour 0 = `YRGB` or 1 = `ONLY Y`, and a resolution (32 or 128).
- Playback over the communication API has `OlyHfwOpePlyCom::getHistogram` with r/g/b channel states.

The OM-5 1.2 and OM-1 1.9 firmware contains similar histogram strings and code paths.[^fw2] These alone
cannot tell us which channels either camera measures in live view.[^inf2]

### Highlight and shadow, and peaking

`display_vscdrv_set_hi_sh` sets the highlight and shadow warning in hardware. The firmware's own register-name
table puts HILIGHT1-4 at `+0x250` to `+0x25c`.[^fw1][^fix2] The thresholds are in
HILIGHT2, the colours in HILIGHT3/4, the window in AREA28-30 and the on bits in HILIGHT1. It is a two-level zebra unit
(see the [VSC register map](vsc-display-controller.md#highlight-and-shadow-zebra)).[^fw3]

For focus peaking (`[EGPK]`), `set_peak_ctrl` enables the edge detector and `set_peak_area` selects its window.
The [peaking registers](vsc-display-controller.md#peaking) include the coefficients written by
`set_peaking_edge_detect`.[^fw3]

A live-view request with peaking enabled calls `set_peaking_thresh` for the chosen level and magnification,
then `exe_peaking`, which calls `set_peak_color_palette`. Switching peaking off also calls `exe_peaking` but
leaves the threshold alone. If peaking is already off, another off request skips both routines.[^fw7]

### Register names

The firmware carries a 422-entry table of VSC register names, copied to RAM at boot (`boot_copy_callback_tables`). The
word index × 4 is the byte offset.[^fw1] Some useful ones follow.

- DMA7 `+0x30` controls the planes. The [live-view setter](#live-view-image) writes DMA9 `+0x38` for nonzero
  IMG1 and DMA10 `+0x3c` for C only with format 2 and both addresses nonzero. In Color Creator in om-emu,
  DMA10 holds the IMG2 address.[^fw5][^emu1]
- HIST1-3 `+0x244` to `+0x24c`, HILIGHT1-4 `+0x250` to `+0x25c`, AREA28-30 `+0x320` to `+0x328`.[^fw1]
- Don't read INTST1 (index 5), INTST2 (`0xf1`) or SRAM1/2 (`0xeb`/`0xec`). Reading them has side effects.[^fw1]

**Which displays are active.** One RAM word holds the active displays, returned by a getter. The native register dump
reads channel 0 when mask & 3 and channel 1 when mask & `0xff000004`.[^fw1]

## OSD (the GUI layers)

The graphical user interface (GUI) draws menus and icons on three on-screen display (OSD) layers. A histogram
uses both sides of the display system. VSC counts the pixels in each bin, then the GUI draws the graph over
the picture.[^fw1]

`osddraw` sends FILL, COPY, BITMAP and LUT commands to the hardware drawing engine. The engine writes into OSD
buffers in DRAM. The GUI then [asks for a display update](graphics-pipeline.md#when-the-screen-updates).[^fw1][^fix1]

**The layers.** VSC planes OSD1, OSD2 and OSD3 read pools `0x0b00`, `0x0c00` and `0x0d00` respectively.
The [GUI calls those layers 2, 0 and 1](osd-drawing.md#the-three-gui-layers). Each pool has four
`0x83400`-byte buffers, 896 × 600 at 8 bits per pixel (stride 896). The GUI screen of 800 × 1200 spans two
buffers.[^fw1][^fix1] The GUI also sets up an RGB work surface (layer 3). The numbers above refer to the
three displayed layers with their [128-entry palettes](graphics-pipeline.md#osd-buffers-and-palettes).[^fw1]

**Drawing functions.** `osddraw` functions take one request-struct pointer in a0. They are init, exec_start, VRAM info
(by layer), **dot, line, rect, bitmap, font, copyFrame and copyAreaBlock**.[^fw1]

The SDK and GUI provide wrappers for these requests.[^fw1]

- `OSDControl::*` (SDK API): initOsdControl, drawLine, drawRect, drawBitmap, getVramInfo.
- GUI: `gpiDrawOsdLine`, `gpiDrawOsdRectangle`, `gpiUpdateDisplay`. `GPIInitPlatform` sets the GUI up.

Most GUI widgets use a graphics-context library. For example `guiDrawHistogram::draw_Histogram_Parts` draws the
histogram bars as rectangles.[^fw4]

The level gauge gets its data from `LevelCtrl::getSlope` → `OlyHfwOpeLevel::getSlope` (`Get_Slope_Roll_Pitch`).[^fw1]
The routine that draws the gauge isn't pinned yet.[^inf1]

The `disp` debug console command can already dump the OSD planes and VSC registers to the card (`OSD%d.RAW`,
`VSC_REG.bin`) and load test images (`C:\test.raw`).[^fw1]

<span id="other-frames-the-cpu-can-read"></span>

## Other picture buffers

A pool tells us how much space the firmware set aside. We still need to trace which picture it puts there.

- The face-detect input pool `0x2c00` holds 11 frames of 640 × 480 at 4:2:0 (`0x70800` bytes each). `face_dbg_*` loads
  `C:\BD_VGA.RAW` into it as a test input.[^fw1] That it carries live-view VGA frames in normal use is inferred.[^inf1]
- The display-size pools `0x0a00` (5), `0x0e00` (2) and `0x0f00` (3) each hold frames of 1920 × 1080 × 2 bytes. Which
  one normal live view uses isn't traced. The [saved address](#live-view-image) can include a crop offset.[^fw1][^fw5]

## Feature uses

A frame line needs only an overlay. A motion trigger would also need a safe way to read the picture.

- **Frame lines, trap-focus or motion markers.** Draw with `osddraw` line or rect into a GUI layer, from task context
  (never from an interrupt), after the GUI's own redraw so it doesn't wipe them.[^inf1]
- **“JPEG zebras”.** Retune the hardware highlight and shadow thresholds (HILIGHT2) and colours (HILIGHT3/4). The
  fields are in the [VSC register map](vsc-display-controller.md#highlight-and-shadow-zebra). In our
  [camera test](vsc-display-controller.md#camera-results) the camera kept rewriting the settings.
  The tested warning mode gave a flat fill. Whether the hardware can draw stripes is open.[^cam4] True raw zebras
  or a raw histogram still need raw sampling (our raw decoder).[^inf1]
- **Motion or lightning trigger.** Compare a sparse grid of Y values in the current live-view frame, frame by frame.[^inf1]

## The live-view probe builds

We wanted to measure the stride, identify the format and find out whether the CPU could read a frame and
how much time it would take. Our first probe was meant to sample a grid of points on each update. The camera saved
the arming shot and reset about 1 s later in live view, before another press of the shutter. We don't know
whether the probe finished reading even one grid.[^cam1]

- **The probe** used test firmware based on stock 1.7. The display-update hook was designed to log Y and C
  addresses, the active device and differences across a 32 × 32 grid of brightness samples for each frame.
  At each armed silent single shot it was to save the named VSC registers, 8 pool objects and 2 MB of the
  presumed Y plane to `LVPnn*.BIN` using the native card API (fopen, fwrite, fclose) from task context.[^fw1]
- **After arming**, the only change was the path through the hook inside `display_update_through_image`.
  It added uncached pixel reads and calls to get the tick count and context. Either could explain the reset.[^inf1]
- **The second probe** keeps the hook a pure copy and does all frame reading at the silent single, writing the log
  first.[^inf1]

> [!WARNING]
> Reading frame pixels or making calls inside the display-update hook is the prime suspect for a camera reset. Until
> this is disproved, the rule is no frame reads or calls in that hook.

## Further reading

- [Live view](../guides/live-view.md) is the gentler guide.
- [Graphics pipeline](graphics-pipeline.md) has the big picture, with a diagram.
- [VSC register map](vsc-display-controller.md) has every register and its writer.

## Address reference

E-M5 III 1.7 block0 addresses.

| item | address |
|---|---|
| VSC registers, channel 0 and channel 1 | `0x9c000000`, `+0x4000` per channel |
| channel selector | `0x6004404f` |
| DISP request switch | `0x6017f904` |
| `display_update`, `display_update_through_image` | `0x6018fe32`, `0x601907cb` |
| `display_vscdrv_update_set_through_addr` | `0x60194e50` |
| live-view DMA9 (nonzero IMG1 only), DMA10 (C for format 2 and both addresses nonzero, IMG2 in om-emu Color Creator)[^fw5][^emu1] | `0x9c000038 + ch × 0x4000`, `+0x3c` |
| last requested IMG1 address after any crop (may be zero, +4 may be stale) | `0xa26538c4 + ch × 0xe28`[^fw5] |
| next RAM word (may be stale) | `+4` from the IMG1 word. With HDMI flag `0x4`, format 2 saves C even if zero and a switch from 2 to 1 clears it. Otherwise unchanged.[^fw5] |
| IMG1 stride (DMA15), initialised by `vscdrv_image_init` | `+0x50`, `0x60043748` (initial `0x3c` × 64 bytes without HDMI)[^fw6] |
| IMG1 line read length (DMA21) | `+0x68`[^fw6] |
| `hist_prm_set`, `hist_get_calc_result` | `0x60193f6f`, `0x6019450a` |
| `display_vscdrv_hist_targetelement_set` | `0x60194425` |
| element check in the display layer | `0x6018e880` |
| driver element pick, state byte | `0x6018ebdb` to `0x6018ec42`, `0x62105acd` |
| `Disp_Start_Histogram_Calculation` | `0x608dc23b` on |
| `GET_HISTOGRAM` colour argument | `0x608244cc` |
| `display_vscdrv_set_hi_sh` | `0x60194665` |
| register name table, RAM copy | `0x60253888`, `0x61e8edc8` |
| active display word, getter | `0xa2653720`, `0x60041cab` |

*Display controller.*

| item | address |
|---|---|
| OSD draw engine | `0x9c100000` |
| OSD layer pools `0x0b00`, `0x0c00`, `0x0d00` | `0xafdf3000`, `0xafbe6000`, `0xaf9d9000` |
| `osddraw` init, exec_start, VRAM info | `0x60c1ede6`, `0x60c20032`, `0x60c1f01d` |
| `osddraw` dot, line, rect, bitmap | `0x60c1f04c`, `0x60c1f13e`, `0x60c1f252`, `0x60c1f466` |
| `osddraw` font, copyFrame, copyAreaBlock | `0x60c1fb0a`, `0x60c1fd5a`, `0x60c1feb5` |
| `OSDControl` initOsdControl, drawLine, drawRect, drawBitmap, getVramInfo | `0x607f4dfd`, `0x607f5544`, `0x607f5617`, `0x607f544a`, `0x607f5796` |
| `gpiDrawOsdLine`, `gpiDrawOsdRectangle`, `gpiUpdateDisplay`, `GPIInitPlatform` | `0x60c951f0`, `0x60c952fb`, `0x60c9588b`, `0x60c93eee` |
| graphics-context library | `0x60c80000` to `0x60c93000` (approximate) |
| `draw_Histogram_Parts`, its rectangle drawing call | `0x60e1ae5b`, `0x60c8ebd9` |
| `OlyHfwOpeLevel::getSlope` | `0x60860b34` |
| face-detect input pool `0x2c00` | `0xddf7b000` |

*OSD, GUI and frame pools.*

| item | address |
|---|---|
| probe hook in the display update | `0x60190ab1` |
| card API fopen, fwrite, fclose | `0x60631f63`, `0x60631fe8`, `0x60631f6c` |

*Live-view probe.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware, 2026-11-05.
[^fw2]: Read in the firmware, 2026-11-20. Stock block0 disassembly, with the OM-5 1.2 and OM-1 1.9 images for the shared code.
[^fw3]: Read in the firmware, 2026-11-22.
[^fw5]: Read in E-M5 III 1.7 firmware, 2026-12-14. Checked the crop path, address setter and caller in `display_update_through_image`, including the HDMI layout switch.
[^fw6]: E-M5 III 1.7 firmware trace documented 2026-12-15. IMG1 enable in the address setter and stride in [image initialisation](vsc-display-controller.md#driver-function-table). See also the [IMG plane registers](graphics-pipeline.md#showing-the-c3d-layer-in-om-emu).
[^cam2]: Seen on our E-M5 III using XF2 test firmware, 2026-12-09. See [subject detection](../features/subject-detection-older-bodies.md#display).
[^cam3]: Display window measurements on our E-M5 III using XF2 test firmware, 2026-12-12. Matching settings across runs are an assumption.
[^cam4]: Seen on our E-M5 III, 2026-11-22. See [highlight and shadow](vsc-display-controller.md#highlight-and-shadow-zebra).
[^fw7]: Read in E-M5 III 1.7, 2026-12-16. See the [request branches](vsc-display-controller.md#peaking) in `display_update_through_image`.
[^emu1]: Seen in om-emu, 2026-11-21.
[^inf1]: Inferred, 2026-11-05.
[^inf2]: Inferred, 2026-11-20.
[^fw4]: Read in E-M5 III 1.7, 2026-12-16. See the [driver modes](vsc-display-controller.md#histogram) and the rectangle helper at `0x60c8ebd9`.
[^cam1]: Seen on our E-M5 III, 2026-11-05.
[^fix1]: Corrected 2026-11-05, see [History](#history).
[^fix2]: Corrected 2026-11-05. An earlier note gave other offsets, see [History](#history).
[^fix3]: Corrected 2026-11-22, see [History](#history).

## History

- 2026-11-05: we first thought there was one VSC channel each for TFT, EVF and HDMI. There are two channels.
- 2026-11-05: we first thought the GUI app in section 6 drew in software. It drives the hardware OSD draw engine.
- 2026-11-05: the GUI screen layout over the OSD buffers was corrected. The 800 × 1200 screen spans two buffers.
- 2026-11-05: an earlier note put the highlight and shadow thresholds at `+0x320`/`+0x324`. Those are AREA28/29.
- 2026-11-22: the stock shell's `disp dl hst` was thought to set the histogram parameters for a camera check. It only
  sets the debug level.
- 2026-11-22: which fields `set_hi_sh` fills was open until traced.
- 2026-12-16: the driver mode determines which buffers the driver fills. The drawing call uses rectangles.
- 2026-12-16: the saved IMG1 request can be zero and the next word can be stale. We previously treated the
  two words as a current pair of addresses. The peaking writers are now identified.
- 2026-12-16: the live-view request and previous peaking state determine which setters run.

