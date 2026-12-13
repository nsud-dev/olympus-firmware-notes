# Bringing subject detection to older bodies

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-11.*

The E-M5 III has no subject detection, but its image engine is the same kind of hardware that runs detection on the
E-M1X. We are running detection on it with an image-engine network program of our own (the "NN player") and detection
models we trained, and feeding the results to the camera's autofocus and tracker. No Olympus or OM System code or
trained network data (weights) is part of either. The research is in progress, and every camera result here is from our E-M5 III using test
firmware, XF2, which is the OM-5 II 1.1 software running on the E-M5 III.

How the cameras that have detection do it is on [Subject detection](subject-detection.md) and
[Subject tracking](subject-tracking.md).

## Summary

- The E-M5 III has one image-processing chip of the kind the E-M1X uses for detection (internal name dc13). The E-M1X
  has two and runs detection on the second.[^fw1]
- The E-M1X's own detection job takes about 59 ms per pass on a live-view frame squeezed to 480 × 480 on
  our E-M5 III, and live view keeps
  running at about 47 of its 55 frames a second.[^cam1]
- Our engine program takes 14.4 ms per pass at the same size, about four times faster, and its results match our PC
  integer model byte for byte.[^cam2]
- Our bird model reports a false bird on 6.8% of pictures with no bird in them, against 42.5% for the E-M1X bird
  network. Its average precision (AP, the standard detection accuracy score) on whole birds is still 0.03 below the
  E-M1X network's. It scores higher on heads and eyes, but some of those test answers come from rules fitted to the
  E-M1X network's own boxes, so that comparison is less certain.[^fw2][^pol1]
- In continuous AF (C-AF) the AF point moves to the detected body, and in C-AF with tracking (C-AF+TR) the camera's own
  tracker follows the boxes our model draws around the subject. Fast subjects and re-finding a lost subject still need work.[^cam4][^tcam1][^tcam2]

## Benchmark

We ran the E-M1X 2.4 detection job on our E-M5 III's image engine to measure it. We use it only as a yardstick. We don't
publish it, its weights or its layer table.

| measure | value |
|---|---|
| time per pass, 480 × 480 | 57–65 ms (59 typical)[^cam1] |
| time per pass, 320 × 320 | 28.5 ms, same scores[^cam1] |
| live view beside it | about 47 of 55 frames a second[^cam1] |
| input | the whole 4:3 live-view frame, squeezed to 480 × 480, R G B 0 bytes[^cam1] |
| engine use | about 26% of the engine's peak multiply rate at the measured clock. Our program reaches about 51%.[^inf1] |

*The E-M1X detection job measured on our E-M5 III.*

- **The pass time is compute-bound, not contention.** Stepping the job's instruction words at our separately measured
  3.5 ns per word gives the camera's 59 ms, and 28.5 ms at 320. Live view sharing the engine adds little.[^cam1][^inf1]
- **About 10 to 12 passes a second fit beside live view** on the E-M5 III at this pass time.[^inf1]
- **The E-M1X has more headroom.** The second chip's engine is spare and serves no live view. So passes could run back
  to back, about 16 a second at this pass time. The chips are the same kind, so a pass should take about as long there.
  The E-M1X's real run rate is not traced.[^inf1]

This showed that one chip can run a detection network. It also gave us a speed and accuracy target.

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
- In live view it runs 35 to 41 passes a second (mean 37), and every pass completes.[^cam2]
- The program fills 7,925 of 8,192 instruction words, so size is now the limit.[^fw2]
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

- One net for birds, cats and dogs reaches bird AP 0.60, which is 0.04 below the bird-only net, with half its false
  birds. Cat AP is 0.36 and dog AP 0.46.[^fw2]
- The plan is one net per subject group, as the OM-1 offers one menu entry per group.[^inf1]
- People (COCO) reach body 0.35 and head 0.36.[^fw2]

### Crop passes

A second pass on a 320 × 320 crop around the subject lifts small detail. Training with half the batches cropped lifts
crop accuracy a lot, body 0.71 to 0.94 on CUB. It costs 0.01 on the full frame.[^fw2]

## Autofocus

The focus point has to follow the detected subject, or detection only draws boxes. We copy the OM-1's behaviour at
each step before tuning anything, so the camera feels the same.[^cam4]

- The AF point moves to the detected body in C-AF.
- A bird outside the chosen AF area is ignored, and the camera focuses normally.
- The display follows the OM-1. One white body frame turns green on focus, and a small square marks the eye.
- C-AF with tracking follows the bird, through the camera's own tracker ([Tracking](#tracking)).

Between network passes, the camera's own motion estimator could shift a box. We have read it but not used it
yet.[^fw1]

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
- Focus still did not follow the bird. The target kind stayed 0 on all 40 lines, so the lens used the normal area while
  the display and the tracker followed the bird.[^tcam1]
- With the DL gate answering 0 while the tracker reads our list, C-AF+TR holds took case 6, and the tracking point drove
  focus every frame. Tracking felt better, with slow acquisition on fast pans. Plain C-AF regressed, because the list
  path ran there too (case 8, centre area).[^tcam1]
- Limiting that hand-over to tracking fixed it. C-AF+TR used the tracker point on our bird (case 6), and plain C-AF our
  DL point (case 7). It felt good, just a little slow.[^tcam1]
- Following the OM-1 pathway, the case-6 step in C-AF+TR ran about 28 times a second, and our body box set the AF
  point in 656 of 658 visits through the DL body setter, as on the OM-1.[^tcam2]
- Taking over the kind-4 setter ran 243 times in 50 s and kept AF on our body box, with no more flips between kinds 10
  and 4. Tracking still ends while the half-press is held, and the C-AF+TR steps are then not called.[^tcam2]

### Re-centring and re-acquiring

| rule | tracker outside our box | result |
|---|---:|---|
| tracker keeps its own position while inside our box | about 9% | kept its own position 1,594 times against 162 pulls. Slightly better, fast circles still lag. |
| search position only, snap on a new subject or after 4 passes | 42% | every outside run ended in a snap, so the box jumped |
| snap to the body box centre each pass | 13% | tracker and AF point on the body centre, 11 of 18 s within 3 units |
| boxes shifted by tracker movement between passes | 7% | shift rarely applied, the tracker barely moves within about 30 ms |

*Tracker rules tested on our E-M5 III using test firmware.[^tcam1][^tcam2]*

- With the box shift, tracking felt pretty good, but re-acquiring a lost bird needed a second half-press.[^tcam2]
- A restart when the tracker stopped never fired. The tracker flags stayed `0x21` and the chase result 2 through a loss.
  The tracking AF point drifted to the top-left corner and lagged a pass behind the tracker when the bird
  returned.[^tcam2] So this tracker keeps searching instead of stopping.[^tinf2]
- A restart when the tracking AF point leaves our body box 3 passes in a row puts the tracker back on the bird. The
  native tracker frame stays hidden afterwards, because the restart skips `start_notify`.[^tcam2][^tfw2]

### S-AF

- Setting our point at the start point where the S-AF and C-AF cases meet, after filling the DL target slots, set the
  point on 11 of 11 half-presses. It snapped, mostly on the body.[^tcam1]
- With our own bird model live, S-AF stayed in the body box.[^tcam2]

### Detection rate during AF

- During AF holds our pass rate dropped from 4 to 8 a second to 1 to 2. The cause was our own per-second log line,
  written as about 90 small card writes, which stall during AF. One buffered write gave about 10.6 passes a second in
  holds and 11.7 idle.[^tcam1]
- No AF-side code submits image-engine jobs.[^tfw1]
- With our own engine program the live rate is 35 to 41 passes a second. On the OM-1 pathway it ran 34 a second, with
  16 to 25 ms of engine time per pass (mean 21 ms, against 14.4 ms idle).[^tcam2]

Never write the card in small pieces from a mod loop. Buffer per line or per second.[^tcam1]


### Display

- Our body, head and eye boxes are always green. The camera's own white tracker frame shows inside the body box.[^tcam2]
- In C-AF+TR the half-press hid our boxes, through the mask rebuild described under [box layer in tracking](subject-tracking.md#box-layer-in-tracking). Re-setting the layer bit on each draw keeps
  them.[^tcam1][^tfw1]
- The screen does not show the whole network picture. The rear screen showed about the middle 81 % of it (a 1.23x
  zoom, shifted down a little), so boxes placed as if the picture filled the screen sat toward the bird's tail.[^tmap]
  The display's own window settings don't show this crop, because it happens between the network picture and the live-view picture, before the display. A mod has to apply it as a measured crop.[^tmap2]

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
| tracking that ends while the half-press is held | a restart from our side works, the native tracker frame stays hidden |
| a part preference setting (body, head or eye), defaulting to body as on the OM-1 | proposed |
| cats, dogs and people as their own nets | training |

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

[^fw1]: Read in the firmware of each body, 2026-11-24 to 2026-11-26.
[^fw2]: Read in our own code and measured in our PC tests, 2026-11-24 to 2026-11-27.
[^cam1]: Measured on our E-M5 III using test firmware, 2026-11-24.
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
[^tface]: Read in the firmware, 2026-12-10, OM-5 II 1.1 program, and seen in logs on our E-M5 III using test firmware.
[^tmap]: Seen on our E-M5 III using test firmware, 2026-12-09.
[^tmap2]: Read in the firmware and seen in logs on our E-M5 III using test firmware, 2026-12-12. The fix is not yet checked on the camera.
[^tbox]: Seen in logs on our E-M5 III using test firmware, 2026-12-10.

The image engine's instruction set is the work of atx, fenykl `feat-dsp` (https://github.com/atx/fenykl) and
https://m.atx.name/dsp.html. Our engine program is built on it.

## History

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

