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

- The E-M1X runs its network on the image engine of a second, otherwise spare chip. The OM-1 family runs it on a
  separate AI hardware block (DML), driven from an extra processor core (CPU3).[^fw1]
- The E-M1X network has 25 layers and does 143 million multiply-adds on a 480 × 480 picture, with 16-bit integer
  weights. It finds a body, a head and an eye for each subject.[^fw1]
- The OM-1 offers the detector a picture 30 times a second, or 60 in its faster mode. By default it puts the AF point
  on the subject's body, in single AF (S-AF), continuous AF (C-AF) and tracking alike.[^fw1]
- The E-M1 III, OM-5 and OM-5 II carry the E-M1X's picture sender, subject list and AF-point setters, but no network
  or weights.[^fw1]
- The E-M5 III's one chip is the same kind (dc13, the TruePic VIII generation) that the E-M1X uses for detection on
  its second chip.[^fw1] Our research into
  using it is on [Bringing subject detection to older bodies](subject-detection-older-bodies.md).

*Other cameras: Also on the OM-3, OM-1 II and OM-1. Not on most other cameras. [All cameras](../bodies/cameras.md).*

## Detection by body generation

Subject detection uses a neural network. A network is a long chain of simple sums over the picture. It needs a lot of
arithmetic, so each camera generation found a different place to run it.

| | E-M1X 2.4 | OM-1, OM-1 II, OM-3 | E-M1 III, OM-5, OM-5 II | E-M5 III 1.7 |
|---|---|---|---|---|
| chip | two dc13 chips (TruePic VIII class) | TruePic X | one dc13 chip | one dc13 chip |
| where the network runs | image engine of the second chip | DML block, driven from CPU3 | nowhere (master-side code only) | nowhere in stock |
| weights | about 6.6 MB data block on the second chip, 4 × 1.4 MB int16 networks | 5 (OM-1) or 6 (OM-1 II, OM-3) weight sets of 9.3 MB | none | none |
| picture to the network | sent from the first chip to the second | handed to CPU3 | (sender stub) | (none) |
| results back | over a serial link to the first chip | from CPU3 | | |

*How each body generation runs detection.[^fw1]*

See also: [Chip overview](../hardware/soc-overview.md) and [body comparison](../bodies/comparison.md).

The E-M1X gives detection a whole spare chip. The E-M5 III has one chip of the same kind, so a network there would
have to share one engine with live view. Our [benchmark](subject-detection-older-bodies.md#benchmark) shows it fits.

```mermaid
flowchart LR
  subgraph X["E-M1X"]
    direction TB
    A1["First chip<br/>live view"] -- "pictures" --> A2["Second chip<br/>network on its image engine"]
    A2 -- "subjects" --> A1
  end
  subgraph E["E-M5 III"]
    B1["One chip<br/>live view and network<br/>share one image engine"]
  end
  X ~~~ E
```

*The E-M1X gives detection a whole spare chip. On the E-M5 III, live view and a network would share one engine.*

### E-M1X

The E-M1X splits detection across its two chips. The second chip runs its own MN103 program and greets with
"Hello DC13's Slave System".[^fw1]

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

*Detection across the E-M1X's two chips. Grey boxes are chip edges. Arrows show data flow.*

| from | to | what moves | path | started by | how often |
|---|---|---|---|---|---|
| first chip, live view | second chip | live-view pictures (`MDET_DL_SND_IMG`) | from chip to chip, link not named | first chip | not traced |
| picture queue | image engine | one picture per pass | an image-engine job | second chip | not traced |
| second chip | first chip | the subject list | serial link | second chip | per pass |

*Transfers in E-M1X detection.[^fw1] How often the E-M1X runs the job has not been traced.*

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
- After 5 empty passes it drops into a power-saving rate.[^fw1]
- The tracker snaps onto a detection only when the chosen part is new. Otherwise detections only act as search windows
  for the tracker, up to 8 of them.[^fw1]
- The default part is the body, for S-AF, C-AF and tracking alike.[^fw1]

### Middle generation

The E-M1 III, OM-5 and OM-5 II carry the master half of the E-M1X design. That is the picture sender, the subject list
and the AF-point setters. None of them carries a network or weights. Their menus show subject names because the menu
text is shared across the range.[^fw1]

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

## History

- 2026-12-11: our engine program, models, benchmarks and autofocus tests moved to [Bringing subject detection to older bodies](subject-detection-older-bodies.md), so this page explains how the cameras detect subjects.

