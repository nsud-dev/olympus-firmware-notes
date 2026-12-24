# Focus stacking

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-23.*

On the E-M5 III, switch on Focus Stacking and “Set number of shots” goes blank.
The camera takes eight pictures at different focus distances and combines them into a single JPEG.
Switch stacking off and you can choose how many pictures to take, but the camera makes no
composite.[^man1][^fw3]

The blank number belongs to focus bracketing. Stacking has a [shot count of its own](#shot-count),
saved in the camera’s settings. The OM-5 has a menu entry for it. The E-M5 III has
the setting too, but no corresponding menu entry.[^fw3]

## Summary

- On our E-M5 III running test firmware based on version 1.7, we borrowed the bracketing control
  to set the stack size from three to eight.[^fw1][^emu1] We [tried it with five](#shot-count-on-the-camera).[^cam2]
- The [lens check](#lens-check) can also stop you turning stacking on. Our first patch let us stack
  with a lens the camera refused. The general lens-type check still applies.[^fw1][^cam1]
- We tested both changes as card mods. Our mod loader applies them in memory at start-up.[^cam2]
- The camera [aligns and blends](#why-the-result-is-a-jpeg) the frames after developing them into
  colour images. That’s why the composite is a JPEG even when you shoot raw.[^fw6][^inf3]

## Other cameras

Most recent Olympus and OM System bodies stack focus in the camera, and most share the same lens check. The table shows
where the change would carry over.

| camera | in-camera stacking | the lens-check patch |
|---|---|---|
| OM-5, OM-5 II | yes | same branch, not tried |
| E-M1 III | yes | same branch, not tried |
| OM-1, OM-1 II, OM-3 | yes | same branch, not tried |
| E-M5 III | yes | works |
| E-M5 II | [code present, menu not checked](#older-bodies) | the check is shaped differently, so it needs its own work |
| E-M5 (Mark I) | no | nothing to patch |
| PEN-F | no | no in-camera stacking |

*In-camera stacking and the lens-check change on each body. Read in each body's firmware.[^fw2][^fw5][^fw7]*

A code comparison found the same lens-check function on the E-M1 II and E-M1X.[^fw8] We haven't checked their stacking menus or
tried the change on them.

## Lens check

The lens check has two parts, a lens-type test and a per-lens "supports stacking" flag. We changed one branch so the
flag no longer matters, and stacking works with lenses the camera otherwise refuses. The lens-type test still applies.
It refuses certain lens IDs, and we haven't matched those IDs to lens names.[^fw1]

**How to find it.** The check is the function that prints the debug string
`fcs_check_focus_stacking_enable stacking`. Search block0 (the main program) for that string and follow the one function that references
it. It has a single caller, in the focus-stacking setup path.[^fw1]

**What it does.** It starts with result = 0 and makes two calls.[^fw1]

1. The first is a lens-type check shared with eight other callers. It reads the same lens-info field the
   Panasonic-lens test reads.
2. The second returns 1 when the attached lens's "supports stacking" flag is set. The firmware sets it for a built-in
   list of Olympus lenses.

Each call is followed by a compare and a short forward `bne` to the return. Only if both pass does it set
result = 1.[^fw1]

**The patch.** Turn the `bne` after the second call into two `nop`s. Any lens that passes the lens-type check is then
allowed. The first check stays, because eight other features use it. The original IDA patch, made before this project,
did the same. We recreated it, flashed it, and it works.[^cam1] The
[patch page](../patches/focus-stacking-any-lens.md) walks through finding the function and the change.

### Other bodies

The same function exists on the OM-5 1.2, OM-5 II 1.1, E-M1 III 1.6, OM-1 1.9 and OM-1 II 1.3. It is found by the same
debug string and has the same two-call shape and the same branch. So the one-branch change would carry over. It has not
been tried on any of them. The OM-3 1.1 has the [same check](../bodies/comparison.md#om-3-11) and is also untried.[^fw7] The PEN-F 3.1
has no in-camera stacking.[^fw2]

See also: [body comparison](../bodies/comparison.md#our-features-on-the-other-bodies).

### As a card mod

Our mod loader applied the lens change in RAM at start-up on the camera.[^cam2] The change has its own row in the
loader's menu. In the emulator, with that row set to Off, the change was not loaded at the next start.[^emu1]

## Shot count

The stock E-M5 III uses eight frames for a stack. When stacking is off, the shooting sequence
uses the number you choose in Focus BKT (setting 858). Switch stacking on and it reads
setting 1448 instead.[^fw3]

Both the E-M5 III and the OM-5 save the stack size under property `0x9842`.
On the OM-5 1.2 it’s setting 1459, `MODE_FOCUS_STACKING_NUMBER`.[^fw3]

The string `_bracketMaxShootCount` leads to the step that reads the count. We found twelve reads
of setting 1448. Ten go through its getter. The other two are in the interlock that chooses which
count to use.[^fw3]

### The OM-5 menu row

The OM-5's menu offers 3 to 8 shots (six options).[^fix1] The row is row 2 of its Focus BKT page, titled "Set number of
shots". The E-M5 III has that string and the per-setting object for 1448 already.[^fw3]

We haven't added this row to the E-M5 III. Our mod [borrows the bracketing number](#shot-count-on-the-camera) instead.
Adding it would be a data change to the Focus BKT page record and its copy. It needs one more row in the
list, plus one case in that page's viewer function.[^fw3]

How to find them: the page record is the one whose row list includes the Focus BKT rows. The viewer is the function
that blanks "Set number of shots" while stacking is on.

### Other settings that touch the count

- An interlock sets the stack count (1448) to 8 for one value of setting 24, the shooting mode, and to its
  default otherwise. We haven't identified which mode that value is. The OM-5 has the identical function.[^fw3]
- Setting 1549 is the effective focus-bracketing shot count. An interlock copies 1448 into it when focus BKT and
  stacking are both on, and setting 858 otherwise.[^fw3]
- The Focus BKT viewer blanks "Set number of shots" (858) while stacking is on. With our mod, this is why you set the
  count before switching stacking on.[^fw3]

### Going above 8

We haven't tried more than eight frames, and our mod stops there. The [merge](#the-merge) itself looks
ready for more. Its first check accepts as many as fifteen input frames. The E-M5 III has to keep track of the finished picture too.
Its controller has nine places to record image buffers, and the recording code also stops at
nine. Eight exposures and the composite use all of them.[^fw3][^fw4][^inf1]

The OM-5 has sixteen places in both paths, yet its menu still stops at eight.[^fw3][^fix1]
The size of a buffer table alone tells you very little about what you can select on the camera.

### The merge

For a focus stack the camera submits a type 5 request (shot kind 19).[^fw4][^inf2] The first step checks
the input count, from 3 to 15, and the index of the frame to use as a reference.[^fw4]
The [image engine](../hardware/image-engine.md#the-focus-stack-pipeline) aligns and blends
the pictures. On the E-M5 III the result measures 4480 × 3360 pixels.[^fw6][^inf2]

## Shot count on the camera

On our E-M5 III we set “Set number of shots” to five with stacking off, then turned
stacking on. It took five frames and produced the composite. We also stacked with a lens the stock firmware refused.[^cam2]

We had changed what the firmware reads at the twelve places that ask for setting 1448.
Each now gets the bracketing count, limited to the range 3 to 8. The saved value of 1448
stays untouched.[^fw1][^fw3] The shot count and lens check were separate card mods in
these tests.[^cam2]

## Why the result is a JPEG

The E-M5 III manual promises a single JPEG. The OM-5 II manual adds that you get one whatever the image quality
setting, and the E-M5 III's merge gives no reason to expect a raw file either.[^man1][^inf3] Other modes,
including Live ND on the OM-5, can merge frames and still save a raw file. The difference is in what each merge
does to the pixels.

### What the stack does

The E-M5 III develops each frame before aligning it. Small programs on the [image engine](../hardware/image-engine.md),
which the firmware calls jobs, then do the work. We traced the buffer sizes and the order of the jobs
in the firmware. We ran the blend in an emulator and inferred the roles of jobs 3, 5 and 7.[^fw6][^inf3]

1. **Develop.** The image pipe develops each raw frame into a colour image of 4736 × 3616 or 4480 × 3360. It holds
   brightness (Y) and colour difference (Cb, Cr) at 8 bits per value.
2. **Measure motion.** The motion detector compares a reduced copy of each frame with the reference frame. It gives a
   field of 22 × 16 motion vectors.
3. **Align.** Job 4 warps the frame cell by cell along those vectors and crops it to 4480 × 3360. This also undoes focus
   breathing, the small change of image size as the focus moves. The crop is why the stacked picture has a narrower
   view than a single frame.
4. **Split into detail levels.** Job 5 runs five times and appears to turn the frame into six levels, from full size down to
   140 × 105. Each level holds the detail of one size range, which is called a Laplacian pyramid.
5. **Weight the detail.** From the buffers and their order, we think job 3 makes a weight map for each
   level. Each value tells the blend how much of the new frame to keep at that spot.[^inf3]
6. **Blend.** Job 6 blends each level of the new frame into the running result with its weight map.
7. **Rebuild.** Job 7 appears to add the levels back together, coarsest first, into one full-size image. The last pass writes
   it over the reference frame's buffer.

A frame whose motion estimate fails is skipped. If too many frames are skipped for the shot count, the merge gives up,
which is the "compositing failed" case in the manual.[^fw6]

By the time the camera blends two frames, it has a brightness value for every pixel
and two colour differences for each 2 × 2 block. The blend produces another image in that format.
The E-M5 III’s normal raw writer expects one 12-bit sensor sample at each position on
a 5240 × 3912 grid. The stack never produces that grid.[^fw6][^inf3]

### The modes that keep raw

| mode | what the merge does | frames moved? | output |
|---|---|---|---|
| Live ND | averages N frames, sample by sample (OM-5 job 11) | no, tripod | 12-bit sensor frame, so raw and JPEG |
| Live Composite | probably keeps the brighter sample of the running result and the new frame (job 2) | no, tripod | sensor frame, so raw |
| High Res Shot, tripod | places 8 frames, shifted by known sensor steps, onto a finer grid (most likely job 9) | only by exact steps, no resampling | raw |
| High Res Shot, handheld (OM-5) | measures motion and drops each colour sample onto four finer per-colour planes (job 14), then develops (jobs 15-17) | yes, but per colour | raw from the colour planes, JPEG from the developed image |
| Focus stacking | develops, warps, splits into levels, blends by sharpness (jobs 4, 5, 3, 6, 7) | yes, resampled | JPEG only |

*Multi-frame modes and why their output can or cannot be raw.[^fw6][^inf3]*

Averaging and lightening work on each sample alone, so the colour pattern of the sensor survives. Live ND's merge
writes a packed 12-bit frame into a normal capture buffer, and the camera then develops and saves it like any
single shot. Handheld High Res does move frames, but it keeps each colour on its own plane and never blends red with
green. The E-M5 III focus stack works on pixels that already contain colour.[^inf3]

### Could a raw stack work

In principle yes, but it would be a large project.[^inf3]

- **The easy part.** Our [Live ND port](live-nd.md) on the E-M5 III already wrote a merged raw frame into a capture
  buffer, and the camera developed and saved it as a normal photo. We have no record of a raw file saved that way.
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

- Would the E-M5 III have enough memory for a longer stack if we enlarged both [buffer tables](#going-above-8)? The input check alone cannot tell us.[^inf1]

## Further reading

- [Any-lens focus stacking patch](../patches/focus-stacking-any-lens.md) walks through the change step by step.
- [Image engine](../hardware/image-engine.md) explains the programs that align and merge the frames.

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^emu1]: Run in our emulator, 2026-11-22. It doesn't model the shooting sequence, so it checked the limits and the Off setting, not a stack.
[^fw1]: Read in the E-M5 III 1.7 firmware.
[^cam1]: Seen on our E-M5 III, 2026-10-19, with the recreated patch flashed.
[^fw2]: Read in the firmware of each body, 2026-11-20.
[^cam2]: Seen on our E-M5 III, 2026-11-22, with the changes loaded as card mods by our mod loader.
[^fw3]: Read in the E-M5 III 1.7 and OM-5 1.2 firmware, 2026-11-05.
[^fix1]: Corrected 2026-11-05. The first reading was 3 to 15 shots. See [History](#history).
[^inf1]: Inferred, not traced or tested, 2026-11-05.
[^fw4]: Read in the firmware, 2026-11-06.
[^inf2]: Inferred, not traced or tested, 2026-11-06.
[^fw5]: Read in the firmware of the E-M5 II 4.1 and E-M5 (Mark I) 2.3, 2026-11-21.
[^fw6]: Read in the firmware, 2026-12-11. The stack's steps, buffer sizes and formats were read in the decompile of the type-5 request handlers. Job 6's blend was run in our emulator on 2026-12-05.
[^fw7]: Read in the OM-3 1.1 firmware, 2026-11-24. Not tried on a camera.
[^fw8]: Compared across firmware, 2026-12-07. Not run on a camera.
[^inf3]: Inferred, not traced or tested, 2026-12-11. The names of the job 3, 5 and 7 steps follow from their buffer sizes and order, not from their programs.
[^man1]: From the [E-M5 Mark III manual, p. 134](https://download.omsystem.com/pages/inst/em5m3/manual_em5m3_ENU.pdf#page=134) and the OM-5 Mark II manual, p. 252.

## History

- 2026-12-23: We said the merge needs full colour at every pixel. It stores colour once for each 2 × 2 block.
- 2026-12-19: Separated the bracketing and stacking counts. Corrected the claim that all raw-producing modes leave frames in place. Handheld High Res moves frames too, but keeps the samples of each colour on separate planes.

- 2026-11-05: the OM-5 menu was first thought to offer 3 to 15 shots. It offers 3 to 8.

