# Focus stacking

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-11.*

Focus stacking takes a series of shots at different focus distances and merges them in the camera into one picture
that is sharp from front to back. The stock E-M5 III only allows it with a short list of Olympus lenses. This project's
first patch removed that lens check, so stacking works with lenses the camera otherwise refuses. It is finished and
works on our E-M5 III. A follow-up made the number of shots adjustable from 3 to 8.

## Summary

- The stock check allows stacking only with a short list of Olympus lenses. Changing one branch in the firmware lets any
  lens that passes the general lens-type check use stacking. The patch is flashed and working on our E-M5 III.[^fw1][^cam1]
- The stock E-M5 III always takes eight shots. The count is already a camera setting with a saved value, and on our
  camera it can be set from 3 to 8.[^fw3][^cam2]
- Both changes now load from the SD card at start-up as card mods (changes our mod loader applies in
  memory), so no patched firmware is needed.[^cam2]
- Eight is the limit for now. The firmware keeps room for nine images, eight frames plus the finished picture, while the
  merge itself accepts up to 15 frames.[^fw3][^fw4]
- The same one-branch lens change should work on the OM-5, OM-5 II, E-M1 III, OM-1 and OM-1 II. It has not been tried on
  any of them.[^fw2]
- The stacked picture can only be a JPEG because the camera develops every frame into an 8-bit colour image before it
  aligns and merges them. No raw frame of the result ever exists. Live ND, Live Composite and High Res Shot keep raw
  output because they combine frames sample by sample without moving them.[^fw6][^inf3]

## Other cameras

Most recent Olympus and OM System bodies stack focus in the camera, and most share the same lens check. The table shows
where the change would carry over.

| camera | in-camera stacking | the lens-check patch |
|---|---|---|
| OM-5, OM-5 II | yes | same branch, not tried |
| E-M1 III | yes | same branch, not tried |
| OM-1, OM-1 II | yes | same branch, not tried |
| E-M5 III | yes | works |
| E-M5 II | yes | the check is shaped differently, so it needs its own work |
| E-M5 (Mark I) | no | nothing to patch |
| PEN-F | no | no in-camera stacking |

*In-camera stacking and the lens-check change on each body. Read in each body's firmware.[^fw2][^fw5]*

## Lens check

The lens check is one branch in the firmware. Changing it makes the check always pass, so stacking works with lenses
the camera otherwise refuses.

**How to find it.** The check is the function that prints the debug string
`fcs_check_focus_stacking_enable stacking`. Search block0 for that string and follow the one function that references
it. It has a single caller, in the focus-stacking setup path.[^fw1]

**What it does.** It starts with result = 0 and makes two calls.[^fw1]

1. The first is a lens-type check shared with eight other callers. It reads the same lens-info field the
   Panasonic-lens test reads.
2. The second returns 1 when the attached lens carries a per-lens "supports stacking" flag.

Each call is followed by a compare and a short forward `bne` to the return. Only if both pass does it set
result = 1.[^fw1]

**The patch.** Turn the `bne` after the second call into two `nop`s. Any lens that passes the lens-type check is then
allowed. The first check stays, because eight other features use it. The original IDA patch, made before this project,
did the same. We recreated it, flashed it, and it works.[^cam1] The
[patch page](../patches/focus-stacking-any-lens.md) walks through finding the function and the change.

### Other bodies

The same function exists on the OM-5 1.2, OM-5 II 1.1, E-M1 III 1.6, OM-1 1.9 and OM-1 II 1.3. It is found by the same
debug string and has the same two-call shape and the same branch. So the one-branch change would carry over. It has not
been tried on any of them. The PEN-F 3.1 has no in-camera stacking.[^fw2]

See also: [body comparison](../bodies/comparison.md#our-features-on-the-other-bodies).

### As a card mod

The same change, applied in RAM at start-up by our mod loader, works without a patched firmware.[^cam2] Each card mod
has an Off and On row in the camera's menu.

## Shot count

The number of shots can be set, from 3 to 8. The count is already a camera setting, with its own saved value. The
E-M5 III has no menu row for it, and always uses eight.

**The count is a setting, not a constant.** When focus bracketing and stacking are both on, the shooting sequence reads
`_bracketMaxShootCount` from setting 1448 (saved property `0x9842`). The OM-5 1.2 uses the same property as its setting
1459 `MODE_FOCUS_STACKING_NUMBER`. The E-M5 III has the setting and its saved value, but no menu row.[^fw3]

How to find it: the `_bracketMaxShootCount` symbol string leads to the sequence step. Setting 1448 has one getter.
Listing its callers gives every place that reads the count. There are 12 reads, 10 through the getter and 2 in an
interlock.[^fw3]

### The OM-5 menu row

The OM-5's menu offers 3 to 8 shots (six options).[^fix1] The row is row 2 of its Focus BKT page, titled "Set number of
shots". The E-M5 III has that string and the per-setting object for 1448 already.[^fw3]

Adding the row is a data change to the E-M5 III's Focus BKT page record and its copy. It needs one more row in the
list, plus one case in that page's viewer function.[^fw3]

How to find them: the page record is the one whose row list includes the Focus BKT rows. The viewer is the function
that greys out "Set number of shots" while stacking is on.

### Other settings that touch the count

- An interlock sets the count to 8 for one particular value of setting 24, and to its default otherwise. The OM-5 has
  the identical function.[^fw3]
- Setting 1549 is the effective focus-bracketing shot count. An interlock copies 1448 into it when focus BKT and
  stacking are both on, and setting 858 otherwise.[^fw3]
- The Focus BKT viewer blanks "Set number of shots" (858) while stacking is on. This is why the count has to be set
  with stacking off.[^fw3]

### Going above 8

Going above 8 needs wider arrays. The combine controller keeps 9 buffer handles in its object (OM-5: 16). DevRec
`recordMediaFocusStacking` clips to 9 (OM-5: 16). 9 is 8 frames plus the composite.[^fw3][^inf1]

So 3 to 8 shots is a menu row (or a forced value) only. 9 to 15 also needs those arrays, the compositor and the memory
checked.[^inf1]

### The merge

The native stack merge is request engine type 5 (shot kind 19). Its first step accepts 3 to 15 frames plus a reference
index, so the merge chain itself allows 15.[^fw4] It aligns each frame with motion vectors and an image-engine job 4
warp. It merges with jobs 5, 3, 6 and 7. The output is 4480 × 3360.[^fw4][^inf2]

See also: [image engine](../hardware/image-engine.md).

## Shot count on the camera

A test build made stacking use "Set number of shots", clamped to 3 to 8. Every native read of setting 1448 goes to one
small routine that returns the clamped value. 1448 itself is never written.[^fw1]

The same hooks also run as a card mod, together with the any-lens change as a second card mod. Our mod loader loads both
from the card, with nothing else flashed.[^cam2]

1. Set 5 shots with stacking off.
2. Switch stacking on.
3. The camera takes 5 frames and the composite, and stacking works on a lens stock refuses.[^cam2]

The native menu greys out "Set number of shots" while stacking is on. An OM-5-style row was the next step.[^cam2]

## Why the result is a JPEG

The manuals say the stacked picture is always a JPEG, whatever the image quality setting.[^man1] Live ND, Live
Composite and High Res Shot also merge several frames, yet they save a raw file. The difference is in what each merge
does to the pixels.

### What the stack does

The stack runs on developed colour images from start to finish.[^fw6]

1. **Develop.** The image pipe develops each raw frame into a colour image of 4736 × 3616 or 4480 × 3360. It holds
   brightness (Y) and colour difference (Cb, Cr) at 8 bits per value.
2. **Measure motion.** The motion detector compares a reduced copy of each frame with the reference frame. It gives a
   field of 22 × 16 motion vectors.
3. **Align.** Job 4 warps the frame cell by cell along those vectors and crops it to 4480 × 3360. This also undoes focus
   breathing, the small change of image size as the focus moves. The crop is why the stacked picture has a narrower
   view than a single frame.
4. **Split into detail levels.** Job 5 runs five times and turns the frame into six levels, from full size down to
   140 × 105. Each level holds the detail of one size range, which is called a Laplacian pyramid.
5. **Choose the sharpest frame.** Job 3 makes a one-plane weight map for each of the six levels, which says per pixel
   how much of the new frame to keep.
6. **Blend.** Job 6 blends each level of the new frame into the running result with its weight map.
7. **Rebuild.** Job 7 adds the levels back together, coarsest first, into one full-size image. The last pass writes
   it over the reference frame's buffer.

A frame whose motion estimate fails is skipped. If too many frames are skipped for the shot count, the merge gives up,
which is the "compositing failed" case in the manual.[^fw6]

This is the classic multi-resolution way to merge focus stacks. It needs full colour at every pixel. A raw frame has
only one colour per pixel, in a 2 × 2 pattern, so warping it, shrinking it into levels or blending neighbours would
mix red, green and blue samples. So the camera develops first. After that the result is an 8-bit YCbCr image cropped
to 4480 × 3360, and the raw compressor that writes the ORF file only takes a 5240 × 3912 sensor frame with 12 bits per
sample. Nothing in the stack produces such a frame, so the only file the camera can make is a JPEG.[^fw6][^inf3]

### The modes that keep raw

| mode | what the merge does | frames moved? | output |
|---|---|---|---|
| Live ND | averages N frames, sample by sample (OM-5 job 11) | no, tripod | 12-bit sensor frame, so raw and JPEG |
| Live Composite | keeps the brighter sample of the running result and the new frame (job 2) | no, tripod | sensor frame, so raw |
| High Res Shot, tripod | places 8 frames, shifted by known sensor steps, onto a finer grid (job 9) | only by exact steps, no resampling | raw |
| High Res Shot, handheld (OM-5) | measures motion and drops each colour sample onto four finer per-colour planes (job 14), then develops (jobs 15-17) | yes, but per colour | raw from the colour planes, JPEG from the developed image |
| Focus stacking | develops, warps, splits into levels, blends by sharpness (jobs 4, 5, 3, 6, 7) | yes, resampled | JPEG only |

*Multi-frame modes and why their output can or cannot be raw.[^fw6][^inf3]*

Averaging and lightening work on each sample alone, so the colour pattern of the sensor survives. Live ND's merge
writes a packed 12-bit frame into a normal capture buffer, and the camera then develops and saves it like any
single shot. Handheld High Res does move frames, but it keeps each colour on its own plane and never blends red with
green. Focus stacking has to blend neighbouring pixels, and that needs colour first.[^inf3]

### Could a raw stack work

In principle yes, but it would be a large project.[^inf3]

- **The easy part.** Saving a sensor-size frame as raw is proven. Our Live ND port wrote a merged frame into a capture
  buffer and the camera saved it as a normal shot.
- **The hard part.** The alignment would have to work on raw. One way is to split the mosaic into four quarter-size
  colour planes, warp each one with the same vectors, and interleave them again. Job 4 is built for the YCbCr layout,
  so this needs our own engine program.
- **The decision can stay in colour.** The weight maps from the native chain could be scaled up to the sensor size and
  applied to the four raw planes.
- **A simpler decision.** Sharpness could also be judged on a half-size grey image made by averaging each 2 × 2 Bayer
  block. Whole blocks are then taken from the sharpest frame, so the pattern stays intact. Once the frames are aligned,
  a soft weighted mix of blocks keeps the pattern too, because it mixes only samples of the same colour at the same
  place. A soft mix avoids the seams and the noise-chasing of a hard per-block choice. Alignment stays the hard
  part, because shifting by whole blocks moves the image in 2-pixel steps.
- **Limits.** Resampling a mosaic one colour at a time gives colour fringes on fine detail. The edges that warping
  leaves empty would need filling from the reference frame, or the raw would carry a crop.

A simpler route already exists. Focus bracketing takes each frame as a normal shot in the chosen image quality, so
raw frames can be stacked on a computer.[^inf3]

## Older bodies

The two older E-M5 bodies differ. The E-M5 II has stacking code with a differently shaped lens check, and the E-M5
(Mark I) has none.

- **E-M5 II 4.1.** In-camera stacking code is present (`MODE_FOCUS_STACKING_ONOFF`, `MODE_FOCUS_STACKING_ENABLED_LENS`,
  `DevRec_Rec::recordMediaFocusStacking`, "Wait For Combining Finish"). The E-M5 III-shaped
  `fcs_check_focus_stacking_enable` was not found by shape (best 13 of 25 instructions). So the lens gate needs its own
  trace before a patch. Whether the stock menu offers stacking was not checked.[^fw5]
- **E-M5 (Mark I) 2.3.** It has no stacking or focus-bracket strings. There is nothing to patch.[^fw5]

See also: [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Open questions

- The compositor behind `evTraCmpSts_StartCombine` was the next thing to find for counts above 8.[^inf1]

## Further reading

- The "Any-lens focus stacking patch" page, next to this one in the public notes, walks through the change step by step.
- [Image engine](../hardware/image-engine.md) explains the programs that align and merge the frames.

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware.
[^cam1]: Seen on our E-M5 III, 2026-10-19, with the recreated patch flashed.
[^fw2]: Read in the firmware of each body, 2026-11-20.
[^cam2]: Seen on our E-M5 III, 2026-11-22, with the changes loaded as card mods by our mod loader.
[^fw3]: Read in the firmware, 2026-11-05.
[^fix1]: Corrected 2026-11-05. The first reading was 3 to 15 shots. See [History](#history).
[^inf1]: Inferred, not traced or tested, 2026-11-05.
[^fw4]: Read in the firmware, 2026-11-06.
[^inf2]: Inferred, not traced or tested, 2026-11-06.
[^fw5]: Read in the firmware of the E-M5 II 4.1 and E-M5 (Mark I) 2.3, 2026-11-21.
[^fw6]: Read in the firmware, 2026-12-11. The stack's steps, buffer sizes and formats were read in the decompile of the type-5 request handlers. Job 6's blend was run in our emulator on 2026-12-05.
[^inf3]: Inferred, not traced or tested, 2026-12-11. The names of the job 3, 5 and 7 steps follow from their buffer sizes and order, not from their programs.
[^man1]: From the OM System manuals for the E-M5 Mark III and OM-5 Mark II.

## History

- 2026-11-05: the OM-5 menu was first thought to offer 3 to 15 shots. It offers 3 to 8.

