# Face and subject AF options

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

The E-M5 III can find several faces in a picture. On the OM-5 you can tap the one you want in focus.
Both cameras use the same [face and eye detector](face-detect.md), so we could add the OM-5's Face Selection
code to the E-M5 III without replacing the detector.[^fw1]

The [AF ports](#plan) were still proposals when we finished comparing settings, menu text and code.[^pol1]
The OM-1 and E-M1X also find birds and vehicles using a neural network, which the firmware calls deep
learning (DL).[^fw1][^fw3] In a [separate experiment](subject-detection-older-bodies.md#benchmark) we ran
the E-M1X network on our E-M5 III using XF2 test firmware.[^cam1]

## Summary

- The E-M5 III already has the OM-5 and OM-5 II face and eye detector. Face Selection, face priority release and
  the continuous AF (C-AF) options Center Start and Center Priority could be ported from the OM-5 in software.[^fw1]
- From the OM-1 firmware we infer that its detector needs both an extra processor core and an AI hardware block.
  The E-M5 III has neither. The E-M1X uses a programmable image engine of the kind the E-M5 III already has.[^fw1][^fw3]
- The E-M1 III, OM-5 and OM-5 II retain parts of the E-M1X detection code and share menu text with cameras that
  offer subject detection. All three lack the network and its weights, the numbers it learned during training.[^fw1][^fw3]

*Other cameras: Also on the OM-3, OM-1 II and OM-1. Not on most other cameras. [All cameras](../bodies/cameras.md).*

## Features by body

The port estimates are for adding each option to the stock E-M5 III 1.7 software. The largest change would be
replacing the tracker in MDET, the firmware's motion detection and tracking module.[^fw1]

| feature | E-M5 III | OM-5 1.2 | OM-5 II | port |
|---|---|---|---|---|
| face and eye detector (`TSK_FACE_FD/MAIN`, FD job) | yes | same | same | nothing to do[^fw1] |
| Face Selection (`MODE_FACE_SELECT`, touch on face select) | no | yes | yes | small to medium code port[^fw1] |
| Face priority release and custom switch | no | yes | yes | small[^fw1] |
| C-AF Center Start and Center Priority | no | yes | yes | medium, because it touches the AF sequence[^fw1] |
| new tracker (MDET "LAF", EMS1/EMS2, PDT) | old generation (`mdet_laf`) | new, about 270 KB | edited | big swap, own region[^fw1] |
| DL subject detection (`MDET_DL_*`, `fcs_coordinate_set_af_point_dl_*`) | absent | inactive code, no menu item | inactive code, shared menu text, no item in 1.1[^emu1] | **not portable** in the OM-1's form[^fw1] |

*Face, eye and subject features in each body's firmware. See the [tracker ranges](#address-reference) and [menu check](#menus-and-strings).*

## Subject detection hardware

The OM-1 firmware names CPU3 in detection requests and DML in completion messages. We infer that this extra
core drives the DML hardware block. Block 2 bank 11 holds five sets of weights of 9.3 MB each.[^fw1]
The E-M5 III has CPU2 (`IMGPRO_MDL_CPU2`), but lacks both CPU3 and DML, so it can't run the OM-1 detector.[^fw1]

We infer the same hardware path as the OM-1 on the
[OM-3 1.1](../bodies/comparison.md#om-3-11). Its six sets of weights match the OM-1 II's byte for byte.
The OM-1 has the first five.[^fw2]

That left the E-M1X. Its first chip sends pictures to the second and gets subjects back.
A diagnostic message (`DSP:%d_DL_CB`) suggested the image engine on the second chip ran detection.
We suspected the roughly 6.6 MB in block5 was learning data.[^fw2][^inf2]

Reading the table at the start of block5 let us separate programs from data. Entry 4 is a 432 KB network
program and four other entries hold weights of about 1.4 MB each. The second chip's MN103 processor starts the
program through the same image-engine registers the E-M5 III uses.[^fw3] Both E-M1X chips are TruePic VIII.
“TruePic IX format” describes the program's 320-bit instructions, a format also used by the E-M5 III.[^fw3]
That gave us a reason to [try the job on one chip](subject-detection.md#e-m1x).[^inf2]

See [E-M1 II and E-M1X](../hardware/soc-overview.md#e-m1-ii-and-e-m1x-the-same-chip-one-or-two-of-them)
and [the job bank and network](../hardware/soc-overview.md#e-m1x-subject-detection-the-second-chips-job-bank-and-network).

## Menus and strings

The OM-5 II contains the names Human, Birds and Dogs & Cats in its shared OM-series menu text.[^fw1]
When we ran OM-5 II 1.1 in om-emu, the AF menu offered Face & Eye Detection but no Subject Detection item.[^emu1]
Even the log line `[TARGET_PRIORITY] SUBJECT DETECT` refers to the face target toggle.[^fw1]

The E-M1 III 1.6 has the `MODE_SUBJECT_DETECT` key, `MDET_DL` code and the same “Tracking Subject”,
Motorsports and Trains strings as the OM-5 1.2.[^fw1] Those names show shared code and text. They don't show that you
can select the feature, and we haven't checked the E-M1 III's menus. On the E-M1X the corresponding code sends a picture to
the second chip. The [single-chip bodies](subject-detection.md#middle-generation) retain parts of that path
but have no network executor or weights.[^fw3][^fw1] Among the Olympus and OM System bodies we compared, we
found subject detection in stock firmware only on the E-M1X and the OM-1 family, including the OM-3.[^inf1][^fw2]

## Weight search

The OM-5 and OM-5 II have a buffer for a colour picture (ID `0x6600`). The code to prepare it appears as
movie-recorder info item 27, `MDET_DL_SET_RGB_IMAGE_PRM`.[^fw1] To see whether either camera could also
analyse that picture, we searched for data large enough to hold the network weights.

- No non-code blob over 100 KB with weight-like entropy exists in the OM-5 or OM-5 II block0. The largest is a 66 KB
  lookup table in the OM-5.[^fw1]
- Block4 is JPEG data.[^fw1]
- The OM-5 II's image-engine sub-block adds only about 130 KB.[^fw1]

## Plan

The proposed order starts with the smallest changes.[^pol1]

1. Face select and release priority, with the OM-5 as donor.
2. C-AF Center Start.
3. A study of the tracker swap.

Two scripts of our own, which we haven't published, support the work.[^fw1]

- One finds which functions use a given string. Note that objdump prints immediates in decimal.
- One lists the menu text of any body. English is language 5 on the OM-5 and OM-5 II, and language 8 on the E-M5 III
  and E-M1 III.

## Older bodies

Face and eye detection code is present on the E-M5 II and the E-M5 (Mark I), with `face_*`, `eye*` and `mdet_*`
strings, as on the E-M5 III. Neither has any deep-learning detection names.[^fw4] We have not checked the proposed ports on
either body. OM-1-style DL detection is impossible there for the same hardware reason as on the E-M5 III.[^inf3]

See [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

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
[^cam1]: Seen on our E-M5 III using XF2 test firmware, 2026-11-24.

## History

- 2026-11-05: an earlier check, cut short, said the E-M1 III 1.6 had none of the subject-detection key, code and
  strings. Corrected the same day.
- 2026-11-24: we had judged the E-M1X file unhelpful. Identifying its network job reopened the question of
  single-chip detection, and the job ran on our E-M5 III that day.[^fw3][^cam1]
- 2026-12-16: corrected “full menu” in the OM-5 II column to agree with the 1.1 emulator check.[^emu1]

