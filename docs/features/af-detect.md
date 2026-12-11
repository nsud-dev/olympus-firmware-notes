# Face and subject AF options

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-11.*

The E-M5 III already finds faces and eyes, with the same detector as the OM-5 and OM-5 II. Newer OM System bodies add
subject detection for birds, animals and vehicles, and more face and eye options. A few of those options, from the
OM-5, are ordinary code that could be ported. Subject detection with a neural network, which the firmware calls deep
learning (DL), is different. The OM-1 runs it on an extra processor core and an AI hardware block that the E-M5 III
doesn't have.

The research is done and nothing has been built.[^pol1] Our own work on subject detection for the E-M5 III takes another route, and is on
[Bringing subject detection to older bodies](subject-detection-older-bodies.md).

## Summary

- The E-M5 III has the same face and eye detector as the OM-5 and OM-5 II, so there is nothing to port.[^fw1]
- Face Selection, face priority release and the continuous AF (C-AF) options Center Start and Center Priority are
  ordinary OM-5 code that could be ported.[^fw1]
- The OM-1's subject detection runs on an extra processor core and an AI hardware block, with five sets of network
  weights of 9.3 MB each. The E-M5 III has neither the core nor the block.[^fw1]
- The E-M1X runs its network as image-engine work on a chip of the E-M5 III's family. Our own research follows that
  route.[^fw3][^inf2]
- The E-M1 III, OM-5 and OM-5 II carry dead subject-detection code and shared menu text, but no network or weights. A
  menu string on its own is not a feature.[^fw1]

*Other cameras: Also on the OM-3, OM-1 II and OM-1. Not on most other cameras. [All cameras](../bodies/cameras.md).*

## Features by body

The table sorts each face, eye and subject feature by what the three bodies contain and how big a port would be.
MDET is the firmware's motion-detect and tracking module. If this goes ahead, the plan starts with face selection and
face priority.

| feature | E-M5 III | OM-5 1.2 | OM-5 II | port |
|---|---|---|---|---|
| face and eye detector (`TSK_FACE_FD/MAIN`, FD job) | yes | same | same | nothing to do[^fw1] |
| Face Selection (`MODE_FACE_SELECT`, touch on face select) | no | yes | yes | small to medium code port[^fw1] |
| Face priority release and custom switch | no | yes | yes | small[^fw1] |
| C-AF Center Start and Center Priority | no | yes | yes | medium, because it touches the AF sequence[^fw1] |
| new tracker (MDET "LAF", EMS1/EMS2, PDT) | old generation (`mdet_laf`) | new, about 270 KB | edited | big swap, own region[^fw1] |
| DL subject detection (`MDET_DL_*`, `fcs_coordinate_set_af_point_dl_*`) | absent | dead code, no menu | dead code and full menu | **not portable** in the OM-1's form |

*Face, eye and subject features in each body's firmware. Tracker ranges are in the address reference.*

## Subject detection hardware

DL subject detection is dead inherited code in the E-M1 III, OM-5 and OM-5 II. No image of theirs has a network
executor or weights.[^fw1] The `[TARGET_PRIORITY] SUBJECT DETECT` log line is the face target toggle, not subject
detection.[^fw1]

On the OM-1, subject detection runs on CPU3, the extra core, and the DML AI hardware block, with five sets of network
weights of 9.3 MB each in block 2 bank 11. The E-M5 III has no CPU3 and no DML.[^fw1] The OM-3 1.1 has the same hardware path. It also carries
the OM-1 II's six weight sets byte for byte, where the OM-1 has the first five.[^fw2] See also:
[OM-3](../bodies/comparison.md#om-3-11).

So the OM-1's form of DL detection needs OM-1-class hardware.[^fw1]

The E-M1X (two TruePic VIII chips) was the only open case. Its file shows the following.[^fw2]

- Its detection runs on the second dc13 chip, most likely as image-engine work.[^fw2][^inf2]
- Its block5 holds about 6.6 MB of likely learning data.[^inf2]
- The network is one TruePic IX-format job of 432 KB plus four weight blocks of 1.4 MB, in its block5.[^fw3]
- The second chip's MN103 runs it with the E-M5 III's engine registers.[^fw3]
- That chip is of the E-M5 III's family, so detection in the E-M1X's style is not ruled out on the E-M5 III.[^inf2]

The E-M1X has a spare image engine to itself, so it has more headroom. Our own research runs a detection network of
our own on the E-M5 III's image engine. It is described in
[Bringing subject detection to older bodies](subject-detection-older-bodies.md).

See also: [E-M1 II and E-M1X](../hardware/soc-overview.md#e-m1-ii-and-e-m1x-the-same-chip-one-or-two-of-them)
and [the job bank and network](../hardware/soc-overview.md#e-m1x-subject-detection-the-second-chips-job-bank-and-network).

## Menus and strings

A setting name or a menu string is not a feature. Before treating something as portable, confirm there is reachable
code behind it, or run the menu in the emulator.

- The OM-5 II 1.1 in om-emu shows only AF > Face & Eye Detection. It has no Subject Detection item.[^emu1]
- The Human, Birds and Dogs & Cats strings are shared OM-series GUI text.[^fw1]
- The E-M1 III 1.6 does not ship subject detection. It has the `MODE_SUBJECT_DETECT` key, MDET_DL code and the same
  "Tracking Subject", Motorsports and Trains GUI strings as the OM-5 1.2, but no shipped feature.[^fw1]
- Among Olympus and OM System bodies, only the E-M1X (two TruePic VIII chips) and the OM-1 family shipped subject
  detection.[^inf1]

## Weight search

A network needs its weights. We searched the OM-5 and OM-5 II firmware for any data that could hold them.

- No non-code blob over 100 KB with weight-like entropy exists in the OM-5 or OM-5 II block0. The largest is a 66 KB
  lookup table in the OM-5.[^fw1]
- Block4 is JPEG data.[^fw1]
- The OM-5 II's image-engine sub-block adds only about 130 KB.[^fw1]
- The DL RGB preparation is movie-recorder info item 27, `MDET_DL_SET_RGB_IMAGE_PRM`.[^fw1]
- The E-M5 III does have a CPU2 (`IMGPRO_MDL_CPU2`).[^fw1]

## Plan

The portable options come in order of size, smallest first.

1. Face select and release priority, with the OM-5 as donor.
2. C-AF Center Start.
3. A study of the tracker swap.

Two scripts support the work.[^fw1]

- A function-to-string cross-reference script. Note that objdump prints immediates in decimal.
- A dump of the GUI strings of any body. English is language 5 on the OM-5 and OM-5 II, and language 8 on the E-M5 III
  and E-M1 III.

## Older bodies

Face and eye detection code is present on the E-M5 II and the E-M5 (Mark I), with `face_*`, `eye*` and `mdet_*`
strings, as on the E-M5 III. Neither has any deep-learning detection names.[^fw4] So nothing from the portable list has
been checked on them. OM-1-style DL detection is impossible there for the same hardware reason as on the E-M5 III.[^inf3]

See also: [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Further reading

- [Face and eye detection](face-detect.md) explains how the existing face detector works.
- [Camera comparison](../bodies/comparison.md) lists what each camera has.

## Address reference

Block0 addresses (base `0x60021020`) unless noted.

| item | body | address |
|---|---|---|
| old tracker (`mdet_laf`) | E-M5 III 1.7 | from `0x605e8000` |
| new tracker | OM-5 1.2 | `0x6062c000` to `0x60670000` |
| DL subject detection buffer | OM-5, OM-5 II | buffer `0x6600` |
| largest non-code blob, a 66 KB lookup table | OM-5 1.2 | `0x6080f320` |

*Tracker code ranges, the DL buffer id and the largest blob found in the weight search.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware, 2026-11-05.
[^fw2]: Read in the firmware, 2026-11-24.
[^fw3]: Read in the E-M1X firmware, later on 2026-11-24.
[^fw4]: Read in the firmware of the E-M5 II and E-M5 (Mark I), 2026-11-21.
[^inf1]: Inferred for the list of products, 2026-11-05. The strings were read in the firmware.
[^inf2]: Inferred from the E-M1X firmware, 2026-11-24.
[^inf3]: Inferred, 2026-11-21.
[^emu1]: Seen in om-emu running the OM-5 II 1.1 firmware, 2026-11-05.
[^pol1]: Project status, 2026-11-05.

## History

- 2026-11-05: an earlier check, cut short, said the E-M1 III 1.6 had none of the subject-detection key, code and
  strings. Corrected the same day.
- 2026-11-24: the E-M1X (two TruePic VIII chips) had been the only open case, and its file was judged not useful. Its
  file then showed detection on the second dc13 chip, so the verdict for E-M1X-style detection is open again.

