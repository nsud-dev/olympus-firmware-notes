# Subject detection

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-11.*

Subject detection is how a camera finds birds, animals and vehicles in the picture, so autofocus can stay on them. It
runs a neural network, and each Olympus and OM System body generation runs that network in a different place, or not
at all. How the camera keeps focus on a detected subject is on [Subject tracking](subject-tracking.md). Our own
research into running detection on the E-M5 III is on
[Bringing subject detection to older bodies](subject-detection-older-bodies.md).

## Summary

- From the E-M1X firmware we infer that the first chip sends live-view pictures to the second, whose image engine
  runs the network. The OM-1 family uses a separate AI hardware block (DML), driven from an extra processor core
  (CPU3).[^fw1]
- The E-M1X network has 25 layers and does 143 million multiply-adds on a 480 × 480 picture, with 16-bit integer
  weights. It finds a body, a head and an eye for each subject.[^fw1]
- The OM-1 offers the detector a picture 30 times a second, or 60 in its faster mode. By default it picks the
  body. In tracking, AF can also use the tracker's position.[^fw1][^fw3]
- The E-M1 III, OM-5 and OM-5 II retain parts of the E-M1X's picture and autofocus code but lack the network and
  weights.[^fw1]
- The E-M5 III's one chip is the same kind (dc13, the TruePic VIII generation) that we think the E-M1X uses for
  detection on its second chip.[^fw1][^inf1]

*Other cameras: Also on the OM-3, OM-1 II and OM-1. Not on most other cameras. [All cameras](../bodies/cameras.md).*

## Detection by body generation

A network is a long chain of simple sums over the picture. To keep up with a moving subject the camera has to
repeat that work while it continues to produce live view.[^fw1]

| | E-M1X 2.4 | OM-1, OM-1 II, OM-3 | E-M1 III, OM-5, OM-5 II | E-M5 III 1.7 |
|---|---|---|---|---|
| chip | two dc13 chips (TruePic VIII class)[^inf1] | TruePic X | one dc13 chip | one dc13 chip |
| where the network runs | image engine of the second chip[^inf1] | DML block, driven from CPU3 | nowhere (master-side code only) | nowhere in stock |
| weights | 4 × 1.4 MB of 16-bit weights in a roughly 6.6 MB bank that also holds programs | 5 (OM-1) or 6 (OM-1 II, OM-3) weight sets of 9.3 MB | none | none |
| picture to the network | sent from the first chip to the second | handed to CPU3 | (sender stub) | (none) |
| results back | over a serial link to the first chip | from CPU3 | | |

*How each body generation runs detection.[^fw1]*

See also: [Chip overview](../hardware/soc-overview.md) and [body comparison](../bodies/comparison.md).

As we read it, the E-M1X's first chip can carry on producing live view while the second works on a picture.[^inf1]
On our E-M5 III using XF2 test firmware the image engine ran the network while live view continued on
the same chip.[^fw1][^cam1]

```mermaid
flowchart LR
  subgraph X["E-M1X"]
    direction TB
    A1["First chip<br/>live view"] -- "pictures" --> A2["Second chip<br/>network on its image engine"]
    A2 -- "subjects" --> A1
  end
  subgraph E["E-M5 III experiment"]
    B1["One chip<br/>live view alongside<br/>the network job"]
  end
  X ~~~ E
```

*The E-M1X design inferred from its firmware and the [live-view experiment](subject-detection-older-bodies.md#benchmark) on our E-M5 III.[^fw1][^cam1]*

### E-M1X

I'd expected the E-M1X to run detection on a CPU, or perhaps on dedicated hardware like the
[face detector](face-detect.md). It hadn't occurred to me to use the image engine for this.[^note1]

The firmware holds another complete MN103 program, with the greeting `Hello DC13's Slave System`. We take it to be the
program for a second TruePic VIII chip.[^inf1] Among the programs it loads for its image engine are jobs for
handheld high resolution shots. In the [same bank](../hardware/soc-overview.md#e-m1x-subject-detection-the-second-chips-job-bank-and-network)
we found the program for the entire detection network.[^fw1]

I thought that was a particularly clever use of the image engine. For the first time I could imagine trying
subject detection on the E-M5 III, even if it ran slowly.[^note1] Its one chip has a programmable image
engine too.[^fw1]

We compared the E-M1X network program with 93 image-engine programs from five camera models.
Of its 6,759 instructions, 6,621 used only field values we'd seen before.[^fw1] The comparison couldn't
tell us whether the engine could handle the unfamiliar instructions or how much time a pass would leave
for live view. We could [try the whole job on the E-M5 III](subject-detection-older-bodies.md#benchmark).

As we read it, the second chip loads the weights at start-up. For each picture it processes, it sends
a list of subjects back to the first chip for autofocus.[^inf1] The network program, the weights and the names of the
messages are all there in the firmware.[^fw1] How the two chips share the work is our inference from them.

```mermaid
flowchart TD
  subgraph M["First dc13 chip"]
    LV["Live view"]
    AF["Subject list, AF"]
  end
  subgraph S["Second dc13 chip"]
    Q["Picture queue"]
    IE["Image engine<br/>network job"]
  end
  LV -- "pictures" --> Q
  Q --> IE
  IE -- "subjects" --> AF
```

*Detection across the E-M1X's two chips, inferred from the firmware.[^inf1] Grey boxes are chip edges. Arrows show data flow.*

| from | to | what moves | path | started by | how often |
|---|---|---|---|---|---|
| first chip, live view | second chip | live-view pictures (`MDET_DL_SND_IMG`) | chip-to-chip link (`CCI` in the firmware) | first chip | not traced |
| picture queue | image engine | one picture per pass | an image-engine job | second chip | not traced |
| second chip | first chip | the subject list | serial link (UART) | second chip | per pass |

*Transfers in E-M1X detection. The names are read in the firmware, and the route between the chips is inferred.[^fw1][^inf1] How often the E-M1X runs the job has not been traced.*

- The network job is 432 KB in the same 320-bit instruction format as the E-M5 III's own jobs.[^fw1]
- Four int16 weight sets of about 1.4 MB each are loaded at boot.[^fw1]
- Subjects are motor sports, aircraft, trains and birds.[^fw1]
- The network has 25 layers and 143 million multiply-adds at 480 × 480, with int16 weights and activations.[^fw1]
- Its head has 80 channels, read as 10 anchors × 8 values: a box, an objectness score and three part scores. The parts
  are body, head and eye.[^fw1]

### OM-1 family

Detection runs on CPU3 and the DML block.[^fw1]

- A 1/240 s phase counter hands a picture to the detector every 8 ticks (30 a second) or every 4 (in 60 a second
  mode).[^fw1]
- The newest frame wins.[^fw1]
- On the OM-1 1.9, detection can pause to save power. One way needs the setting on, five checks in a row
  with no valid body and no motion found by the motion search.[^fw3]
- On the OM-1 1.9, a valid detection can move the tracker onto the box, even when the chosen part hasn't changed. The
  tracker can also [search round matched subjects](subject-tracking.md#one-detection-and-the-next-frame).[^fw3]
- The body is the default part for single AF (S-AF), continuous AF (C-AF) and tracking. Which position AF uses
  [depends on the route through the code](subject-tracking.md#one-detection-and-the-next-frame).[^fw1][^fw3]

### Middle generation

The E-M1 III, OM-5 and OM-5 II retain the first chip's side of the design, including code for sending pictures,
keeping a subject list and setting AF points. There is no second chip to receive the picture, and none of the
three carries a network or weights.[^fw1] In the OM-5 II 1.1 firmware the three
[AF-point setters](subject-tracking.md#tracking-start-source) for detected subjects are empty.[^fw2]
The subject names survive in shared menu text. The [OM-5 II menu check](af-detect.md#menus-and-strings)
found no way to select them.[^emu1]

## Further reading

- [Subject tracking](subject-tracking.md)
- [Bringing subject detection to older bodies](subject-detection-older-bodies.md)
- [Face and subject AF options](af-detect.md)
- [Image engine](../hardware/image-engine.md)
- [Chip overview](../hardware/soc-overview.md)

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware of each body, 2026-11-24 to 2026-11-26.
[^fw2]: Read in the OM-5 II 1.1 firmware, 2026-11-25.
[^fw3]: Read in the OM-1 1.9 firmware, 2026-12-29 and 2026-12-30.
[^inf1]: Inferred from the E-M1X 2.4 firmware, 2026-11-24 to 2026-11-26. Not tested on that camera.
[^emu1]: Seen in om-emu running OM-5 II 1.1, 2026-11-05.
[^cam1]: Seen on our E-M5 III using XF2 test firmware, 2026-11-24.
[^note1]: Recollection of the 2026-11-24 investigation, recorded 2026-12-14.

## History

- 2026-12-30: We described the E-M1X's two-chip design as something we read directly in the firmware. We found the
  program, weights and message names. How the chips share the work is inferred.[^inf1]
- 2026-12-30: We said AF always went to the body in tracking. The body is the default part, but one route
  uses the tracker's position.[^fw3]
- 2026-12-30: We described a slower rate after five empty passes. The OM-1 1.9 can skip passes altogether.
  The five are checks by the tracker.[^fw3]
- 2026-12-30: we said the OM-1's tracker moved onto a detection only when the chosen part was new, and otherwise used
  detections only as search windows. A valid part can be copied even if it hasn't changed.[^fw3]
- 2026-12-11: our engine program, models, benchmarks and autofocus tests moved to [Bringing subject detection to older bodies](subject-detection-older-bodies.md), so this page explains how the cameras detect subjects.

