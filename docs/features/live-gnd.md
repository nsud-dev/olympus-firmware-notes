# Live GND


<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-11.*

A graduated ND (GND) filter darkens the sky and leaves the foreground alone. "Live GND" does the same in the camera, by
shooting several frames and blending them with a gain (a brightness multiplier) that changes across the picture. The
OM-1 II and OM-3 have a working version, while the OM-5 and E-M5 III don't. We have a specification written from the
OM-1 II and a proposed design for the E-M5 III that builds on our Live ND work. Nothing is built.[^pol1]

## Summary

- A Live GND of k stops shoots 2^k frames (8 frames for 3 stops), each k stops shorter, so the sky does not clip. A
  gain that fades in along the filter line (the edge between the darkened and untouched parts of the picture) then brings the foreground back up.[^fw1][^inf1]
- Only the OM-1 II and OM-3 have it. The OM-5 II has the menu settings with nothing behind them. The E-M5 III, OM-5 and
  E-M1 III have none.[^fw1][^fw3]
- The gain curve can't be ported, because it is in the microcode of a newer image engine whose programs can't run on
  the E-M5 III. The calculations around it can, such as working out the filter line and gain from the settings. They
  run on the camera's general-purpose MN103 processor cores.[^fw1][^fw3][^inf2]
- The E-M5 III already has a gain stage. The Art Effect "Shade Effect" multiplies the image by a stored 160 × 120 gain
  mask, which could carry a GND of any position and angle at no CPU cost per pixel.[^fw3][^fw4][^inf2]
- Our design captures and merges as for Live ND, then applies our own gain pass. GND32 would need 32 frames, which
  doesn't fit.[^inf1]

*Other cameras: Also on the OM-3 and OM-1 II. Not on most other cameras. [All cameras](../bodies/cameras.md).*

## Live GND by body

Live GND is a TruePic X feature. The table shows which bodies have the real feature, which have only its menu, and
which have nothing.

| body | Live GND |
|---|---|
| OM-1 II fw 1.3 | **real**: module `iseq_half_nd` (gnd_comp, gnd_blend, gnd_lv, calc_comp_prm), states DigitalGnd/DarkRdy/End, AE mode `FULL_LQ_GND`[^fw1] |
| OM-3 1.1 | **real**: same `iseq_half_nd` module names as the OM-1 II (abort/calc/cam/dsp files, `func_calc_comp_prm(_lv)`, `gnd_comp/blend/lv`), `FULL_LQ_GND`, `DigitalGnd`, `GndGainMin/Width/Coef`[^fw3] |
| OM-1 1.9 | no |
| OM-5 II 1.1 | **UI only**: settings 2166–2175, props 43329/43345/43361..., interlocks. OlyApiShooting GND methods (+1088..+1124) are empty stubs. No imaging code reads the props.[^fw1] |
| E-M5 III, OM-5, E-M1 III | no |
| E-M5 II | no, would be a new port[^inf3] |
| E-M5 (Mark I) | no, very likely impossible[^inf3] |

*Live GND by body and firmware version. Read in each body's firmware.*

## On the OM-1 II

In plain terms, the OM-1 II takes many shorter exposures and combines them so the bright sky doesn't clip. Then it
brightens the foreground back up with a gain that fades in along the filter line.[^fw1] How the method works is partly
inferred.[^inf1] For a 3-stop filter that means 8 frames, each 3 stops shorter. You set the line's position, angle and
how soft its edge is, much like a real filter.

### Frames and exposure

- GND k stops (GND2 to GND32, k = 1 to 5) shoots N = 2^k frames, each k stops shorter.[^fw1] That the frames are
  shorter is inferred.[^inf1]
- The frames are composited, which keeps the sky highlights. A position-dependent gain then brings the foreground back
  up. The sky ends k stops darker, with nothing clipped.[^fw1]
- `digital_gnd_info` sets `frame_number = 1<<step` when prop 43329 is on. The real Tv is computed in 1/3, 1/2 or 1 EV
  units of shift.[^fw2]
- The calculation inputs are props 43345 (number) and 43361 (filter), and the runtime props 43417[0/1] (border X/Y,
  ±60) and 43394 (angle, degrees). These are not menu settings.[^fw2]
- The calculation uses float helpers for add, divide, multiply, sine and cosine. The filter widths live in RAM, set by
  an init function.[^fw2]

### Line parameters

The parameter function computes the line from the settings.[^fw1]

- Centre Xc/Yc from the border position (±60).
- Angle θ.
- Width from a table of 5/10/20% of sensor width (Q15 1638/3276/6553).
- CoefA = −sin θ·16384, CoefB = cos θ·16384, CoefC = 2(Xc sin θ − Yc cos θ) + Width·K[n].
- GainMin table 1/2..1/32 (Q31), K offsets −0.138..−0.779.

### Clip and gain curve

- The highlight clip is white-balance aware. Clip_c = Sat × min(WB_Gr, WB_Gb) / WB_c.[^fw1]
- The actual gain curve shape is in the OM-1 II's image-engine microcode. It is not visible and not portable.[^fw1]

## Donor choice

The engine part of Live GND can't move to the E-M5 III, but the control logic can. This section says which body to take
it from.


- The engine exists only in the OM-1 II 1.3 and the OM-3 1.1, both TruePic X bodies. Their image-engine job banks are
  byte-identical.[^fw3]
- Their programs use a different instruction format (64-byte lines, likely two 256-bit words, no 320-bit IX
  word). So the GND jobs (likely new jobs 18 to 20) can't run on the E-M5 III.[^fw3] See
  [Image engine](../hardware/image-engine.md).
- What ports is the MN103 logic. That is the frame count and Tv shift, `func_calc_comp_prm` (line, width, gain floor,
  coefficients), the clip and OB maths, and the capture state machine. The gain pass itself stays our own design, on
  the CPU or as a shading-table gain.[^inf2]
- The OM-1 II and OM-3 are equal as logic donors.[^fw3] The engine area matches at 99.4% of instructions in an
  operand-masked diff. `func_calc_comp_prm` and the two functions after it are identical apart from addresses. Both use
  the same 2 GB-class buffer map. Both have the ND2-ND128 Live ND builder. So take the OM-1 II, whose addresses this
  page already uses.[^inf2]

## Gain stages already on the TruePic IX

These are places where our own GND gain could run without a new image-engine job. The OM-5 II has the same
fields.[^fw3] The addresses are E-M5 III 1.7 addresses, listed in the [address reference](#address-reference).

### Lens shading correction

Lens shading correction is radial.[^fw3]

- The develop image-parameter dump prints `ausEffectiveShadingCoefficient[00..63]`, 64 u16 values at image param
  +6324. Then come `ucShadingCancel` (+6452), the optical-black squares (+6308) and the centre fields `shInOffsetX/Y`,
  `shInDigitalOffsetX/Y` and `usDtCenterX/Y`.[^fw3]
- The lens supplies the curve (`--- SHADING --- L_Shade[]` in the lens data dump).[^fw3]
- 64 entries plus a centre is a gain-against-radius table, not a 2D map. So it can't draw a straight line. A centre far
  off the frame would give a curved edge. An arc of radius R bows by W²/8R, about 340 px across 5,184 px at
  R = 10,000 px.[^inf2]

The lens shading path has been traced on the E-M5 III.[^fw3]

- Develop setup (and a twin) copies 64 u16 coefficients from develop context +4930 to image param +6324. It copies the
  cancel flag from +5068 to +6452, next to the four OB words (+24848.. to +6308).
- A request function hands the +4930 and +5068 buffers (with +5644, +5740, +14478 and +24864) to a request record. That
  is most likely the lens-data fetch, so the lens fills them.[^inf2]
- A GND could overwrite the +4930 table between that fetch and the develop copy, with no new hook in the image engine.
  It is still radial.

### Shade Effect

The Art Effect "Shade Effect" is a native band gain.

- The art-effect field `ucBandShading` is a 2-bit field (bits 11-12 of create param +12, shown in the art-effect
  dump).[^fw3]
- The effect names `OFF SOFT_FOCUS PIN_HOLE FRAME WHITE_EDGE STAR_LIGHT DIORAMA_V DIORAMA_H SHADE_V SHADE_H` sit in one
  string table.[^fw3]
- The GUI has "Shade Effect: Top and Bottom" and "Left and Right" (OM-5 II strings 1165-1166, 2744).[^fw3]
- So the develop path already darkens straight bands along the frame edges.[^inf2] It is the best lead for a GND, with
  the same geometry family and already in hardware.
- Open: where its position, width and strength come from, whether it can be one-sided or tilted, and whether it runs
  outside Art Filter modes.

Shade Effect is a stored gain mask, traced on the E-M5 III.[^fw3]

1. Develop setup tests the band-shading bits (`btst 0x1800` on the create-param word).
2. It builds a key from a u16 from param +16, a byte and the 2-bit mode.
3. It calls a cache function that keeps a 4-slot cache of 92-byte entries.
4. On a miss, a loader looks up a resource id in a table of two rows of 11 u16 ids, row by mode and column by the key
   byte. The ids are `0x1e` to `0x27`, and `0xffff` means none.
5. It loads the resource from resource group `0x8001` (size, load and resize/convert functions) into a buffer
   described as 160 × 120 (half 80 × 60), format `0x80c`.
6. The result pointer goes to develop context +14564.

That the resource is a small gain picture that the engine scales to the frame is inferred.[^inf2]

### Meaning for GND

The engine already multiplies the image by a low-resolution 2D map. If the develop step can be handed our own 160 × 120
buffer (a tilted ramp computed from the OM-1 II parameters), the image engine draws a GND with any position, angle and
softness at no CPU cost per pixel.[^inf2]

Open: whether the mask is applied before or after the tone curve and highlight clip, whether it can brighten as well as
darken, whether it runs outside Art Filter modes, and the pixel format `0x80c`. Next: extract resources `0x1e` to `0x27`
from group `0x8001` to see the stock curve shape.[^inf2]

Still develop trace. "The engine" here is the fixed-function image pipe, not the programmable image
engine. A normal photo runs no image-engine job. Shade Effect (art-effect bits 11 and 12) rides on the base develop
pass when it comes first, through the hook `0x6037b35b` above. So a GND mask costs no extra pass.[^fw5] The develop
parameters also hold `stFLCGain` (+0x10a4), an image source slot that the still fill leaves empty. It may be a second
per-pixel gain input. Who fills it is open. Details: [still develop](../firmware/still-develop.md#notes-for-mods).[^inf4]

### Stock shade masks

The stock masks have been extracted.[^fw4]

- Resource group `0x8001` is block 2 bank 0. The boot loader maps 13 groups from the block-2 bank table.
- Ids `0x1e` to `0x27` are 38,912 bytes each. Each has a 512-byte header and a 160 × 120 picture of u16 gains.
- The header holds the date 2015-06-05, three bytes that differ per mask (such as 09 03 02 / 08 10 09), an orientation
  byte 00/01, and from byte 64 a short table of u16 values.
- A gain of 1027 is full (about 1.0 in 10-bit units). The lowest is 0.
- The masks are byte-identical on the E-M5 III 1.7 and the OM-5 II 1.1.

The two orientations look different.

- Orientation 01 (ids `0x23` to `0x27`) is dark at top and bottom and full in the middle, with five softness/width
  variants.[^fw4] That is how "Top and Bottom" should look.[^inf2]
- Orientation 00 (ids `0x1e` to `0x22`) is one dark vertical band with its minimum at column 95, edges full.[^fw4] It is
  not the expected left/right shape. It is likely stored shifted or used with an offset (`shInOffsetX`?). Unexplained.
- Stock gains never go above 1.0, so the stage is darken-only unless the format allows values over 1024. That matters
  because the OM-1 II brightens the foreground instead of darkening the sky.[^inf2]

### Mask path to the engine

Develop context +14564 holds the cached mask entry.[^fw4] A copy function copies its 64-byte buffer descriptor (entry
+4, 16 words) into a develop command record.[^fw4]

- On one path (record byte +16 = 0) it goes to +532, with code `0x0a00` in +1838.
- On the other (+16 = 3) it goes to +148, with `0x0a00` in +656.
- Neighbour functions write `0x0901` and `0x0b00` into the same code fields.

So the mask is an ordinary image buffer input to the develop pipeline, not baked into a job program.[^inf2] Swapping the
buffer contents, in the cached entry or in the resource itself in block 2 bank 0, should be enough to change the shape.
Where in the pipeline it multiplies (before or after the tone curve and clip) is not visible statically.

### Data-only camera test

The cheapest proof is a data-only camera test.[^inf2]

1. Replace the top/bottom mask (id `0x23`) in block 2 with (a) a tilted ramp 1.0 to 0.25 and (b) a small box at 2.0x
   (value 2054).
2. Shoot an Art Filter with Shade Effect Top and Bottom.

A tilted gradient proves arbitrary masks. The box shows whether gains above 1.0 work and, on a bright subject, whether
the stage sits before or after highlight clipping. No code changes are needed.

### Diorama

Diorama (`DIORAMA_V/H`) is the same idea for blur, with a band position. It is not useful for exposure.[^fw3]

## E-M5 III design

The E-M5 III can already capture and average several frames for Live ND. Live GND would reuse that and add a gain pass
of its own.

This design is proposed, not built.[^inf1]

- Reuse the Live ND capture path (N frames, job 11 average) with Tv shortened by k stops.
- Then run **our own gain pass** on the merged Bayer: g = N × G(s), smoothstep in log2 stops, 256-entry LUT.
- Run it on the MN103, or on ARM NEON if that is too slow.
- Stages:
    1. G0, a single frame plus gain
    2. G1, GND2/4/8
    3. G2, tuning, GND16, position and angle
    4. G3, menu and live view
- GND32 needs 32 frames, which doesn't fit.

## Older bodies

The verdict is the same as for [Live ND](live-nd.md#on-the-e-m5-ii-and-e-m5-mark-i). It would be
a new port on the E-M5 II, which has no ND or GND code. It is very likely impossible on the E-M5 (Mark I).[^inf3]

See also: [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Open questions

- Filter order: which width is the soft one.
- The E-M5 III's raw origin and margins.
- Whether the MN103 is fast enough for the gain pass.
- Where Shade Effect takes its position, width and strength, and whether the mask stage can brighten.

## Further reading

- [Live ND](live-nd.md) covers the capture and merge that Live GND builds on.
- [Image engine](../hardware/image-engine.md) explains why the OM-1 II's own programs cannot be reused.

## Address reference

| item | address |
|---|---|
| parameter function (`func_calc_comp_prm`) | `0x60899662` |
| `func_calc_comp_prm` and the two functions after it | `0x60899662` to `0x60899bea` (OM-3 `0x608a03f1` to `0x608a0979`) |
| engine area compared with the OM-3 | `0x60890000` to `0x608a0000` (OM-3 at +`0x6d8f`) |
| `digital_gnd_info` | `0x60309326` |
| real Tv | `0x603092a5` |
| float add, divide, multiply | `0x6004c188`, `0x6004c19b`, `0x6004c1ad` |
| sin, cos | `0x600487df`, `0x60048162` |
| filter widths (RAM) | `0xa34fb814`, init `0x6089ca7b` |
| white-balance-aware clip | `0x6089ad87` |
| buffer map pool end (OM-1 II and OM-3) | `0xff124000` |

*OM-1 II 1.3 addresses unless the OM-3 is named.*

| item | address |
|---|---|
| develop image-parameter dump | `0x61424b13` |
| lens data dump (`L_Shade[]`) | `0x601acb07` |
| art-effect dump (`ucBandShading`) | `0x61424a13` |
| effect name strings | `0x604e6f4x` |
| develop setup, lens shading copy | `0x603ffd0b`, twin `0x60402507` |
| request that hands over the lens buffers | `0x602bc3f8` |
| develop setup, band-shading test | `0x603781fa` |
| mask cache function | `0x6038cf08` |
| mask cache (4 entries of 92 bytes) | `0xa265f91c` |
| mask loader on a miss | `0x6038ee4a` |
| resource id lookup | `0x6038da6e` |
| resource id table | `0x60526f00` |
| resource size, load, resize/convert | `0x60167736`, `0x6038d3c4`, `0x60370ca5` |
| block-2 boot loader | `0x60166b60` |
| resource lookup, slot table, pointers | `0x60167736`, `0x601e0817`, `0xa2653544` |
| mask descriptor copy to the command record | `0x6037b35b` |

*E-M5 III 1.7 addresses for the gain stages. Block0 addresses, base `0x60021020`.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the OM-1 II firmware.
[^fw2]: Read in the firmware, 2026-11-05.
[^fw3]: Read in the firmware, 2026-11-24.
[^fw4]: Extracted from the firmware, 2026-11-24.
[^inf1]: Inferred, not traced or tested.
[^inf2]: Inferred, not traced or tested, 2026-11-24.
[^inf3]: Inferred, 2026-11-21.
[^pol1]: Project status, 2026-11-05.
[^fw5]: Read in the firmware, 2026-11-30 (normal plan builder `0x60376c99`).
[^inf4]: Inferred, 2026-11-30.

