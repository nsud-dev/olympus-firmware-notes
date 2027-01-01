# Bringing subject detection to older bodies

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

The E-M5 III ships without subject detection. On our E-M5 III using XF2 test firmware, we can now feed detections
to autofocus and the tracker. XF2 is the OM-5 II 1.1 software running on the E-M5 III. All camera results here
come from that combination.[^cam4][^tcam1][^tcam2]

We used the E-M1X detection job as a [benchmark](#benchmark). For our own detector we wrote an image-engine
program (the “NN player”) and trained our own models. Neither contains Olympus or OM System code or trained
network data (weights).[^fw2] The research is in progress.

How the cameras that have detection do it is on [Subject detection](subject-detection.md) and
[Subject tracking](subject-tracking.md).

## Summary

- The E-M5 III has one image-processing chip of the kind the E-M1X uses for detection (internal name dc13). The E-M1X
  has two and runs detection on the second.[^fw1]
- On our E-M5 III the E-M1X detection job typically took 59 ms per pass at 480 × 480. In a separate test with
  six passes on a synthetic picture, we counted about 47 display address changes per second,
  down from 55 before the test.[^cam1]
- In November 2026 our engine program took 14.4 ms per pass at the same size, about four times faster, and its results matched our PC
  integer model byte for byte.[^cam2]
- Our bird model reports a false bird on 6.8% of pictures with no bird in them, against 42.5% for the E-M1X bird
  network. Its average precision (AP, the standard detection accuracy score) on whole birds is still 0.03 below the
  E-M1X network's. It scores higher on heads and eyes, but some of those test answers come from rules fitted to the
  E-M1X network's own boxes, so that comparison is less certain.[^fw2][^pol1]
- In continuous AF (C-AF) the AF point moves to the detected body, and in C-AF with tracking (C-AF+TR) the camera's own
  tracker follows the boxes our model draws around the subject. We logged where the camera was told to focus, not how
  sharp the pictures were. Fast subjects and re-finding a lost subject still need work.[^cam4][^tcam1][^tcam2]

## Keeping up with continuous autofocus

We used to run the detector and tracker from our main loop on CPU0, which has the camera's own work to do as well.
On 30 December 2026 that loop completed about 43 passes a second in live view on our E-M5 III running OM-5 II 1.1 XF2,
but only 18 while we were focusing in C-AF.[^camBefore] We wanted detection to keep its pace while the camera focused, so we
moved the work to CPU2.

On 31 December 2026 we had a rather odd result. We'd moved bird detection and tracking to another core, CPU2,
but as soon as we focused, the main loop on CPU0 picked up fewer than half as many results a second. On our
E-M5 III running OM-5 II 1.1 XF2 the rate went from 46 in live view to about 21 in continuous autofocus (C-AF).[^camDec]

We'd left CPU0 in charge of telling CPU2 there was a new picture. We think that was what held it up. On 1 January
2027 we let CPU2 look for the next live-view picture itself. It gives the image engine its work and leaves a complete
result for autofocus on CPU0 to pick up whenever it asks, without waiting for the main loop. At startup the two cores
each submit the same detection and tracking jobs on one picture. We compare the answers and check the first reports
from CPU2 before letting autofocus use them.[^infJan][^fwJan]

By the time we've shrunk the whole picture to fit the detector, a distant bird can look very small indeed.
Once we've picked a bird, we can give the detector up to three [close-ups](#crop-passes) around it between
whole pictures. If a close-up finds no body, we go back to the whole picture when we next choose where to look.[^fwFollow]

The detector answers “Where are the birds?” Our own tracking network has a rather different job. It takes a patch around
the bird we've picked and uses it as a reference to look for that bird nearby. While it's following the bird, we can give autofocus
the tracker's position between detections. When we restart the tracker we can use the detector's position instead.[^fwFollow]

What counts as a result? CPU2 puts the answers together in one report,
even if there's no bird to point to. So 50 reports a second doesn't mean 50 whole pictures or 50 boxes on screen.[^fwJan]

| E-M5 III camera log, 1 January 2027 | No focus activity recorded | C-AF activity recorded |
|---|---:|---:|
| First test, median results per second[^camJan] | 46.4 | 49.4 |
| Later test, average results per second[^camLater] | 47.8 | 50.6 |

*CPU2 results. We grouped seconds by signs of focusing in each log. The scenes varied, so we can't say focusing made it faster.*

If we wait for the main loop to move the camera's frame, we're back to waiting for CPU0. So we tried drawing
our own box from CPU2 instead. That gives us a chance to update it with each live-view picture.[^fwJan]
In a separate camera test on 1 January it could do that without a half-press. In the later bird test that day, the photographer found that while
focusing in C-AF the green box followed the bird smoothly and stayed on it.[^camBox]

We've taken a cue from the OM-1 II for the way the box changes size. A bird's outline can change quite a bit
from one picture to the next. We average the width and height over up to eight results, without changing the position we
give autofocus.[^fwSize]

Before the later camera test we tried breaking the program on purpose. On 1 January our tests caught all 18 deliberate faults
we tried in that round. We also ran the start of the camera build in a simulator, as far as its first message
to CPU2.[^simStart]

This experiment isn't a release, and the detector still shares memory with High Res Shot, Live ND, movie recording
and movie playback.[^fwMem]

## Benchmark

From the [E-M1X 2.4 firmware](subject-detection.md#e-m1x) we knew where to find the network job for the
second chip.[^fw1] Could our E-M5 III run it on its one chip and still keep the rear screen up to date?

First we ran the E-M1X job on a synthetic picture in playback. Then we gave it the same picture six times
in succession with live view on. The picture address for the rear screen changed 20 times in 427 ms,
about 47 changes a second against 55 before and after. Individual passes took 57–82 ms.[^cam1]

Those address changes tell us that live view continued during the test. They can't tell us how many
distinct pictures appeared on the screen or whether ordinary live view uses the same image engine.[^cam1][^inf1]

To check that the network could recognise a bird, we tried a still photograph of a chaffinch in playback.
It found the body, head and eye. Later we fed it the camera's own live-view picture. As we moved the
camera, the boxes followed the bird in the photo on a monitor with a visible delay. They also sat above
and to the left of the bird. In the next test we corrected their position by giving the camera the centre
of each box instead of its top left corner.[^cam1]

| E-M1X job on our E-M5 III using XF2 test firmware | result |
|---|---|
| usual time per pass, 480 × 480 | 57–65 ms (59 typical)[^cam1] |
| live-view input | the whole 4:3 frame squeezed to 480 × 480, R G B 0 bytes[^cam1] |
| time per pass, 320 × 320 in playback | about 28.5 ms[^cam320] |
| engine use at 480 × 480 | about 26% of the peak multiply rate at the measured clock. [Our program](nn-engine-program.md#speed-line) reaches about 51%.[^inf1] |

*The E-M1X job is our speed and accuracy reference. We don't publish it, its weights or its layer table.*

In playback we ran the E-M1X network three times on one picture of a chaffinch. Both 320 × 320 passes
gave the same best score, slightly higher than the 480 × 480 control, whether we scaled the reference
boxes (anchors) by 1.5 or left them unchanged. The two 320 × 320 outputs differed, and a score on one
picture tells us too little to compare detection accuracy.[^cam320]

At 320 × 320 the box centres were wrong. The smaller network divides the picture into a 10 × 10 grid,
but the code that places the boxes still counted 15 cells to a row.[^cam320] Here we resized the whole
picture. Our own model’s [crop passes](#crop-passes) use the same dimensions for a smaller area.[^fw2]

Most of a typical pass appears to go on arithmetic. Counting the instruction words executed at each size
and allowing about 3.5 ns per word, measured separately, accounts for most of the 59 ms and 28.5 ms.
That leaves little time for delays from other work in a typical pass, though some passes took longer.[^cam2][^inf1]

We estimated that 10 to 12 passes a second at 480 × 480 would fit alongside live view on the E-M5 III.[^inf1]
In the test with the monitor we saw 10 to 11 passes a second. Several passes used the same picture.[^cam1]

The E-M1X should have more room because its first chip handles live view. If a pass takes about as long on its
second chip and the jobs run back to back, that would allow about 16 passes a second.[^inf1] We haven't
traced the [actual rate on a stock E-M1X](subject-detection.md#e-m1x).[^fw1]

A reference model of the network, written from our own reading of its layer table, reproduces the camera's kept bird
boxes on all 30 outputs of one camera run. That model is how we score the E-M1X network on PC test sets with the
camera's exact arithmetic.[^fw2]

## Engine program

The image engine is the part of the chip built for heavy pixel work, such as merging the frames of
focus stacking. The main processors give it short programs called jobs. We wrote our own network program for it, which
contains no Olympus or OM System code.

Full notes: [network engine program](nn-engine-program.md).

The NN player is built on atx's decode of the instruction set (fenykl, branch `feat-dsp`), made on the E-M10 II.
Credit for the instruction set is theirs.

- **One job for the whole network.** A small sequencer streams each layer's record and parameters into the engine's
  local memory and jumps to a shared layer routine. The camera's per-job start-up of about 62 µs is paid once.[^fw2]
- **Layer routines.** 3 × 3 stem, depthwise 3 × 3 (stride 1 and 2), 1 × 1 multi-channel, 2× upsample and
  concatenate.[^fw2]
- **Transfers overlap compute.** The 1 × 1 routine fetches the next output channel's weights while it computes the
  current one, and double-buffers its stores.[^fw2]
- **Arithmetic contract.** int16 weights, an exact 32-bit sum, an int32 bias and one shift per layer rounded half to
  even. Then int16 saturation and an optional leaky slope.[^fw2]

Pseudocode of one pass, in our own words:

```
pseudocode: one network pass
for each step in the layer list:
    stream the step's record and parameters into local memory
    for each output row block:
        prefetch the next weights
        multiply-accumulate across the 32 lanes
        shift, round half to even, saturate, optional leaky
        store the rows (double-buffered)
write the per-row best objectness so the CPU only decodes rows that matter
```

| step | time per pass at 480 |
|---|---:|
| first whole-network run (packed rows) | 17.5 ms |
| stem and depthwise double-buffered | 15.4 ms |
| list-scheduled 1 × 1 loop | 14.4 ms |
| cheaper contract (per-tap rounding, leaky slope 1/8)[^cam5] | 12.8 ms |
| E-M1X job, for comparison | 59 ms |

*Engine program speed-ups, measured on our E-M5 III.[^cam2]*

- Every buffer of the network matches our PC integer model byte for byte on the camera.[^cam2]
- Engine timing we measured: about 3.5 ns per instruction word, 62 µs per job dispatch and one transfer at a time.
  Transfers overlap compute.[^cam2]
- In November 2026 it usually ran 35 to 41 passes a second in live view (mean 37), and every pass completed.[^cam2]
- That version filled 7,925 of 8,192 instruction words, leaving little room to expand the loops.[^fw2]
- Two contract changes cost no measurable accuracy. They are per-tap rounding in 3 × 3 layers and a leaky slope of
  1/8.[^fw2] The program for them is exact in the simulator and modelled at 12.41 ms per pass. On the camera it is
  exact and a pass takes 12.82 ms.[^cam5]

## Model and training

We trained our own detection models on a desktop graphics card, built for our engine program. A bird model finds the
body, head and eye of a bird, and a second model covers cats and dogs.

Full notes: [model training](model-training.md).

- **Network OWN-1.** Depthwise-separable, with heads at strides 16 and 32. About 68 to 72 million multiply-adds at 480,
  half the E-M1X network.[^fw2]
- **Pipeline.** Training in PyTorch on a desktop RTX 5070 Ti. The pipeline trains in float, calibrates on real
  pictures, quantises to the engine's int16 arithmetic and exports for the NN player. The integer model on the PC equals
  the camera bit for bit.[^fw2]
- **Picture database.** One manifest per source. For each picture it records which subjects are boxed and which a
  person verified absent. Sources are Open Images V7, COCO 2017 and CUB-200-2011 (non-commercial, research
  only).[^fw2]
- **Head scales.** Head layers need their own scales. Pinned to a fixed decode scale, confident subjects pushed head
  terms past int16, and eye accuracy fell from 0.52 to 0.19.[^fw2]
- **Subject-free pictures.** Train with them. A bird model trained only on bird photos saw birds everywhere when panning
  a room.[^cam3]

### Benchmark against the E-M1X bird network

Both networks were scored on the same 8,000 held-out pictures (4,000 with birds, 4,000 without). Both used the camera's
integer arithmetic and the same decode.[^fw2]

| | E-M1X bird network | OWN-1 birds v1 (CUB only) | OWN-1 birds v2 (database) |
|---|---:|---:|---:|
| body AP50 | 0.712 | 0.513 | 0.680 |
| head AP50 | 0.512 | 0.483 | 0.595 |
| eye AP50 | 0.148 | 0.204 | 0.255 |
| bird-free pictures with a false bird, score 0.3 | 42.5% | 41.4% | 6.8% |
| same, score 0.5 | 23.9% | 25.2% | 2.9% |
| engine time per pass at 480 | 59 ms[^cam1] | 14.4 ms[^cam2] | about 14 ms, same program[^inf1] |

*Our bird models against the E-M1X bird network. AP50 is average precision at 50% box overlap, higher is better.[^fw2]*

- **Acceptance rule.** Our model replaces the E-M1X job only when it is more accurate on every class and faster per
  pass, measured like for like. It is four times faster. Body AP is still 0.03 behind.[^pol1]
- **Fairest row.** Head and eye boxes on CUB follow rules fitted to the E-M1X network's own boxes, so the body row is
  the fairest.[^inf1]
- **Wider model.** A 1.5× wider model (133 million multiply-adds) gains only eye AP, 0.30 against 0.26.[^fw2]

### More subjects

- One net for birds, cats and dogs reaches bird AP 0.60. In a separate comparison from the table above, the
  [bird-only net scored 0.64](model-training.md). So the shared net is 0.04 behind, with half the false birds.
  Cat AP is 0.36 and dog AP 0.46.[^fw2]
- The plan is one net per subject group, as the OM-1 offers one menu entry per group.[^inf1]
- People (COCO) reach body 0.35 and head 0.36.[^fw2]

### Crop passes

A second pass on a 320 × 320 crop around the subject lifts small detail. Training with half the batches cropped lifts
crop accuracy a lot, body 0.71 to 0.94 on CUB. It costs 0.01 on the full frame.[^fw2]

## Autofocus

The focus point has to follow the detected subject, or detection only draws boxes. We used our reading of
the OM-1 1.9 firmware as a guide before tuning anything.[^cam4] Part of that reading [has since
changed](subject-tracking.md#history), so the rules we tested aren't a copy of what the OM-1 does. The OM-1 II 1.3
[appears to keep the same design](subject-tracking.md#tracker-lineage).

- The AF point moves to the detected body in C-AF.
- A bird outside the chosen AF area is ignored, and the camera focuses normally.
- The display is meant to follow the OM-1, where one body frame turns green on focus and a small square marks the eye
  ([how the OM-1 looks](subject-tracking.md#display)). That is the aim, not a result from our camera.
- C-AF with tracking follows the bird, through the camera's own tracker ([Tracking](#tracking)).

Between network passes, the camera's own motion estimator could shift a box. We have read how it works but
haven't used its raw movements yet.[^fw1] Some test builds shifted boxes by the tracker's own movement
[instead](#re-centring-and-re-acquiring).

## Tracking

These tests feed our detections to the camera's own tracker. The terms come from [Subject
tracking](subject-tracking.md), which explains them. The DL point is the AF point the firmware sets on a detected box,
the source and gate bytes decide whether the tracker reads the subject list, and the case numbers are those of the
[C-AF area chooser](subject-tracking.md#c-af-area-chooser).

### C-AF and C-AF+TR

- Plain C-AF with our DL point works. The AF point follows our box.[^tcam1]
- With source 2 written once per pass, the tracker read our list and its position followed our body box. Most of the
  time the gate byte was 1, because the source was cleared before the start path read it.[^tcam1]
- Writing the source at the AF mode change worked. In 49 of 60 log lines the gate byte was 0, the source 2 and the
  ready byte 2. The tracker position followed our body box, and the AF point block carried the same x and y.[^tcam1]
- Focus was still not seen to follow the bird. The focus task's target kind read 0 on all 40 lines, but that byte belongs
  to the start-of-AF path and stayed 0 in later runs where the AF point did follow. So it doesn't show which area the
  lens used.[^tcam1]
- With the DL gate answering 0 while the tracker reads our list, C-AF+TR holds took case 6, and the tracking point drove
  the AF point. Tracking felt better, with slow acquisition on fast pans. Plain C-AF regressed, because the list
  path ran there too (case 8, centre area).[^tcam1]
- Limiting that hand-over to tracking fixed it. C-AF+TR used the tracker point on our bird (case 6), and plain C-AF our
  DL point (case 7). It felt good, just a little slow.[^tcam1]
- In a build that followed one AF route we had read in the OM-1, the case-6 step in C-AF+TR ran about 28 times a second,
  and we called the DL body setter in 656 of 658 visits. That counts our own calls. It doesn't show that AF used our
  box, and in this run it mostly didn't. The log showed the tracker's point on 25 of 26 C-AF+TR lines and our box on
  one.[^tcam2]
- In a later build we also took over the setter for the tracker's point (kind 4). It ran 243 times in 50 s and kept AF
  on our body box (kind 10), with no more flips between the two. In that run tracking ended while the half-press
  was still held, and the C-AF+TR steps were then not called.[^tcam2]

### Re-centring and re-acquiring

| rule | tracker outside our box | result |
|---|---:|---|
| tracker keeps its own position while inside our box | about 9% | kept its own position 1,594 times against 162 pulls. Slightly better, fast circles still lag. |
| search position only, snap on a new subject or after 4 passes | 42% | every outside run ended in a snap, so the box jumped |
| snap to the body box centre each pass | 13% | tracker and AF point on the body centre, 11 of 18 s within 3 units |
| boxes shifted by tracker movement between passes | 7% | shift rarely applied, the tracker barely moves within about 30 ms |

*Tracker rules tested on our E-M5 III using test firmware.[^tcam1][^tcam2]*

- With the box shift, tracking felt pretty good, but re-acquiring a lost bird needed a second half-press.[^tcam2]
- In an earlier build we added a restart for when the tracker stopped, and it never fired. The tracker flags stayed
  `0x21` and the chase result 2 through a loss. The tracking AF point drifted to the top-left corner. When the bird
  returned, one log sample had the tracker back on it and the AF point still in the corner. By the next, a second later,
  the AF point was on the bird too.[^tcam2] So in that run the tracker seems to have kept searching instead of
  stopping.[^tinf2] We don't know why it stopped in the later build and not in this one.
- A restart when our detection picks a new subject put the tracker back on the bird. The
  native tracker frame stays hidden afterwards, because the restart skips `start_notify`.[^tcam2][^tfw2]

### S-AF

- Setting our point at the start point where the S-AF and C-AF cases meet, after filling the DL target slots, set the
  point on 11 of 11 half-presses. It snapped, mostly on the body.[^tcam1]
- With our own bird model live, S-AF stayed in the body box.[^tcam2]

### Detection rate during AF

- During AF holds our pass rate dropped from 4 to 8 a second to 1 to 2. The cause was our own per-second log line,
  written as about 90 small card writes, which stall during AF. One buffered write gave about 10.6 passes a second in
  holds and 11.7 idle.[^tcam1]
- Autofocus uses the image engine too. In the OM-5 II program the focus task runs job 18 for S-AF on slot 0, the slot
  our network uses, and job 0 on slot 1. A job waits its turn in its slot's
  [queue](../hardware/image-engine.md#how-the-worker-drives-the-engine), so S-AF and a network pass could delay each
  other. We haven't measured that.[^tfix1]
- In November 2026 our engine program usually ran 35 to 41 passes a second in live view. On the OM-1 pathway it ran 34 a second, with
  16 to 25 ms of engine time per pass (mean 21 ms, against 14.4 ms idle).[^tcam2]

In that first test it helped to collect a whole line before writing it to the card.[^tcam1]


### Display

- In one test on 26 November, our body, head and eye boxes were green, and the camera's own white tracker frame showed
  inside the body box. This describes that test only.[^tcam2]
- In C-AF+TR the half-press hid our boxes, through the mask rebuild described under [box layer in tracking](subject-tracking.md#box-layer-in-tracking). Re-setting the layer bit on each draw keeps
  them.[^tcam1][^tfw1]
- In one test the rear screen showed roughly the middle 81% of the network picture's width, a 1.23× zoom
  shifted down a little. We drew boxes assuming the whole picture filled the screen, so they sat too far
  towards the bird's tail.[^tmap]
  In [two later tests](../hardware/display.md) the display window took in the whole live-view picture.
  If the settings matched the first test, the crop happened before the picture reached the display.
  We haven't located that step. The first test suggests allowing for the crop when placing the boxes.[^tmap2]

### Face Priority's face point

Our detection doesn't need Face Priority (see [gotchas](../reference/gotchas.md)), so it runs with Face Priority off.
With it on, the camera's face detector, which looks for human faces on its own detector hardware
([face detection](face-detect.md)), takes part in choosing the AF point through its face point (kind 1). In one of
our tests that face point stayed in one place for 18 seconds, and every S-AF start after that used it instead of our
detected bird.[^tface]

- The kind-1 setter `0x606d93e5` has three callers: the face case of the setter dispatch (`0x606dadd3`), the AF-point
  refresh (`0x606e9300`) and the helper for case 3 of the C-AF area chooser (`0x607203f4`).
- It writes kind 1 at `0x606d9480` and returns at `0x606d954c`.[^tface]
- A mod can take over at the setter's entry. Touch, eye, clipped and magnify points have their own setters, so a hook
  there leaves them alone.
  Our mod hooked it while Face Priority was on, and no longer needs to.


### Tracker box size and start-up time

- Our own tracker's box kept the size it started with. Its size hold (kept while the box was above its level's range
  and the decoded side was at least 3/4 of the range's top) was true nearly all the time at level 2. In one test, 69 of
  95 tracks kept one size for their whole life. A track that started while the bird was half out of frame kept that
  clipped shape until the next restart, which is what we saw on the camera.[^tbox]
- The tracker's decoded sizes at level 2 are unreliable, often 100-180 × 40-60 for a 220 × 140 bird. So the fix takes
  the size from a matching detection instead.[^tbox]
- The slow first box, about 30 s after power-on, comes from start-up, not tracking. The box loop started 28 s after
  power-on, and 15 s of that was a fixed wait at the start of our mod's task. The first tracker pass follows the first
  detection by 0.6 to 2 s. The next version of the mod cuts the wait to 3 s.[^tbox]


## Notes for mods

Three lessons from this work apply to anyone adding detection to a body of this generation.

- A single chip of the E-M5 III's generation has enough image-engine power for subject detection.
- A detection model has to fit the engine's 16-bit integer arithmetic. Calibrating each layer on real pictures keeps
  the loss from the conversion small.
- Training needs pictures without the subject, or the model sees birds everywhere.

## Open questions

| item | state |
|---|---|
| body accuracy above the E-M1X network | 0.03 behind |
| tracking parity with the OM-1 | in progress |
| tracking that ends in some runs while the half-press is held | a restart from our side works, the native tracker frame stays hidden |
| a part preference setting (body, head or eye), defaulting to body as on the OM-1 | proposed |
| animal and people models | [First versions trained](model-training.md#benchmark). Cats and dogs share one model. |

*Work still open.*

## Further reading

- [Subject detection](subject-detection.md), how the cameras that have it do it
- [Subject tracking](subject-tracking.md), the tracker and the AF point choice
- [Neural network player](nn-engine-program.md)
- [Model training](model-training.md)
- [Image engine](../hardware/image-engine.md)

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^camBefore]: Camera log, 30 December 2026. Median passes per second over 57 seconds with no recorded AF activity and 30 with it,
    with a single AF target. The next day's figures count reports picked up by CPU0, with different selection rules.
[^fwFollow]: Read in our detector and tracker code, 1 January 2027. CPU2 submits both kinds of job to the image engine.
[^fwSize]: Read in the OM-1 II 1.3 firmware and our display code, 1 January 2027. Eight is our choice.
[^simStart]: Simulation and fault tests, 1 January 2027. The startup test used stand-ins for some camera functions.
[^camDec]: Camera log, 31 December 2026, E-M5 III on OM-5 II 1.1 XF2. Median rates at the main loop.
[^infJan]: Inferred from the gaps between picture notifications and a simulation of those gaps.
[^fwJan]: Read in our test code, 1 January 2027. The startup check compares one detector job and one tracker search.
[^camJan]: Camera log, 1 January 2027. We kept seconds with unchanged settings, comparing 55 seconds of live view
    when AF received a position with 32 seconds of sustained AF activity.
[^camLater]: Camera log, 1 January 2027. Totals divided by elapsed worker time, grouped by the camera's focus activity flag.
[^fwMem]: Read in the OM-5 II 1.1 firmware and our code, 1 January 2027, including our study of memory use with OMKit.
[^camBox]: Camera drawing test and the photographer's observation in the later bird test, 1 January 2027, E-M5 III on OM-5 II 1.1 XF2.
[^fw1]: Read in the firmware of each body, 2026-11-24 to 2026-11-26.
[^fw2]: Read in our own code and measured in our PC tests, 2026-11-24 to 2026-11-27.
[^cam1]: Measured on our E-M5 III using test firmware, 2026-11-24.
[^cam320]: Measured in playback on our E-M5 III using XF2 test firmware, 2026-11-25. We paired each labelled pass
    with the next score in the camera log and checked the 480 × 480 control against the original chaffinch
    run of 2026-11-24. The work and output checksums and best score matched.
[^cam2]: Measured on our E-M5 III using test firmware, 2026-11-25 to 2026-11-26.
[^cam3]: Seen on our E-M5 III using test firmware while panning a room, 2026-11-26.
[^cam4]: Seen on our E-M5 III using test firmware, 2026-11-25 to 2026-11-26.
[^cam5]: Measured on our E-M5 III using test firmware, 2026-11-28.
[^inf1]: Inferred from the measurements above, not tested.
[^pol1]: Our own acceptance rule, set 2026-11-25.

[^tfw1]: Read in the OM-5 II 1.1 firmware, 2026-11-25.
[^tfw2]: Read in the OM-5 II 1.1 firmware, 2026-11-26.
[^tcam1]: Seen on our E-M5 III using test firmware, 2026-11-25.
[^tcam2]: Seen on our E-M5 III using test firmware, 2026-11-26.
[^tinf2]: Inferred, not tested, 2026-11-26.
[^tfix1]: Corrected 2026-12-29 from readings of the OM-5 II 1.1 firmware on 2026-11-30 and 2026-12-23. The slot our
    network uses is read from our own code. That the jobs could delay each other is inferred from the queue.
[^tface]: Read in the firmware, 2026-12-10, OM-5 II 1.1 program, and seen in logs on our E-M5 III using test firmware.
[^tmap]: Seen on our E-M5 III using test firmware, 2026-12-09.
[^tmap2]: Read in the firmware and seen in logs on our E-M5 III using test firmware, 2026-12-12. Those logs don't establish whether allowing for the crop puts the boxes in the right place.
[^tbox]: Seen in logs on our E-M5 III using test firmware, 2026-12-10.

The image engine's instruction set is the work of atx, fenykl `feat-dsp` (https://github.com/atx/fenykl) and
https://m.atx.name/dsp.html. Our engine program is built on it.

## History

- 2026-12-30: we said we hadn't used the camera's motion estimator to shift a box. Some test builds did shift boxes, using
  the tracker's movement. We still haven't used the estimator's own results directly.[^tcam2]
- 2026-12-30: we said both that tracking ends during a half-press and that the tracker never stops. They came from
  different test builds.[^tcam2]
- 2026-12-30: we said these tests copied the OM-1's behaviour at each step. They followed our reading at the time, that a
  detection moved the OM-1's tracker only when the chosen part was new. We've since
  [corrected that](subject-tracking.md#history). The rule described below as "after the OM-1" came from the same reading.
  The test results haven't changed.
- 2026-12-30: we said the tracking AF point lagged a pass behind the tracker when the bird returned. The log took one
  sample a second, so it can't show a delay that short.[^tcam2]
- 2026-12-29: we said a mod needed to apply the measured crop. The logs we cited don't show whether that would
  put the boxes in the right place.

- 2026-12-29: we wrote on 2026-11-25 that no autofocus code submits image-engine jobs. The OM-5 II's focus task runs
  jobs 0 and 18.[^tfix1]
- 2026-12-29: we wrote that our boxes are always green. That came from one test, so the line now says so. The OM-1 look is
  now given as our aim.[^tcam2]
- 2026-12-23: three readings of the tracking logs were corrected. A zero target kind was taken to mean the lens used the
  normal area. A count of our own setter calls was given as how often our box held the AF point. The restart that put the
  tracker back on the bird was the one for a new subject.
- 2026-12-16: separated the display count from live detection and corrected which playback passes gave the same
  best score. Both were at 320 × 320.[^cam1][^cam320]
- 2026-12-11: this page was split off [Subject detection](subject-detection.md) and [Subject tracking](subject-tracking.md),
  so those two explain how the cameras work and this one holds our own research. In the move, a stale open question
  (the cheaper engine contract, since checked on the camera) was dropped and the Face Priority section was put as
  current facts. The tracker box section carries the 2026-12-10 readout, which replaced an earlier reading of the
  start-up delay (23 to 30 s with live view from the start, 8.5 s with a menu open at power-on, cause open) and showed
  that the box size hold is in our own tracker.
- 2026-11-25: the drop to 1 to 2 passes a second in AF holds was first put down to live-view jobs queued ahead of the
  detection job, or CPU time taken by the focus and tracker tasks. It was our own small card writes.
- 2026-11-25: a search-position-only rule, after the OM-1, was tried and dropped. It left the tracker outside our box
  42% of the time.

