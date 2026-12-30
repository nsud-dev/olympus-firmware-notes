# Still develop

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

A normal photo on the E-M5 III is developed without a single image-engine program. The raw frame goes through the
image pipe, a fixed-function block at `0x9f000000` that turns Bayer data into a YC picture in one or more hardware
passes, set up entirely by registers.[^fw1] Bayer data is the raw sensor mosaic, and YC is the brightness-and-colour
form the JPEG codec encodes. The develop sits between [taking a photo](../guides/taking-a-photo.md), which
covers the exposure, and the [still image back end](still-backend.md), which covers JPEG, raw files, EXIF and the card.

Most of this was read in the E-M5 III 1.7 firmware and compared with the OM-5 II 1.1 and the OM-1 1.9. The passes of a
normal still come from emulator runs. Nothing was run on the camera.[^fw1][^emu1] Addresses are E-M5 III 1.7 block0
addresses unless another body is named, and they are
listed in the [address reference](#address-reference).

## Summary

- A normal photo uses the image pipe, not the image engine. The image engine's programs (jobs) are used only by
  multi-frame modes such as focus stacking and High Res Shot, by Live Composite, by autofocus and for one memory
  copy.[^fw1]
- Job 9 most likely combines a High Res Shot. Its only caller is the step for multi-frame type 6, which reads 8 frames,
  measures each frame's black level and brightness, and matches their gains. It is not raw development.[^fw1][^inf1]
- Every field of the develop parameter block has a name and an offset, because the firmware's own debug dump functions
  print each one by name.[^fw1]
- A develop request is a list of passes. The request engine, software on CPU0, turns it into hardware passes. One base
  pass turns Bayer into YC. Each art effect adds passes or rides on the last one. Up to 16 steps run in order.[^fw1]
- The image pipe has two halves and about 30 register blocks. Software first writes the settings into two records in
  memory that mirror the hardware registers (shadow records), and one uploader copies the changed parts in.[^fw1]
- The R, G and B gamma tables and the tone curve are loaded into the image pipe's table memory at `0x9f00a400`, from the
  same record offsets the E-P7 uses for its split tone.[^fw1][^inf1]
- Noise Filter, Sharpness and the ISO choose the values in a noise block and an edge word. What they do to a picture
  hasn't been tested.[^fw4][^emu2]
- The OM-5 II has the same develop structures, the same request engine and the same 103 image-pipe and
  JPEG register addresses.[^fw2]

*Other cameras: Also on the OM-5 II, with the same structures and register addresses.[^fw2] The OM-1 keeps the same names, most likely with a newer engine.[^fw3]*

## Two engines

"Image engine" and "image pipe" are different hardware, and only one of them develops a normal photo.

| name | hardware | programs | used for |
|---|---|---|---|
| image engine | the `0x9d000000` window, jobs 0 to 10 on the E-M5 III | microcode jobs | autofocus (job 0), Live Composite (2), focus stacking (3 to 7), memory copy (8), High Res Shot (9) |
| image pipe | `0x9f000000` (half A) and `0x9f800000` (half B), done interrupts 148 to 151 | fixed function, set by registers | every still develop, the review after a shot (rec view), thumbnails, playback re-develop |
| request engine | software on CPU0 | step lists | turns one develop request into image-pipe passes, and image-engine jobs for multi-frame modes |

*The two image-processing units and the software that drives them.[^fw1]*

So a normal shot doesn't compete for the image engine. Only focus stacking, High Res Shot, Live Composite and
autofocus use it.[^fw1][^inf1] The [image engine](../hardware/image-engine.md) page covers its jobs.

## Processing a Photo

`rec_ImgPro_Bayer2Ycc`, in the REC_IMAGE task, does five things in order.[^fw1]

1. **Create parameters.** `rec_ImgPro_CreateParam` fills a 32-byte create block: callback, context, picture mode,
   art-effect bits, type (`usType`), aspect ratio, 3D type, multi-frame type, tilt mode and trimming.
2. **Create the request.** The request engine allocates a 15,484-byte request, copies the create block into it, works
   out the request kind from the picture mode, and asks a plan builder for the step list.
3. **Image parameters.** `rec_ImgPro_ImageParam` fills the 6,556-byte image parameter block from the shot's settings
   (see [where the fields come from](#where-the-fields-come-from)).
4. **Run.** The steps run in order, up to 16, and the result is collected.
5. **Release.** The request is freed.

`rec_ImgPro_Ycc2Jpeg` then sends the YC picture to the JPEG codec, one request per destination
([still image back end](still-backend.md#jpeg)).

### The request

| offset | content |
|---|---|
| +0x04 | copy of the create block (8 words) |
| +0x0c, +0x0d, +0x0e | picture group, type and mode |
| +0x10 | art-effect bits |
| +0x14 | type (`usType`) |
| +0x1a | multi-frame type |
| +0x24 | the image parameter block, `0x199c` bytes. Its five destinations (`0x38` bytes each) start at request +0x1294 |
| +0x19c0 | work-buffer table, 48 entries of `0x58` bytes |
| +0x2ae8 | step list, 16 entries of 12 bytes (step function, hook on the previous pass, context) |
| +0x2c2c | request kind, group << 24 \| type << 16 \| mode |
| +0x2c30, +0x2c32 | current step and step count |
| +0x2c4d | pass class 0 to 9, from `usType` |

*Request fields, read from the create, plan and run functions.[^fw1]*

### Multi-frame types

The multi-frame type is set from the record type and the shot kind. A router then picks the plan.[^fw1]

| type | when | image-engine jobs |
|---|---|---|
| 0 | every normal shot | none |
| 1, 2 | Hand-held Starlight (2 when 16 frames) | none found |
| 3 | HDR | none found |
| 5 | focus stacking | 4 (warp), 3, 5, 6 and 7 |
| 6 | High Res Shot (shot kind 20, pixel-shift sub-mode 1) | 9 |
| 7 | three record types with 8 frames and sub-mode 5 | none found |

*Multi-frame types and the jobs they use.[^fw1] That shot kind 20 is High Res Shot is inferred from its 8 frames and the pixel-shift names.[^inf1]*

Jobs 2 to 7, 9 and 10 each have exactly one call site, and the callers of jobs 3 to 7 sit in the focus-stacking step
family.[^fw1]

### The normal plan

The normal plan first looks the request kind up in two art-filter tables. If there is no special plan, it builds one
from the art-effect bits.[^fw1]

- **Base pass.** One image-pipe pass from Bayer to YC 4:2:2. It is split into three steps when request +0x19 is 2.
- **Riding on the last pass.** Pin Hole, Shade, White Edge, Frame and the movie effect, and the unnamed bits 17 to 19,
  attach a hook to the previous pass when they come first. Otherwise they add a pass of their own.
- **Own passes.** Star Light adds five passes, Diorama four or five, Soft Focus two or three (with a 4-byte-per-pixel
  glow buffer), and film grain four or five.
- Each pass becomes one image-pipe command record.

| bit | art effect |
|---|---|
| 6 | Star Light |
| 7 | Soft Focus |
| 8, 9 | Diorama, vertical and horizontal |
| 10 | Pin Hole |
| 11, 12 | Shade, vertical and horizontal |
| 13 | White Edge |
| 14 | film grain, cleared for stills |
| 15 | Frame |
| 16 | movie effect, cleared for stills |
| 21 | monochrome (Color Filter or Monochrome Color set) |

*Art-effect bits in the create block.[^fw1] The names come from the firmware's own dump labels and effect-name table, and match the art effects in the E-M5 III manual.[^man]*

## Picture modes and art filters

The picture mode is a group, a type and a mode number.[^fw1]

- **Group 0** is the normal picture modes: 1 Vivid, 2 Natural, 3 Muted, 4 Portrait, 5 Monotone, 6 Custom,
  7 i-Enhance, 8 e-Portrait, 9 Color Creator and 10 Underwater. 11 and 12 are the Color and Monochrome Profiles.
- **Group 1** is the art filters. The mode is the filter number and the type is the variant (I, II or III).
- **Group 2** is the scene modes, through a scene table keyed by the scene number.
- Modes 2000 and 2001 are two special cases chosen by a flag.

| mode | filter | variants | own plan |
|---:|---|---|---|
| 100 | Pop Art | I, II | |
| 101 | Soft Focus | | |
| 102 | Pale & Light Color | I, II | |
| 103 | Light Tone | | |
| 104 | Grainy Film | I, II | yes |
| 105 | Pin Hole | I, II, III | yes |
| 106 | Diorama | I, II | yes |
| 107 | Cross Process | I, II | |
| 108 | Gentle Sepia | | yes |
| 109 | Dramatic Tone | I, II | yes |
| 119 | Key Line | I, II | yes |
| 120 | Watercolor | I, II | yes |
| 121 | Vintage | I, II, III | yes |
| 122 | Partial Color | I, II, III | |
| 123 | Bleach Bypass | I, II | yes |
| 124 | Instant Film | | yes |

*Art filter numbers. The numbers and plans were read in the firmware, and the names follow the manual's order.[^fw1][^man][^inf1]*

Every filter with a variant II plan in the firmware has variants in the manual, which supports the names.[^inf1] One
photo per filter, read with exiftool, would confirm them.

The firmware also has plans for 111, 113, 115, 117 and 118, which the E-M5 III's menu doesn't offer. They are most
likely filters from other bodies.[^inf1]

## The parameter block

All offsets come from the firmware's own dump functions.[^fw1]

| offset | content |
|---|---|
| +0x0000 | 15 source entries of `0x11c` bytes: the source image and thumbnail, lens data (distortion, chromatic aberration, MTF), optical black levels, exposure values (Sv, Bv, Tv, Av), Bayer saturation, temperature and scan mode. Multi-frame modes fill one entry per frame |
| +0x10a4 | `stFLCGain`, an image source slot (address, format, size), and its thumbnail twin at +0x10e4 |
| +0x1164 | shading centre and offsets |
| +0x1172 | white balance gains, for the picture, the thumbnail, 5300 K and 7500 K |
| +0x1192 | the 3 × 3 colour matrix |
| +0x11a4 | movie effect settings |
| +0x1234 | scene analysis inputs for i-Finish |
| +0x1270 | five destinations of `0x38` bytes (address, format, size, offset) |
| +0x13c0 | live guide settings: saturation, colour, and bright, middle and dark area brightness |
| +0x143c | tilt (keystone): focal length, angles, offsets |
| +0x1590 | one byte each: WB shift R-B and G-M, sharpness, contrast, gradation, saturation, noise filter, colour space, monochrome filter and colour, HDR types, pixel-shift and hand-held High Res, Color Creator hue and saturation |
| +0x15a2 | 12 Color Profile sector saturations |
| +0x15ae | Monochrome Profile level, grain and shading (+0x15ae to +0x15b0), super resolution (+0x15b1), macro mode (+0x15b2), `ucDisableNR6` (+0x15b3) and a display update flag (+0x15b4).[^fw4] |
| +0x15b7 | Partial Color hue |
| +0x15ba | focus compensation, sensitivity gain, low-noise sensor mode, grid-noise flag and WB mode |
| +0x15c1 | selects the [Detail Priority](#detail-priority) tables. Both cameras have the byte. Only the OM-5 II prints its name, `ucResolutionPriorityNf`[^fw4] |
| +0x1894 | points of interest and digital zoom |
| +0x18a4 | optical black area |
| +0x18b4 | 64 shading coefficients, with a cancel flag at +0x1934 |
| +0x1984 | five exposure-measurement outputs |

*The image parameter block, `0x199c` bytes at request +0x24.[^fw1]*

**The noise flag at +0x15b3.** The E-M5 III's REC_EXT path and the OM-5 II path at `0x6041b4e6` always write 1 here.
The E-M5 III's main still path writes 1 only for record types `0x2001` and `0x2006` when the value at +0xce in the
request context is 2. Otherwise it writes 0. The request builder doesn't copy +0x15b3. We don't know what this flag
does.[^fw4]

A few smaller structures sit around it.[^fw1]

- **The create block** (32 bytes) holds the callback, context, picture mode, art-effect bits, pass type, aspect ratio,
  3D type, multi-frame type, tilt mode and trimming.
- **Source and destination slots** hold an address, a data format, the memory and used sizes, and a format-specific
  part.
- **The format part** depends on the data format: Bayer (`0x100` to `0x10d`), thumbnail (`0x209`), YC (`0x302` to
  `0x3e2` and `0x80b`) or JPEG (`0x702`). The JPEG part has a target size, a loop count and size thresholds, so the
  codec can aim at a file size in a loop.[^inf1]
- **The i-Finish inputs** are Bv, Cv, subject brightness and size, an 8-bin histogram, a face count, and flash and
  night ratios.
- **A two-frame raw compose** structure takes two Bayer sources, each with its own black level, WB gains and gain.

## Where the fields come from

The image parameters are filled from the shot's mode record, the block of settings for the shot.[^fw1]

| field | from the mode record | notes |
|---|---|---|
| WB gains | +0x60a2 to +0x60a8 | scaled by a per-shot gain |
| 5300 K and 7500 K gains | +0xfc2 to +0xfe0 | halved |
| colour matrix | +0x60b4 | recomputed for focus stacking |
| shading coefficients | +0x1342 (64 values) | cancel flag at +0x13cc |
| WB shift R-B and G-M | +0xbf0 and +0xbf2 | per-frame copy on the main path, with exceptions below |
| sharpness | +0x614a | |
| contrast | +0x6150 | |
| gradation | +0x6152, or 2 when +0x6154 is set | |
| saturation | +0x6170 | |
| noise filter | +0x6164 | |
| colour space | +0x6172 | 0 for focus stacking |
| monochrome filter and colour | +0x6174 and +0x6175 | |
| Color Creator hue and saturation | +0x6176 and +0x6177 | |
| Color Profile sectors | +0x6178 (12 values) | picture mode 11 only |
| Monochrome Profile | +0x6192 to +0x6194 | picture mode 12 only |
| super resolution | +0x616a / 100 when +0x616c is 1 | |
| points of interest | the crop at +0x6c82 or +0x6c8a | scaled to 5184 × 3888 |
| tilt | +0x6464 to +0x6468 | when keystone is on |
| Partial Color hue | +0x6190 | |

*Where the image parameters come from.[^fw1]*

The white balance shift is set per frame. A per-frame step writes +0xbf0 and +0xbf2 from the user's shift (+0x61a0 and
+0x61a2) plus that frame's white balance bracketing step, when bracketing is on. The main still path reads this copy unless the shot
kind is `0x13`, probably focus stacking. In that case it reads the user's setting directly, as do the REC_EXT task and
the review path on CPU2.[^fw4][^inf3]

## Noise and sharpness settings

The still develop turns the ISO and a few menu settings into numbers for the image pipe. Two functions do most of this.
One fills a noise block of 45 words, and the other writes one edge word. We read the code in the stock OM-5 II 1.1 and
the stock E-M5 III 1.7, and ran their table code outside the camera to get the values below.[^fw4][^emu2]
What each value does to a picture is inferred, and none of it has been tested with photos.[^inf3]

| setting | what changes in the values |
|---|---|
| Noise Filter Off | the first of four strength values drops to a quarter and the second to half, so a noise setting is still loaded |
| Noise Filter Low | the first strength value drops to half and the second to three quarters |
| Noise Filter Standard | no change |
| Noise Filter High | the first strength value stays, and the other three rise by about 15%. High also changes a second group of values |
| Sharpness, index below 5 | the edge gain falls, to 0 at index 0 |
| Sharpness, index above 5 | two words of the noise block rise, and the edge gain stays |

*How two menu settings change the values, on both cameras.[^fw4][^emu2] The weights stored beside the four strengths change too.*

The sharpness index runs from 0 to 10. It is a starting value for the picture mode plus the menu setting. Natural
starts at 5, Vivid and Monotone at 6, Muted and Portrait at 4, and Underwater at 7. So Natural +2 and Vivid +1 load the
same sharpness values.[^fw4][^emu2]

Some of the ISO tables differ between the two cameras. At ISO 200 with [Drive Priority](#detail-priority), for example, the edge gain is 40
on the OM-5 II and 36 on the E-M5 III.[^emu2]

### Detail Priority

The OM-5 II's Low ISO Processing menu offers Drive Priority and Detail Priority.[^man2]
The byte at parameter block +0x15c1 selects a second set of tables. In the values we computed, the two sets differ from
ISO 100 to about ISO 2300 and match at every point we checked from ISO 3200 to 25600.[^emu2]

- **OM-5 II 1.1.** Drive value 0 sets the byte. That is most likely single shooting. Most other drive modes follow a
  setting in the shot's record, most likely Low ISO Processing.[^fw4][^inf3] This fits the manual, which says single
  shots are processed in Detail Priority even when Drive Priority is selected.[^man2]
- **E-M5 III 1.7.** The tables are there and the develop reads the same byte, but the three develop paths we found write
  0 to it. We found no direct write of another value. A write through a copied block could have been missed.[^fw4]

Two more functions of the noise block, `0x603e1b8e` and `0x603e241d` on the OM-5 II, aren't covered here, so this isn't
all of the noise reduction.[^fw4] The menu's Noise Reduction for long exposures is a separate setting. See
[when the E-M5 III takes a dark frame](../hardware/thermal.md#auto-noise-reduction). xulfr's OMKit notes named the noise block (the "detail block"), and flatpanda's om-emu
notes had already found how the edge word uses the sharpness index.

## The image pipe

A pass reaches the hardware in three stages.[^fw1]

1. The pass executor takes the source and destination from the work-buffer table and builds a command record.
2. A state machine runs the stage builders. Each writes one part of two shadow records, A and B, and sets update bits
   in their first words.
3. An uploader copies each part whose bit is set into its register block, in half A (`0x9f000000`) or half B
   (`0x9f800000`). Half B is used only when a flag in record A is set.

The image pipe has about 30 register blocks, from `0x9f000200` upwards in half A, most with a twin in half B. What
most of them do is still open. The table memory is the best understood.[^fw1]

| table memory offset | content | from record B |
|---|---|---|
| +0x0000 | one 256-entry gamma table, when R, G and B share it | +0xa24 |
| +0x0400, +0x0800, +0x0c00 | R, G and B gamma tables | +0xa24, +0xa28, +0xa2c |
| +0x1000 | tone curve, 256 entries | +0xa30 |
| +0x1400 on | colour-sector tables | pointers at +0xc34 to +0xc58 |

*Image pipe table memory at `0x9f00a400`.[^fw1]*

For picture mode 11 (Color Profile), a builder writes 12 colour-sector blocks of 24 bytes into record B. Two sibling
builders do the same for other modes.[^fw1] The [screen pictures and colour](screen-pictures-and-colour.md) page
covers the colour sectors.

## Passes in a normal still

In the emulator, a normal still on the E-M5 III runs an eight-pass sequence: two pipe operations and six encodes.[^emu1]

| pass | unit | main operation | codec mode |
|---|---|---|---|
| 1 | pipe | develops the Bayer buffer at 5184 × 3888 | `0x8029` |
| 2 | codec | encodes that picture from memory, after the `0xa400` header | `0x8009` |
| 3 | pipe | resizes to 1024 × 768 | `0x8029` |
| 4 | codec | encodes the 1024 × 768 picture | `0x8009` |
| 5–8 | codec | four 160 × 120 encodes | |

*Passes of a normal still, in om-emu.[^emu1]*

In these runs the pipe read from `+0x9ce0` and wrote its picture to `+0x9cf4`. The codec wrote to `+0x9cf0` for the
main picture, when `+0x2a00` bit 0 was set. With the bit clear it wrote where `+0x2a04` pointed. We read that bit as
the selector between the two outputs. That is how the smaller pictures landed straight in their place in the file,
with no CPU copy.[^emu1][^inf2]

- The 1024 × 768 preview goes at the first 64-byte boundary after the main stream. In our runs with a developed
  picture that was 0x54200 into the image buffer.
- The 160 × 120 thumbnail goes into the Exif header where IFD1 points. That is file offset 0x5280 on the E-M5 III and
  0x6280 on the OM-5 II.

In these runs the unused one of the two output words held a scratch address near the top of the 1 GB DRAM
(`0xdc966a40` on the E-M5 III, `0xdc7e9300` on the OM-5 II). The codec's `+0x1060` and `+0x1064` gave each pass's
size. The emulator treats `+0x1028` as a size limit.[^emu1]

The file size that Jpeg_Result (`0x503e1b25` in om-emu notation) reports is the main stream rounded up to 64 bytes
past the header, plus the 1024 × 768 stream after it. The file points to both smaller pictures in its own fields.
Exif IFD1 gives the thumbnail's offset from the TIFF header (`0x201`) and its length (`0x202`). The maker note's
CameraSettings (`0x2020`) gives the preview's start, counted from the maker note, as PreviewImageStart (`0x101`) and
its length as PreviewImageLength (`0x102`). Because the preview follows the main stream, its offset changes with the
stream's size on both bodies. With the emulator's small undeveloped stream it was 0xf5c0.[^emu1]

## Gotchas

A few details in the develop are easy to get wrong.

- **Job 9 isn't raw development.** It runs only for High Res Shot. Loading other code over job 9's memory
  (`0xa422d140`) breaks High Res Shot, not normal photos.[^fw1][^inf1]
- **The request engine is software.** The image pipe and the image engine are separate hardware. Five more units at
  `0x9ca00000` to `0x9cf00000` get interrupt lines 133, 136, 137, 147 and 152. Line 152's unit is
  [request engine slot 5](../hardware/interrupts-timers-dma.md#line-table). The others are still unnamed.[^fw1]
- **White balance shift.** A change to the per-frame copy at +0xbf0 won't reach paths that read the setting
  at +0x61a0 directly.[^fw4]
- **A hidden JPEG size sweep.** When property `0xcf11` has bit 0 or 1 set, every shot re-develops the same request 20
  times with 20 scale and sampling pairs, prints `IMGPRO JPEG Test : Hw=%d Vw=%d` with the sizes and writes a 16 KB
  log. It is a calibration aid, never set in normal use.[^fw1]
- **The base pass can be three steps.** When request +0x19 is 2, the base develop is split into three steps. Code that
  hooks one pass must allow for that.[^fw1]

- **The pipe needs its power unit and its interrupts.** Before a pass, the develop switches the pipe's channel on in
  a small power unit and waits for its acknowledge, then resets the pipe and waits for a ready bit. It then waits on
  an event flag that only the pipe's and the codec's done interrupts set. Those interrupts are attached by the request
  engine's start-up, so a develop started without that start-up times out after 2 seconds with status `0x9ecb`. A
  normal photo's develop ran the eight-pass sequence in the emulator once those ends were raised.[^emu1]

- **Each pipe end line has its own status bit.** Line 148 is status `+0x070` bit 13 with enable `+0x07c`, and
  line 149 is bit 28 with enable `+0x08c`. Each handler clears only what it handled. Line 149's handler clears only
  bit 28, so an end that also sets bit 13 leaves it for the next picture. In the emulator, raising both lines from the
  same bits kept line 148 high, and its handler ran without end.[^emu1]
- **The OM-5 II's first pass is the pipe on its own.** It starts with `+0x0e0` = 8 and no codec start. Without that
  pass's end, the wait times out with `0x9ecb` and the worker returns `0x9e01`. The develop then takes its cancel
  branch and returns 0, after powering the pipe, resetting it and writing one pass's tables. With that end modelled
  in the OM-5 II 1.1 run, we counted 14 pipe starts and saw the same eight-pass sequence as on the E-M5 III.[^emu1]

## Notes for mods

- **Split tone and per-channel curves.** Bending the R, G and B gamma tables in record B before the upload would give
  split toning, the way the E-P7 does it at the same offsets.[^fw1][^inf1]
- **Art filter strength.** Art filters are mostly colour and tone parameters plus extra passes. A strength setting would
  scale the pass parameters, and the per-filter plans are the place to start.[^inf1]
- **Custom art filters.** A custom filter could be a normal picture mode with its own colour sectors, gamma and tone
  tables, plus chosen art-effect passes, all through existing fields.[^inf1]
- **A per-pixel gain image.** `stFLCGain` is an image source slot that the still develop never fills. Its name and the
  `E_flc` and `hdr_flc` buffers in the live-view code suggest the hardware can take a per-pixel gain image, which is
  what a graduated filter needs. Who fills it is open.[^inf1]

## Open questions

- What each image-pipe register block does.
- What the five units at `0x9ca00000` to `0x9cf00000` do. Line 152's is
  [request engine slot 5](../hardware/interrupts-timers-dma.md#line-table), but its exact function is open.
- Multi-frame types 4 and 7, and the three-step base develop.
- Who fills `stFLCGain`, and what FLC stands for.
- The art filter names, which one photo per filter would confirm.

## Further reading

- [Taking a photo](../guides/taking-a-photo.md)
- [Still image back end](still-backend.md)
- [Image engine](../hardware/image-engine.md)
- [Screen pictures and colour](screen-pictures-and-colour.md)

## Address reference

| item | E-M5 III 1.7 | OM-5 II 1.1 |
|---|---|---|
| `rec_ImgPro_Bayer2Ycc` | `0x6040309f` | name string `0x6057e78e` |
| `rec_ImgPro_CreateParam`, `rec_ImgPro_ImageParam` | `0x604022c5`, `0x60402497` | |
| run, release | `0x60402376`, `0x60403028` | |
| request create, free | `0x60373013`, `0x6037344b` | |
| step runner, result | `0x60373989`, `0x60373c1b` | |
| kind tweak table, art plan tables | `0x605265f4`, `0x60526a2c` and `0x6052692c` | |
| normal plan, multi-frame router | `0x60376c99`, `0x6037dd45` | |
| base develop step | `0x603765fa` | |
| pass executor, command record | `0x60388356`, `0x60374c1a` and `0x603744f6` | |
| state table, stage list | `0x604ed470`, `0x603d1865` | |
| uploader, table memory writer | `0x603653f2`, `0x6036636b` | |
| tone curve builder, colour-sector builder | `0x603d0f5f`, `0x603d0623` | |
| image pipe halves | `0x9f000000`, `0x9f800000` | same |
| pipe power unit, channel on / acknowledge | `0x99f00014` / `0x99f00018`, `0x99f00020` | |
| pipe reset and ready | `0x9f00011c` (write `0x11`, ready reads `0x100`) | |
| image units' interrupt attach | `0x6036e970` | |
| pipe end statuses (line 148 / 149) | `0x9f000070` bit 13 with enable `0x9f00007c`, bit 28 with enable `0x9f00008c`; sub-status `0x9f009c24` bit 1 | |
| develop's wait | event flag per core, patterns `0x80000000` / `0x40000000`, set from the pipe's end | |
| multi-frame type, art-effect bits, picture mode | `0x60406a6d`, `0x60406cbe`, `0x60406b6e` and `0x603687cb` | |
| per-frame WB shift | `0x603fd866` | |
| noise block, edge word | `0x603c62b9`, `0x603ccc7b` | `0x603dd785`, `0x603e4177` |
| request builder | `0x603748a9` | `0x6038aac0` |
| Detail Priority check | | `0x60427a59` |
| develop paths that write 0 to +0x15c1 | `0x60400190`, `0x60402aff`, `0x60405794` | |
| JPEG size sweep and its table | `0x60373a68`, `0x6052655c` | |
| High Res Shot step (job 9 call at `0x6038799e`) | `0x60386ee9` | |
| dump functions: image parameters, create block | `0x61424b13` and `0x614253d7`, `0x61424986` | `0x6163b86f` and `0x6163c168`, `0x6163b6e2` |
| dump functions: i-Finish, raw compose, scene info, source, destination | `0x61424590`, `0x614243b3`, `0x61425a9d`, `0x61425c61`, `0x61425d4a` | |
| format part dispatch table | `0x6146046c` | |

*Addresses for this page. Block0 addresses, base `0x60021020`.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the E-M5 III 1.7 firmware, including its own debug dump functions, 2026-11-30.
[^fw2]: Read in the OM-5 II 1.1 firmware and checked against the E-M5 III, 2026-11-30.
[^fw3]: Read in the OM-1 1.9 firmware's text, 2026-11-30. The OM-1 adds buffer management, local contrast, tone
    compression and after-raw noise reduction fields.
[^fw4]: Read in the stock E-M5 III 1.7 and OM-5 II 1.1 firmware, 2026-12-29.
[^emu1]: Emulator runs of the still develop in om-emu, E-M5 III 1.7 and OM-5 II 1.1 firmware, with the code read alongside, 2026-12-13.
[^emu2]: Computed by running the firmware's own table code outside the camera, stock OM-5 II 1.1 and E-M5 III 1.7,
    2026-12-29. This shows what the code writes for the inputs we gave it, not what a camera passes in.
[^man]: E-M5 III instruction manual, art filters (p. 55) and picture modes (p. 98).
[^man2]: [OM-5 Mark II manual, Low ISO Processing](https://learning.omsystem.com/OM-5MarkII/zz_html_manual/en/low_iso_processing_100.html).
[^inf1]: Inferred from the code, not tested, 2026-11-30.
[^inf2]: Inferred from the emulator runs, 2026-12-13. The selector meaning of `+0x2a00` bit 0 is our reading.
[^inf3]: Inferred from the code and the computed values, not tested, 2026-12-29.


## History

- 2026-12-29: we described white balance shift on the main still path as if it applied to every path. REC_EXT and
  the review on CPU2 read the user's setting directly.

- 2026-12-29: the image engine row gave jobs 0 to 18 for the E-M5 III. It has jobs 0 to 10.
- 2026-12-29: the byte at +0x15c1 was listed as added by the OM-5 II. The E-M5 III 1.7 has and reads it too. Only the
  printed name is new.
- 2026-11-30: job 9 was listed as raw development in 8 strips (2026-11-06). Its only caller is the High Res Shot
  8-frame step, and normal photos use no image-engine job.
- 2026-11-30: job 5 was listed as the still resize. It is a focus-stacking step.
