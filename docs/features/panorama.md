# In-camera panorama

<!-- one page -->

*Last reviewed 2026-12-29.*

The PEN E-P7 can sweep a panorama. You pan the camera, it takes frames as it moves and it stitches one wide JPEG in the
camera. The E-M5 III and OM-5 II only have the older guided Panorama scene, which saves up to ten separate frames for a
computer to join. Both still accept the E-P7's sweep requests, and between them they have every image-engine program it
uses. A mod loaded from the memory card (a card mod) could join the guided frames into one panorama inside the camera.

Everything here was read from the firmware files or tested on a PC. Nothing has run on a camera yet.

## Summary

- On the E-P7 you pick Panorama in AP (Advanced Photo) or SCN (scene) mode, choose a direction and pan slowly. The camera ends the shot when the
  progress bar is full and makes one panorama.[^man1]
- The feature is a mix of code on the main processor and image-pipeline requests. A C module (`iseq_swpa`) runs the sweep, a
  motion-detect part tracks the pan with the motion search engines, and the image pipeline does the colour conversion,
  a radial ("spherical") warp and the blending.[^fw1][^fw5]
- The E-M5 III 1.7 and OM-5 II 1.1 keep only the names of the sweep functions, in a table of
  function names used for debug messages. The sweep code, the
  motion-detect part, the shooting handlers and the screens are gone.[^fw1]
- The software that drives the [image pipe](../firmware/still-develop.md#two-engines) (fixed hardware, separate from the
  programmable image engine) still accepts the three panorama requests on the E-M5 III and the OM-5 II, with the same
  code. Each image-engine program the E-P7 has is also in at least one of the two. We haven't checked which of those programs the E-M5 III has on its own.[^fw1][^inf1]
- Moving the E-P7 code across would be a big job, about 13,000 instructions of sweep code and shooting handlers plus the screens, and that is OM System's
  code, not something we can share.[^inf1]
- Our own stitcher is a better first route than moving the E-P7 code. The native guided Panorama already takes the
  frames, and a card mod could join them in the camera.[^inf1]

| part | E-P7 1.1 | E-M5 III 1.7 | OM-5 II 1.1 |
|---|---|---|---|
| guided Panorama (frames for a PC) | yes | yes | yes |
| sweep module `iseq_swpa` (~8,000 instructions) | yes | names only | names only |
| sweep motion detect `mdet_sp` (~2,000) | yes | no | no |
| image-pipeline request builders (~900) | yes | no | no |
| image-pipeline handling of codes `0xf016`-`0xf018` | yes | yes, same code | yes, same code |
| image-engine programs | all present | each one is in at least one of these two bodies | (same) |
| sweep buffers (`0x5700`, `0x5900`) | named | not named | named |
| sweep shooting handlers and screens (~18,000) | yes | no | no |

*What each body holds. Instruction counts are E-P7 functions with no counterpart in the E-M5 III.[^fw1]*

## How the E-P7 does it

The E-P7 manual describes the shot. You choose a direction and one of two widths, half-press to focus and pan slowly
in the arrow's direction. Focus and exposure are fixed at the start. Shooting stops if the pan is too slow, too fast,
diagonal, in the wrong direction or if you zoom. Some lenses can't be used. Playback scrolls along the
panorama.[^man1]

The firmware splits the job into layers.[^fw1]

1. The shooting sequence takes still frames automatically while you pan (`TAKE_PICTURE_AUTO`, `take_continue`). It
   records the result with its own media call.
2. A motion-detect part measures the pan between frames with the two motion search engines (EMS1 and EMS2) and the gyro
   vector. It checks speed, tilt and direction against a table of limits and moves the guide cursor. Its limits
   include a focal-length threshold.
3. The `iseq_swpa` module turns each frame into a strip. It develops the Bayer data to YC, corrects distortion with a
   polynomial (C3, C5, C7 terms), warps the strip with a radial "spherical" map (close to a cylinder on a narrow
   strip), finds its position, and blends it into the panorama
   with an alpha mask.
4. The colour, warp and blend steps are requests to the image pipeline, codes `0xf010`, `0xf016`, `0xf017` and `0xf018`.
   These go through the same request entry as the HDR and Handheld Starlight merges.

So the feature is a mix. The CPU runs the control, the bookkeeping and the motion checks. The pixel work goes out as
image-pipeline requests. We haven't confirmed which hardware stage does the warp.[^fw1][^inf2]

## What the E-M5 III and OM-5 II keep

The E-M5 III 1.7 and OM-5 II 1.1 have no sweep code. Their trace name tables keep 41 of the E-P7's 98 `iseq_swpa` names, and
the `iseq` debug command still lists "2 - swing panorama".[^fw1]

The image pipeline is the surprise. Its server tests the panorama codes `0xf016`, `0xf017` and `0xf018` in all three
bodies, and the helper it calls for them has the same body after masking addresses. Every E-P7 image-engine program
also exists in the E-M5 III or OM-5 II. The request handlers are still there, unused.[^fw1][^inf1]

The OM-5 II's buffer-name table also lists the two sweep buffers, `SWINGPANORAMA_COMB_YC422` (`0x5700`) and
`SWINGPANORAMA_EMS_Y` (`0x5900`). The E-M5 III's does not. Whether the OM-5 II's pool table gives them memory is not
checked.[^fw1]

The OM-3 1.1 is in the same state. Its trace table has 63 `iseq_swpa` names, its buffer table names both sweep buffers
and an unreferenced spherical-convert debug string survives. It has no sweep module, no `mdet_sp` and no request
builders. Its image pipeline tests `0xf016`, `0xf017` and `0xf018` like the E-M5 III's and OM-5 II's.[^fw3]

The E-M5 III and OM-5 II keep the guided SCN Panorama. It holds focus and exposure, shows guides and takes up to ten frames. The
frames are joined on a computer.[^man2][^fw2]

## Other cameras

Only the E-M10 Mark IV and the E-P7 stitch in the camera. Both pan-and-sweep and stitch, and only their firmware holds the sweep module and `mdet_sp`.[^fw4][^web1]

| body | panorama for users | sweep code in firmware |
|---|---|---|
| E-M10 IV, E-P7 | sweep, stitched in camera (AP and SCN) | yes |
| E-M5, E-M5 II, E-M5 III, OM-5, OM-5 II, E-M10 III | guided, joined on a PC | no |
| E-M1 II, E-M1 III, E-M1X, OM-1, OM-1 II, OM-3 | none (no scene modes) | no (names only from E-M1 II on) |

*Panorama per body. E-M10, E-M10 II, E-M1 and PEN-F carry the guided Panorama class in firmware, but their menus were not checked.[^fw4][^web1][^man2]*

## Routes

| route | what it is | size | publishable | camera steps | effort |
|---|---|---|---|---|---|
| A. Port the E-P7 sweep | relocate `iseq_swpa`, `mdet_sp`, the request builders and the shooting handlers into another body, reuse the guided screens | ~13,000 instructions plus graft into the Panorama sequence part | no (OM System code) | 6-10 | 3-5 weeks |
| B. Own stitcher for guided frames | card mod that joins the native guided Panorama frames into one JPEG after the shot | own C, named calls only | yes | 3-5 | 2-3 weeks |
| C. Own sweep mode | own capture loop during a pan, own alignment from the gyro and motion engines, stock pipeline requests for warp and blend | own C, named calls only | yes | 6-10 | 4-6 weeks |

*Routes to an in-camera panorama, with a rough effort estimate for each.[^inf1]*

Route B is the recommended start. The native guided Panorama already solves capture, exposure lock and overlap. The
stitch can be prototyped on a PC from real frames before any camera build. The compute can then go to the camera's
main processor, with the image engine taking [some of the steps](#which-processor-would-do-it). Route C can follow if the sweep feel matters.
Route A gives the exact E-P7 behaviour, but it means copying OM System's code.[^inf1]

## Prototype

We have a PC prototype of a stitcher for guided frames ([route B](#routes)). It has not run on a camera, or been
tried on a guided set yet. It warps each frame onto a cylinder and finds the shift between
neighbours by searching every allowed overlap, coarse to fine. Each candidate is scored by normalised
cross-correlation of local-contrast images. It then spreads the vertical drift, matches the frame gains and feathers
the seams. On five synthetic sets of 3 to 6 frames, with 15 to 40 % overlap and 24 to 50 mm focal lengths, every
shift came within 0.4 pixels of the truth.[^pc1]

We tried four handheld shots of a dim living room, taken at 17 mm on the E-M5 III. Our first method, phase
correlation, picked the wrong peaks in these dark, low-detail frames. It missed by 1,000 to 2,500 pixels per
pair. Searching the overlaps lined up the far side of the room, but blending across a wide strip gave the
armchair two outlines. As the camera moved, the chair shifted against the background. One shift couldn’t line
up both distances. Choosing a seam where the frames agreed best removed the double outline, though a small
step in brightness remained on the TV stand.[^pc2]

We shot the sequence without the Panorama guides.[^pc2] It would be useful to let the photographer pick a
sequence in playback, even if they took it in an ordinary shooting mode.[^inf1] The prototype doesn’t correct for lens distortion or roll.[^pc2]

### Memory and time

We rewrote the stitcher in C as a step towards the camera. It uses integer maths per pixel and came within 0.1
pixels of the known shifts on the synthetic sets.[^pc1] On the living-room set it stayed within 2.1 pixels of the
first version.[^pc2] It loads whole RGB frames and works through the output 64 rows at a time. On the
living-room set the widest stretch of input needed for one strip was 277 rows.[^pc2]

That’s about 3 MB per frame in YCbCr 4:2:2. If we could decode just the rows we need and encode each strip as
we finish it, the four frames would need about 25 MB of working memory, including about 2.4 MB per frame for the small
alignment images. That would fit the 32 MB slot our [C kit](c-kit.md) borrows in playback.[^inf1]

We counted about 25 billion instructions on the PC for the full-size set. The code was untuned and warped the picture
in one pass.[^pc2]
If the MN103 needs a similar count, at roughly 200 MHz we’d expect about two minutes on CPU0 at full size or
40 seconds at half size.[^inf1]

### Which processor would do it

The recommended camera home is a card mod on the camera's main processor (MN103 CPU0), working in row strips. The toolchain and loader already
work there, and the hardware JPEG codec is reachable through playback decode and the record-side encode builder. The
ARM side sees only 36 MB and has no card or JPEG hardware of its own. On the image engine the stitch splits in two.[^inf1] The correlation search,
the seam costs, the gains and the blend are streaming multiply-accumulate and difference work. Our engine programs already
do that kind of work for the tracker, on 32 pixels at a time in each vector unit, one pixel per lane, with about 4 bytes per nanosecond of memory traffic.
Reading four 20 MP frames and writing the 53 MP result is about 70 ms of transfer, so the engine would finish those parts
in well under a second.[^inf1] The cylinder warp is the hard part. Done directly, each lane needs a different source row and column, and no
per-lane gather is known in the engine's instruction set.[^inf1]

### Why the camera's own warp doesn't fit

The camera's own panorama requests do not fit wide frames. The E-P7 builders fill a 712-byte request with a 64-byte source
image descriptor at +20, a destination descriptor at +340 (format `0x304` or `0x302`) and, at +620, a pointer to a
block of floats.[^fw5] The pipeline's helper for `0xf016`-`0xf018` turns three of those floats into r³, r⁵ and r⁷
coefficients scaled by the picture size.[^fw5] So the hardware warp is radial, a "spherical" projection. That suits the
E-P7's narrow sweep strips. For frames like these, with 20-40 % overlap at 17 mm, a radial warp followed by a shift
can't line up the whole overlap. On a cylinder, panning with the camera held level becomes a plain sideways shift, so the frames can meet.[^inf3] We no longer give a size for the error, because we
can't trace the inputs behind [our earlier figure](#history). The blend requests
(`0xf017`/`0xf018`, with horizontal and vertical alpha ramps) may still be usable.[^inf1]

### Splitting the warp in two

The cylinder warp splits into two passes, and our PC stitcher has run it that way.[^pc4] The engine could run the
second one.[^inf1] First each source column is
scaled vertically about the centre by cos θ of that column. Then every row gets the same horizontal remap, from x to
f·θ. The second pass is the same for every row, so lanes need no gather if each lane holds a row. The first pass still
needs per-lane addresses on the engine. Counted on the same set at half size, the two-pass warp takes about a quarter of the CPU work. The
overlap search, the small images, the seams and the blend take the rest, and all of those suit the engine.[^pc4] At full
size the whole stitch is about 24 billion instructions, about 2 minutes on CPU0. The warp grows about four
times, to about 10 billion of them. That is around two fifths, up from a quarter, because the overlap search stays the
same size. With the other steps on the engine the CPU keeps
only the warp, about 50 s as written and perhaps half that with tighter YCbCr loops.[^inf1]

### Reading and writing the JPEGs

The open question before a build is the JPEG route: the camera's codec in strips, or a streaming software codec in
the mod.[^inf1] The full output of the four 20 MP frames
is 53 MP, about 105 MB as YCbCr 4:2:2. That does not fit the 5 MB mod RAM window.[^inf1]

## Blockers

- **Request layout.** The panorama requests are 712-byte structures. We have read the outer layout (descriptors at +20
  and +340, float block pointer at +620). We have not decoded the 64-byte descriptors or the float block.[^fw5]
- **Which stage warps.** The panorama requests warp radially (r³, r⁵, r⁷ coefficients),[^fw5] which fits narrow sweep
  strips but not wide frames.[^inf3] The hardware stage that does it is still open.
- **Memory.** The sweep needs two large buffers. The OM-5 II only names them, and the E-M5 III has no ids for them.[^fw1]
- **Motion engines.** The OM-5 II uses the motion search engines for AF tracking. A sweep mode must hold them while it
  runs.[^inf2]
- **Shooting handlers.** The E-P7 adds sweep handlers to the Panorama sequence part. The OM-5 II's part has 59 overridden
  handlers for the guided mode only. Grafting C++ handlers is the riskiest part of route A.[^fw1][^fw2]
- **Route B memory.** The full panorama would take about 105 MB in YCbCr 4:2:2, too much for either the 5 MB
  mod window or the borrowed 32 MB slot. Can the JPEG encoder take strips at the full panorama width?[^inf1]
- **Publishing.** A port of OM System code can't be shared.[^pol2]

## Address reference

| what | E-P7 1.1 (base `0x60020020`) | E-M5 III 1.7 | OM-5 II 1.1 |
|---|---|---|---|
| `iseq_swpa` module | `0x6060c000`-`0x60611800` | – | – |
| `mdet_sp` debug and parameter dump | `0x605fdae6`, `0x605fdbbe` | – | – |
| `mdet_sp` functions called from the module | `0x605f76d5`, `0x605f7c85`, `0x605f7ddb`, `0x605f82ac`, `0x605f8405` | – | – |
| request builders (`0xf010`, `0xf016`, `0xf017`/`0xf018`) | `0x60353647`, `0x603536d3`, `0x60353754` | – | – |
| pipeline request entry | `0x603549ce` | `0x603741e0` | `0x6038a7aa` |
| per-code helper for `0xf016`-`0xf018` | `0x6039d04f` | `0x603bdc1f` | `0x603d5040` |
| server tests of `0xf016` | `0x60342d93`, `0x6039cc36` | `0x603622c7`, `0x603bd7f3` | `0x60378c1e`, `0x603d4c04` |
| imgpro module dumps (`yc_dt`, spherical) | `0x613f0d1e`, `0x613f0e4e` | – | – |

*Addresses read with the lineage matcher and objdump.[^fw1]*

## Sources and dates

[^man1]: E-P7 instruction manual, "Shooting a Panorama", pp. 66-67, read 2026-12-08 (learning.omsystem.com).
[^man2]: E-M5 III and OM-5 II instruction manuals, "Shooting a Panorama", read 2026-12-08.
[^fw1]: Read in E-P7 1.1, E-M5 III 1.7 and OM-5 II 1.1 block0, 2026-12-08.
[^fw2]: Read in E-M5 III 1.7 and OM-5 II 1.1, 2026-11-25. [C++ shooting layer](../firmware/cpp-shooting-layer.md)
[^fw3]: Read in OM-3 1.1 block0 (expanded), 2026-12-08. Pipeline tests at `0x6049cf39`-`0x6049d00a` and `0x60501cc8`-`0x60502165`.
[^fw4]: String scan of 15 E-M and OM main programs from the OM update server, 2026-12-08.
[^web1]: OM support Q&A for E-M10 IV, E-M1 III and E-M1 II, E-M5 II manual p. 29, E-M10 III review (cameralabs), OM-1, OM-1 II and OM-3 manuals, read 2026-12-08.
[^pc1]: PC test on synthetic frames, 2026-12-08.
[^fw5]: Read in E-P7 1.1 block0, 2026-12-09: request builders `0x60353647`/`0x603536d3`/`0x60353754`, their wrappers in `iseq_swpa_if_imgpro.c` (`0x6060e724`, `0x6060e831`, no direct callers found) and the per-code helper `0x6039d04f`.
[^inf3]: Inferred from the geometry of the two projections, 2026-12-09, for a camera held level and turned about its lens. Not measured on real frames.
[^pc4]: Instruction counts (callgrind) of the two-pass stitcher on the real set at half size, 2026-12-09.
[^pc2]: PC test on four handheld E-M5 III frames, 2026-12-08.
[^inf1]: Inferred, 2026-12-08. Not tested on the camera.
[^inf2]: Inferred from debug labels, 2026-12-08. Not traced in full.
[^pol2]: Project rule: these notes share findings and our own code, not OM System code.

## History

- 2026-12-29: we said the sweep needed no new engine program. We checked the two bodies together, so that conclusion went too far.

- 2026-12-29: we said a radial warp left up to 131 px of misalignment on wide frames. We can't find the inputs of that
  calculation and its stated overlap doesn't match the text, so we withdrew the figure and the others given with it.
  The two-pass warp was cited to the same note. It rests on a separate PC test.
- 2026-12-29: we gave the image engine 128 lanes per word. Each of its four vector units works on 32 pixels.
- 2026-12-19: The PC stitcher loads full frames. The smaller working memory estimate assumes a streaming decoder and encoder on the camera.

- 2026-12-09: the hardware panorama warp was first taken to be cylindrical. Its helper builds radial coefficients, so it
  is a radial "spherical" warp.
- 2026-12-08: the prototype first used phase correlation for the shifts. It failed on real frames and was replaced
  by an overlap search.
- 2026-12-08: earlier notes said sweep panorama exists "as names only, with no code in any body". That holds for the
  E-M5 III and OM-5 II (checked again) and the OM-5 (earlier check). The E-P7 has the full feature.
