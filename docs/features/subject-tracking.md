# Subject tracking

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

One of the more interesting problems we've had with subject detection is what to do when it actually finds something.

If you're photographing a bird sitting on a branch it probably doesn't matter a great deal that the box round it is a
little late. Follow one in flight and we could quite happily put the focus point somewhere the bird has just been.

The camera has been tracking it in the meantime, though. So when the detector comes back with a perfectly good answer
to the question of where the bird was, we've already got a fair idea of where it is. Of course, if the tracker has
wandered off onto the branch, we'd rather like the detector to put it right.

We went looking for the bit of the OM-1 firmware that settles this. There are several, as it turns out, and you get a
rather different impression depending on where you stop reading.

We're looking at the OM-1 running 1.9 here. The OM-5 II 1.1 firmware has much the same sort of tracker, but no
subject detection network. The E-M1X starts its tracker from a detection in an older way. The stock E-M5 III has an
[older tracker](autofocus.md#tracker-generations) too.

Finding the bird in the first place is covered in [Subject detection](subject-detection.md). We have also fed our own
detections to the OM-5 II's tracker, on our E-M5 III running XF2, our test version of OM-5 II 1.1.
The results are on [Bringing subject
detection to older bodies](subject-detection-older-bodies.md#tracking).

C-AF and C-AF+TR can use a detection in different ways. When we say below that a detection can move the tracker, we mean
one step in the code. It doesn't tell us which mode follows a bird better.

## Summary

- In C-AF a detection can put the AF point on a box. With tracking (C-AF+TR), the tracker can use a list of up to 8 subjects,
  each with a body, head and eye box. The tracker offers one position to autofocus.[^fw1][^fw4]
- On the OM-1 a valid selection can replace the tracker's working position even if it's still following the same part.
  The position it offers to AF can be different again.[^fw8]
- The OM-1 offers the detector a picture 30 times a second by default, and only the newest counts. With its built-in
  tuning, the tracker chooses the body box, for every subject type.[^fw4]
- The stock OM-5 II has the tracker but no detection network to feed it, and the functions that would put the AF point on
  a detected subject are empty.[^fw1]
- We identified 495 tracker functions in the OM-1, 165 of them by name, and found counterparts for 214 in the OM-5 II.
  Several low-level ones are the same size, but the link from detection to the tracker is much smaller.[^fw5]
- Our own detections can steer this tracker and the focus point on the E-M5 III using XF2 test firmware. The results are
  on [Bringing subject detection to older bodies](subject-detection-older-bodies.md#tracking).[^cam1][^cam2]

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III, OM-3, OM-1 II, OM-1, E-P7 and E-M10 IV. Older form on the E-M1X. Not on most other cameras. [All cameras](../bodies/cameras.md).*

## Overview

Suppose you're using continuous autofocus on the OM-1. In plain C-AF the camera can put the focus point straight on
a detection. Switch to C-AF+TR and there's another way of getting a position to the focus system. The tracker can
follow the bird from frame to frame, whether or not there's a fresh detection. We call the position it puts forward
its *offer*. We can follow an offer into the AF code without knowing whether the lens moved or the picture was sharp.

The tracker's own readings come from two search blocks in the image pipeline. EMS1 measures how blocks of the picture have
moved, and EMS2 looks at colour and size. In the firmware the tracker is the `mdet_laf` module and the focus task is
`fcs`. DL, for deep learning, marks anything to do with network detection.

Coordinates are in the tracker's 640 × 480 frame. Addresses are OM-5 II 1.1 block0 addresses (base `0x60021020`) unless
the OM-1 1.9, the E-M1X or the stock E-M5 III 1.7 is named.

```mermaid
flowchart LR
  LV["Live-view picture"] --> NET["Detection network"]
  NET -. "boxes" .-> TR["Tracker mdet_laf"]
  NET -. "AF point" .-> FCS["Focus task fcs"]
  EMS["EMS1 and EMS2"] -- "motion, colour" --> TR
  TR -- "position" --> FCS
  classDef focus stroke-width:3px
  class TR focus
```

*The paths this tracker is built for. Stock OM-5 II 1.1 has no detection network, so it doesn't use the dotted ones. The
tracker, the subject of this page, has a bold outline.*

| from | to | what moves | path | started by | how often | stock OM-5 II 1.1 |
|---|---|---|---|---|---|---|
| detection network | tracker | up to 8 subjects, each with body, head and eye boxes | the subject list | detection writer sets the ready byte | per detection pass | not used |
| detection network | focus task | an AF point on one box | DL AF-point setters, kinds 10 to 12 | the C-AF area chooser | each frame it takes a DL case | not used, the setters are empty |
| EMS1 and EMS2 | tracker | block motion, colour and size | per-frame result buffers | the tracker reads them | per frame | used |
| tracker | focus task | one position (the offer) | tracking slot, AF point kind 4 | focus side copies it | per frame | used |

*Transfers between detection, tracker and focus, as the OM-5 II firmware is built for them.[^fw1]*

<a id="re-centring"></a>

## One detection and the next frame

How late is that box round the bird? With one of our own detectors we reckoned the picture would be one to three
live-view frames old by the time we drew the box. We had to copy the picture, convert it, run the network and make
sense of the result. That's an estimate for that setup. We haven't timed the whole thing, and it tells us nothing
about the delay on an OM-1.[^inf1]

| | OM-1 1.9 | OM-5 II 1.1 |
|---|---|---|
| can a detection replace the working position? | yes, even if the part hasn't changed | yes, while the stored detection is selected |
| and the slow-rate code? | one branch adds search windows | it copies the selected coordinates too |
| what if the tracker is outside the box? | in one mode the detection manager can pick the subject nearest the tracker | we found no equivalent |
| can it project the position forward? | one routine fits a line through past positions, but we don't know when it runs | not traced |

*How the two trackers use a detection. Only our test firmware supplies one to the OM-5 II code.[^fw1][^fw3][^fw8]*

### OM-1

Say we were following the body of the bird and we've picked the body again. Has the part changed? No. Have we
got a part to follow? Yes. We originally took the first of those questions to be the one that mattered.

In 1.9 it's the second answer that lets the code copy the selected coordinates into the tracker's working position.
It sets the valid flag for any part number other than 255. Only then does it compare the part number with the
previous one and set separate flags if it's changed.[^fw8]

The code keeps those coordinates within bounds and saves them. If we stopped reading there, we might well
think we'd just put the focus point back where the bird was.

But which position does the tracker actually offer? While tracking is on, timers for a missing selection or a
position outside the box can make it keep the previous offer. Otherwise it can take the position it just saved.
There's even a routine that fits a line through three earlier positions and their times. When enabled, it can
revise the answer unless a timer is holding it. We haven't established when it's enabled.[^fw8]

And AF still has a choice. Follow `C:TR` and it reads the tracking slot. Follow the setter that looks for a body,
head or eye first and it'll use that part's box if it has one, falling back to the tracker if it hasn't.[^fw8]

So either can have a say. We can't follow a particular late box all the way from the detector to the focus point
just by watching the copy. We don't even know how much the coordinates may have changed on the way into the list.

Can an old box be used again? On the OM-1 1.9 you can find all the old coordinates still sitting in memory
and have no detections at all. If the frame handle is zero, or power saving is on (`0xa337f08b` is 1), the code marks the
list at +0x104. The tracker then rejects every part. There's another way to skip filling the list that leaves
the mark as it was. We don't know whether the tracker ever uses an old box that way.[^fw8]

The camera also makes search windows round matched subjects. It can do that *after* copying the coordinates.
With the tracking engine's state byte at 1 it uses the matched list. On the other branch `dl_slow_fps` handles entries 1 to 7 of another list,
with entry 0 dealt with separately.[^fw8]

The tracker can have a say in which bird we follow, too. `dl_pos_set` checks the updated position against the box with a
margin and can also accept a separate window. The result goes into byte +8 of a 114-byte report
that the tracker sends to the detection manager, in the face-detection task.

The result at +8 also feeds a decision, which goes into byte +9. Other things can set +9 as well. In mode 2, a 1 at +9
lets the manager pick the subject nearest the tracker. When the decision is 1 the code also calls a function on the
focus side, but in 1.9 that function is empty. So it doesn't steer AF directly there.[^fw3]

### OM-5 II

Here the tracker copies the selected subject each time the list is marked ready.[^fw1]

1. `mdet_laf_exec_trace` runs `dl_detection_list` (or `dl_hold_clear`) and `dl_detection_select`.
2. `dl_detection_select` looks for a match in a ring of recent detections and marks that slot as picked.
3. The trace then calls `mdet_laf_dl_pos_set`, or `dl_slow_fps` when a slow-rate flag is 1.
4. While a slot is picked, that call writes the stored detection over the tracker's position and its search positions.

We don't know how long the slot stays picked between results. We found no flag in the list to say a box is only a
hint.[^fw1]

That left us with a fairly obvious thing to try on the E-M5 III. If the tracker was still inside our box, why
move it? In [one test](subject-detection-older-bodies.md#re-centring-and-re-acquiring) we left it alone most of
the time. It helped a little, but the point still lagged on fast circles.[^cam2] Pulling the tracker back could add to the lag, but that test
doesn't tell us how much.[^inf1]

## Subject list

On its own, the tracker has no idea what a bird is. It learns about one from a fixed list in memory, so anything that
wants to steer the tracker, including our own detector, has to fill in that same list. The E-M1X uses the same
layout.[^fw7]

| offset | size | meaning |
|---|---|---|
| header +0 | u32 | frame stamp, used only for EXIF and not checked |
| header +4, +6 | | copies of DL request values, meaning unknown |
| header +8 | u8 | basic flag, filled from a DL request copy as well |
| header +9 | u8 | hybrid flag. The native writer sets 1. |
| header +10 | u8 | class of the subject menu setting |
| header +11 | u8 | record count, 0 to 8 |
| header +12, +14, +16 | | copies of the subject request bytes. +12 = 2 goes with hybrid mode. |
| record +0 | u8 | class. The native writer uses the class of the menu setting for every record. |
| record +2, +14, +26 | 12 bytes each | three parts, body, then head and eye |

*The subject list, a 20-byte header and up to 8 records of 38 bytes.[^fw1]*

| offset in the part | size | meaning |
|---|---|---|
| +0 | u8 | valid, 1 |
| +1 | u8 | never filled by the native writer |
| +2, +4, +6, +8 | u16 each | x, y, w and h |
| +10 | u8 | score |
| +11 | u8 | object id, the same for all parts of a record |

*One 12-byte part.[^fw1]*

The list doesn't explain itself, so some of these meanings come from reading what the code does with each value.

- **Score.** It is compared with tuned thresholds that look like 50, so it is most likely 0 to 100.[^inf1]
- **Part 0 is the body.** The E-M1X logs it as `[DL]body`.[^fw7]
- **Parts 1 and 2.** The tracker treats them alike. `mdet_laf_judge_dl_target_part` picks the valid part nearest the
  current tracking position, and `mdet_laf_dl_start` picks parts by a priority list from tuning indices 159 to 161. The
  order of head and eye is therefore not critical, and we use part 1 = head and part 2 = eye to match the
  network.[^inf1]
- **Coordinates.** They are most likely centre x and y in the tracker's 640 × 480 frame.[^inf1] Three functions point
  that way. `mdet_laf_dl_search_tracking` takes the squared distance from list x, y to the tracker position,
  `mdet_laf_dl_pos_set` copies list-derived positions straight into that position, and `calc_ems12_offer_data` clamps the
  same position against 640.[^fw1]

### Classes

The subject setting (1 to 24) isn't stored in the list directly. A table turns it into a class first.[^fw1]

| setting | 1 | 2 | 3 | 4 | 11 | 12 | 13 | 14 | 21 | 22 | 23 | 24 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| class | 1 | 100 | 101 | 102 | 2 | 103 | 104 | 105 | 3 | 106 | 107 | 108 |

*Subject setting to list class. Any other setting gives class 0.[^fw1]*

- The tracker has its own limit for how long each of classes 100 to 108 may be lost. Other classes use a default.[^fw1]
- The code that reads the list doesn't filter by class.[^fw1]
- Settings 1, 11 and 21 take another writer branch.[^fw1]
- We haven't confirmed which value is birds. If the menu order is motorsport, aircraft, trains, birds, the bird setting
  would be 4, which gives class 102.[^inf1]

### Handshake

Three bytes tell the tracker when the list is usable.[^fw1]

- The valid byte must be non-zero.
- The selection byte holds the selected record, 0 to 7, or 255 for none.
- The ready byte is set to 1 last, so 1 means a new list. In hybrid mode the tracker sets it to 2 after reading.

## Tracker DL mode

Filling in the list isn't enough to make the tracker read it. It looks there only in its detection mode, which the
firmware calls DL. The decision is made on the live-view side and passed along in five steps. The offsets are here for
anyone following the code.[^fw1]

| step | where it is held | what it says |
|---:|---|---|
| 1 | bit `0x20` of the live-view evaluation task's client mask | a client bit. We don't know which client it stands for |
| 2 | halfword +1366 of the AF state | a copy of that mask |
| 3 | +24 of the tracking object, which is stored at +756 of the AF state | bit 5 of the copy |
| 4 | byte +107 of the message to the tracker | set when +24 is not zero |
| 5 | the tracker's mode flag | reloaded from the message at every mode change |

*How the tracker learns that detection is running, OM-5 II 1.1.[^fw1]*

The live-view evaluation task writes the mask when its clients change, and another routine clears bits one by one.
Neither has a case for `0x20`.[^fw1] Bit `0x40` sets a separate flag that the [tracking frame handler
reads](../hardware/motion-unit.md#who-starts-the-tracking-job). We haven't traced how the two are related.

It would be convenient for a mod to force one of these values, but they aren't only used here. The mode flag has 25
readers in all, and it also changes the lost timers (a 1/6 s set), `calc_chase_frame`, `judge_lost`, `get_lost_count_thr` and the
EXIF writers.[^fw1] Setting bit `0x20` in the mask would make the live-view evaluation task think a client is
running.[^inf1]

### Per-frame reading

Even in DL mode, the list may go unread. The per-frame reader in `mdet_laf_exec_ems1` also needs bit 1 of its job
parameter, and a gate byte that must be 0.[^fw1]

At tracking start the mode-change handler normally sets the gate byte to 1, which closes it. It leaves the gate open only
when the start came from a detection (source 2, below) and a record was already selected. Only then does it call
`mdet_laf_dl_start`, which reads the selected record from the list.[^fw1]

### Tracking-start source

The source records what tracking was started on. It is byte +7 of a 14-byte tracking-info struct on the focus side.
`mdet_laf_get_fcs_face_tracking_info` copies the struct to the tracker at the start, and `mdet_laf_chase_get_fcs_fd_data`
copies it again every frame. When a focus-side enable word is 0, the copy is zeroed.[^fw1][^fix1]

The focus side sets the source in `[TR]release_tracking_set`, from the kind of AF point in use.[^fw1]

| AF point type | byte +7 | other |
|---|---:|---|
| 10, 11, 12 (the DL kinds) | 2 | |
| 9 | 0 | byte +8 = 1 |
| any other | 0 | |

*Tracking-start source by AF point type.[^fw1]*

In other words, the tracker starts from a detection if the AF point was already on a detected subject. Writing 2 into the
tracker's own copy doesn't last, because the next copy overwrites it.[^fw1] In the stock OM-5 II the three setters for
kinds 10 to 12 are empty stubs, and nothing writes source 2.[^fw1]

### AF gates

Two AF gates stay 0 in the stock OM-5 II firmware. The OM-5 II's tracker mode doesn't need them, but the E-M1X does, for
its separate starter.[^fw1] The E-M1X starts DL tracking from the focus side, where `fcs_dl_start_tracking` picks a body
and calls the tracker's `mdet_dl_start_tracking` with an id and a part.[^fw7]

## OM-1 detection pathway

For a bird in flight, the age of the picture the detector is given matters as well as how quickly it answers. The OM-1's
live view offers pictures at a steady rate, and the detector takes the newest one when it's free.[^fw4] [Subject
detection](subject-detection.md) has the short version, and this is the longer one.

A counter in each frame's record moves in steps of 1/240 s and wraps every second. A frame is offered when the counter
divides evenly by N, which is normally 8 and gives 30 offers a second. At 60 fps that is every second frame, at 120 fps
every fourth and at 30 fps every one. At 15 fps there are only 15 to offer.[^fw4]

| field | meaning |
|---|---|
| frame +1360 | the counter. It steps by 240 / fps class, with classes 15, 30, 60, 120 and 240 |
| frame +76, or mode bit `0x4000` | either one makes N 4, for 60 offers a second |
| frame +1412 | 1 forces N to 8 |
| frame +1422 | bit 0 must be set for any offer. Detection must also be on |

*Fields that decide which frames are offered, OM-1 1.9.[^fw4]*

- Each offered frame gets its own picture buffer. If there isn't one, the frame is counted and skipped.[^fw4]
- The offer goes through `mdet_dl_offer_yc_data` and `request_cpu3` to the detect task on CPU3. The task keeps only the
  newest, and `get_last_yc_data_que` releases the older pictures.[^fw4]
- The task finishes one pass before it starts another. It starts the engine, waits, decodes the result and pushes it to
  the tracker. The real rate is therefore the lower of 30 (or 60) and what the pass time allows.[^fw4]
- The OM-1 can skip passes to save power. When motion results come in, the tracker checks the eight slots for a
  valid body. Five checks in a row without one can stop detection if `af_dl_saving` is on and EMS1 sees no motion.
  In that case, motion, a cancellation or switching the setting off will start it again. There's a second way to
  pause that doesn't need the count or the setting. We don't yet know what triggers it.[^fw8]
- The tracker can also [search round matched subjects](#one-detection-and-the-next-frame).[^fw8]

In November 2026 we aimed for the same 30 a second on the E-M5 III, taking the newest frame without a queue.[^inf2]
Our [January tests](subject-detection-older-bodies.md#keeping-up-with-continuous-autofocus) count results, including tracking.

### Subject-type menu

- The menu value is property `0x1e71`. It is read into the shooting settings (+206) and kept as `subject_detect`.[^fw4]
- Values are 0 off, 1 motorsport, 2 airplane, 3 train, 4 bird and 5 animal. There is no people entry. Faces and eyes
  use the separate face-detection path.[^fw4]
- Each type has its own network. Live-view start sends DL START with the type to CPU3, and a menu change while detection
  runs sends CHANGE_MODE. A loader task there maps types 1 to 5 to entries 0 to 4 of resource `0x800f` and sets up the
  engine for that network.[^fw4] The five entries are likely the five 9.3 MB blobs in bank 11.[^inf2]
- The tracker is tuned by type too. It picks its own rows of tuning `0x79a2` (270 to 354) for the active one, and birds
  and animals enable more parts.[^fw4] We found nothing in the focus code that reads the menu property or the
  type.[^fw4]
- A nearby byte, `tracking_status`, is easy to mistake for the menu. It says what AF follows now.[^fw4]

### Part choice

The list has room for a head and an eye, so you might expect the OM-1 to follow a bird's head when it can see one. On
built-in tuning the tracker chooses the body for every subject type. The thresholds for head-like parts (indices 164
and 165) are 65535, and the byte holding the score can't hold more than 255.[^fw4]

- All these settings come from tuning `0x79a2` at tracker start. Five sets of rows, chosen by byte +12 of the detection
  start message, turn parts on or off by type, but the thresholds keep those switches from having any effect.[^fw4]
- A start-up override table in RAM could replace tuning ids. Its contents are unknown.[^fw4]

On our E-M5 III running OM-5 II 1.1 XF2 test firmware, the tracker's position lined up with the head when one
was present.[^cam2] We think it was choosing the head.[^inf2]

The OM-1 has AF-point setters for the body and for individual parts. In the equivalent code the OM-5 II goes
straight to the tracker's point, AF point kind 4. The OM-1 also has a route that reads the tracking slot.[^fw4][^fw8]

### Re-acquiring

Sooner or later the bird goes behind something, or out of the frame. How soon can the tracker start again? The
OM-1 checks on every processing sequence whether it needs to restart a stopped or paused tracker.[^fw4]
`mdet_laf_restart` starts from the chosen detection's position, or else from the last tracker position.[^fw4]

The OM-5 II restarts from one place only, `judge_chase_object`, and not on every sequence. Its restart also runs
`start_exec` directly and skips the start handler that calls `start_notify`. The OM-1's fills in a start request and goes
through the normal start.[^fw4]

## Tracker lineage

The OM-1 and OM-5 II behave differently with a detection, but how much of the tracker underneath is shared? To find out,
we matched the 495 tracker functions we identified in OM-1 1.9 with those in two other bodies.[^fw5] A match means the
two look like the same function, not that the code is identical.

| body | functions matched | note |
|---|---:|---|
| OM-1 II 1.3 | 443 | 323 with the same instruction count, 120 changed |
| OM-5 II 1.1 | 214 | low-level parts the same size, DL glue much smaller |

*OM-1 1.9 tracker functions found in the newer and smaller bodies.[^fw5]*

The OM-1 II appears to keep the OM-1 design. On the detection-to-AF path (25 functions), 18 are the same size.
`judge_dl_subject` (425 instructions, OM-1 406), `dl_add_list` (604) and `calc_offer_data` (529, OM-1 526) grew
slightly.[^fw5]

| function | OM-1 1.9 | OM-5 II 1.1 |
|---|---:|---:|
| `dl_calc_cor` | 148 | 148 |
| EMS1 register values | 125 | 125 |
| `int_lost_target` | 330 | 330 |
| `calc_subject_region` | 118 | 118 |
| `dl_add_list` | 586 | 48 |
| `dl_detection_list` | 310 | 134 |
| `dl_pos_set` | 142 | 69 |
| `dl_slow_fps` | 390 | 241 |

*Instruction counts of paired tracker functions. Pairs inside the DL block may be off by one function.[^fw5]*

The top half of that table is tracking and the bottom half is what connects detection to it. The tracking sizes match,
while the connecting functions are smaller on the OM-5 II. It most likely runs the same tracker core with a cut-down
detection feed.[^inf2]

- The obstacle shield, distance forecast, lost event, `save_subject_info`, phase-detect depth tracker correction and
  `mdet_laf_pause` exist in the OM-5 II at the same size and caller count.[^fw4]
- We used to say the OM-1 paused because the motion data was unreliable. In 1.9 the two routines we labelled
  `ems1_pause` take in the list from subject detection. The pause itself depends on the tracker's state and a saved copy of
  a byte from the focus side. See also [Moving object detection](../hardware/motion-unit.md#moving-object-detection).[^fw8]
- The OM-1 gives some starting points priority in `start_exec`. Only part of that step remains in the OM-1 II.[^fw5]

## From tracker to AF point

Once the tracker has settled on a position, it still has to reach the AF point. The tracker publishes one position per
frame, which the firmware calls the offer, and in the OM-5 II it gets there in four steps.[^fw1]

1. `fcs_tracking_get_mdet_coordinates` copies the offer each frame.
2. `fcs_coordinate_update_af_area_tracking` clamps it to 640 × 480. It copies the offer only while
   `tracking_af_area_continue` returns 0.
3. The result goes into the tracking slot.
4. `fcs_coordinate_set_af_point_tracking` writes AF point kind 4 into the AF point block.

Only that setter writes AF kind 4.[^fw2][^cam2] Two other places in the code look as if they lead to it, and we followed
both before a camera test ruled them out. One is the AF-point refresh, which has 8 callers in the AF control loops. It
switches on the AF source byte and calls the setter for source 4. The other is a direct call in the same dispatch code the
OM-1 uses. Neither call ran in C-AF+TR in our tests.[^cam2][^fix2]

### Kind-4 branch at AF start

This branch looks like the tracking path too, but most likely isn't. It seems to carry the AF area over from the last
track when a new `0x1100` or `0x1200` start arrives with property `0x8c31` on.[^inf1][^fix1]

The focus task's target choice puts tracking first. It picks kind 4 when `tracking_af_area_continue` returns 1 and the
tracking slot is valid. Then come the DL and other kinds 8, 2, 9 and 3.[^fw1]

`tracking_af_area_continue` returns 1 only when all four conditions hold.[^fw1]

| # | condition | meaning |
|---:|---|---|
| 1 | the AF+MF state is not 2 | 2 is most likely "manual focus override active"[^inf1] |
| 2 | `area_continue` is not 0 | copied from byte +14 of the focus command, built from property `0x8c31` |
| 3 | the focus command is `0x1100` (S-AF) or `0x1200` (most likely C-AF) | it is `0x3000` at init |
| 4 | the tracker offer's in-area byte is 1 | 0 when the tracked centre leaves the AF-able area margins |

*The four conditions of the kind-4 branch.[^fw1]*

- Condition 4 uses margins of x +12/−10 and y +14/−8 inside the AF-able area's bounds. The byte starts at 1. A track at
  the frame edge therefore also blocks kind 4.[^fw1]
- In C-AF+TR holds the focus command was `0x1202`, `area_continue` was 0 and property `0x8c31` was 0, so conditions 2
  and 3 failed.[^cam1]
- `0x1202` is the C-AF hold command from `trigger_ready`. `0x1200` is the C-AF start.[^fw1]
- The same gate exists unchanged on the stock E-M5 III and the E-M1X. Property `0x8c31` is read on both, so it is not
  the subject-detection setting.[^fw6]

### C-AF area chooser

This is the path C-AF and C-AF+TR do use, on every frame while a C-AF state is 1 to 4. A case byte picks one case per
frame, so there is no priority order among them.[^fw1]

| case | AF point |
|---|---|
| 1 | kind 8 |
| 2 | kind 9 |
| 3 | kind 2 or 1 |
| 4, 5, 7, 8, 9 | DL kinds 10 to 12 when the DL AF gate is non-zero, else the normal area |
| 6 | kind 4 (tracking) when a halfword is non-zero, else the normal area |

*C-AF area chooser cases.[^fw1]*

Case 6 calls `fcs_coordinate_set_af_point_tracking`. It sets kind 4 in the AF point block, not in the focus task's
target kind byte.[^fw1]

The "C:CAF Restart" step picks the case. It tries the other AF gate first, then the DL gate, then tracking.[^fw1]

- The tracking branch writes case 6, with +16 = 1 for a point inside x 62 to 578 and y 60 to 420.
- It needs control type byte +85 of the focus-side tracking state to be 1, and `tracking_af_area_continue` to be
  non-zero.
- Byte +85 is 2 after a subject match, and that would skip tracking.

Those are the conditions for choosing a case at restart. Copying an offer during a hold is a separate check.
We haven't traced both checks in the same sequence.

On our E-M5 III using XF2 test firmware, the case changed with what we gave it. With no detection, C-AF+TR took case 6 on
a subject (kind 4, every frame), and idle frames took case 4 or 5.[^cam1] In a test build that supplied its own detections
and filled in the unused setters, it took case 7 on a detected bird (DL, kind 11, moving once per detection pass).[^cam1]
Stock OM-5 II 1.1 leaves the DL gate at 0, so there case 7 gives the normal area.[^fw1] A later build kept a detected bird
on case 6 ([test results](subject-detection-older-bodies.md#tracking)). Tracking state byte +84 is 1 in C-AF+TR and 2 in
plain C-AF.[^cam1]

### S-AF

S-AF takes its area only in the AF-area init, at every AF start.[^fw1]

- The init picks a type, 8, 2 (touch), 1, 9, 3 or 5 (the normal area). It then dispatches to the setters, where 5 is
  the default.
- It never picks the tracking setter. That setter is reached only from the focus task's continuous step and the C-AF
  loop.[^fw1] In our log no tracking client ran in S-AF, so S-AF doesn't read the tracking point.[^cam2]
- The tracker itself isn't confined to C-AF+TR. It also ran in plain C-AF in [our
  log](../hardware/motion-unit.md#camera-log), with our detection code running. We don't know whether it does so
  without that code.[^cam2]
- The "C:..." chooser strings (`C:Oneshot`, `C:CAF Start`, `C:TR`) all belong to the C-AF module.[^inf1]

The init is not S-AF only, though. The focus command handler calls it for commands `0x1100`, `0x1200`, `0x1800` and
`0x1a00`. `abort_request` calls it too, and `special_af_frame` calls it directly from the focus-side task. The handler
stores the new command only after the init has returned. During the init the command word still holds the previous command,
so a stale `0x1100` can show outside a half-press.[^fw1]

> [!WARNING]
> Code added inside the AF-area init also runs for other commands and from another task. A hook there reset our test
> camera about a second after the hook was armed, and the reset cleared the RAM that held the crash trail.

The `0x1100` and `0x1200` start cases meet at one point after the init, and a hook there is reached on every S-AF
half-press. The DL target slots read invalid at that point, so they need filling before a DL point can be set.[^cam1]

### User AF point and area

This is how the firmware stores the AF point and area you choose.

- A target slot holds the AF point index (+0, halfword, under 121 for the 11 × 11 grid), the area mode (+2), the grid
  type (+3), and the area width (+4) and height (+6) in AF points.[^fw2]
- The kind-0 setter converts the index and writes the centre and area into the AF point block, in 640 × 480 units, only
  while the AF point kind is 0. It also copies the width and height to block +`0x30` and +`0x32`.[^fw2]
- Changing the area mode left the size at 47 × 33 in our tests. Grid type sets the cell size, 47 × 33 for grid 0, else
  34 × 34. The area mode byte is copied to block +4.[^cam2]
- A recorder stores the size as h << 8 | w. Its own mode 6, most likely All, is stored as `0x0f0f`.[^fw2] The slot's
  area mode uses other numbers. On our camera, slot mode 6 was the cross, with a 3 × 3 area.[^cam5]
- Mode 7 sorts width and height into 1 × 1, up to 3 × 3, and 5 × 7 or larger.[^fw2]

## Display

None of this is visible while you're shooting, apart from a frame on the screen. The look of that frame tells you how far
the camera has got with the subject. The OM-1 draws one body frame per subject, and it has three looks.

| look | meaning |
|---|---|
| thin plain grey or white frame | a subject is detected but not taken, because the AF point is not on it |
| white frame with corner chevrons | the subject is taken |
| green frame | the camera has focused on it |

*Subject frame looks on the OM-1, from screenshots and a video frame of a bird.[^cam3]*

### OM-1

In C-AF+TR with subject detection, the frame is the body box.[^cam3]

- With the AF point off the bird, the box is a plain thin grey or white rectangle with no corner chevrons. A detected
  subject is used only when the AF point is inside its box.
- Once the camera takes the subject for tracking, the frame is white with corner chevrons. It turns green on focus.
- A small square marks the eye. There is no head box.
- Green AF brackets sit on the body centre, not the head.

The green frame is the AF result frame.[^fw4]

- `osd:upload_af_info` takes the AF status record. Result code 0 sets indicator status 1, and code `0x2700` sets 2.
- `set_indicator_on` turns that into AF-info type 1 (OK) or 9 (NG). `get_af_info` adds flag bits.
- The list holds one rectangle, the AF frame of the current AF point kind, scaled by 5/4.

The OM-1 is colouring the frame that AF used, from the AF result, and not a separate detection box.[^fw4]

On the OM-1 1.9 the detection display code passes a frame type byte with the
AF-frame list, and the drawer picks the style from that type with a lookup.[^fw4]

### OM-5 II

- The OM-5 II firmware has the same layer and lookup. Its list setter drops the type, and its drawer never reads it or
  calls the lookup, so every list is drawn in the default green.[^fw4]
- It has no `osd:` module.[^fw4]
- Its lock-on frame is a native white frame with thick corner chevrons, close to the OM-1's "taken" frame. Its setter
  copies x, y, w, h and a state halfword and asks for a redraw of layer 2 when mask bit 2 is on. The C-AF+TR dispatcher
  feeds it.[^fw4][^cam2]
- We tried sending the lock-on frame every pass in C-AF, but it moved on screen only every 3 to 5 s.[^cam2]
  Our hooks were inactive in that test, and the next day the same call made the white frame follow the bird in
  C-AF on our E-M5 III running OM-5 II 1.1 XF2.[^fixJan]

### Box layer in tracking

In C-AF+TR our own subject boxes [disappeared on a half-press](subject-detection-older-bodies.md#tracking). The camera's
code was switching their layer off.[^fw1]

Subject boxes are drawn on the AF-target list layer (display kind 4, enable-mask bit 4, separate from AF point kind 4). In C-AF+TR the native frame-mode refresh
rebuilds the enable mask from `af_frame_type`.[^fw1]

| `af_frame_type` returns | when | layer |
|---:|---|---|
| 2 | setting `0x9a31` = 2 and the C-AF cluster object +4 = 1 | AF-target list layer on |
| 1 | the focus-side tracking state +84 = 1 | lock-on frame layer, mask bit 2 |
| 0 | otherwise | |

*Frame type and enable-mask layers.[^fw1]*

- In tracking, the refresh drops bit 4 and the list disappears.[^fw1]
- The converter from mode word to mask skips the write when the mode word is unchanged. Direct writes to the mask bypass
  that cache, so re-setting bit 4 sticks until the next native mode change.[^fw1]
- The native cluster clear can also blank the list when the cluster object +5 is 1. No single flag keeps the list on.[^fw1]

### Green cluster

The OM-5 II's `set_ui_status` picks the cluster handler from the focus command. For stills, `0x1100` always draws the
S-AF cluster. `0x1200` and `0x1600` draw the C-AF cluster only while the AF system type is 0.[^fw2] In C-AF our tests
saw the cluster block stay 0, which fits a non-zero type there.[^cam2][^inf2]

The cluster display block has +5 = 1 while the cluster is shown. Its setter also sends a count (+6) and rectangles (+8)
to the AF-frame list, and the cluster clear resets both. The callers sit in the `take_focus` task.[^fw2] That flag is
most likely the focus-acquired signal, the moment the OM-1 turns its frame green.[^inf2]

## Motion between passes

Running the detector more often doesn't entirely solve the problem of the bird in flight. With the camera idle, [our
network](subject-detection-older-bodies.md#detection-rate-during-af) takes about 14 ms per pass, which would fit within
an 18 ms live-view frame (55 fps). In live tracking it took 16 to 25 ms, and the average of 21 ms doesn't fit.[^cam2]
Even when a pass does fit, a drawn box would still belong to the picture the network saw, 1 to 3 frames ago by our
estimate. Measured motion could move that box forward to the current frame, even when passes are frequent.[^inf1]

The camera already measures motion for its tracker. EMS1 jobs run one at a time from a FIFO, with no fixed slot. The
tracker reads at most 3 × 3 blocks in each of 3 areas, and that limit is in the tracker's data layout.[^fw1]

Two native clients can publish per-frame motion at fixed addresses.[^fw1] We saw only one of them run in our test.[^cam2]

- **Tracking** (mask bits `0x02` to `0x08`, active in our C-AF+TR test) publishes area A and B motion per frame, a ring
  index (it hardly changed in our log, so it can't count frames) and the fused tracker position in 640 × 480.
- **Motion AF** (mask bit `0x10`) publishes a 4 × 4 motion field around the AF point, already in 640 × 480 units, with
  x, y, flags and a new-result index. When the AF point sits on our box, the field sits on our subject.
- Which modes switch bit `0x10` on was not known from the code.[^inf1] A logging test saw no clients in S-AF, mask
  `0x04` in C-AF, `0x02` in C-AF+TR and motion AF never.[^cam2]

The raw EMS1 output buffers are per-frame image-pool buffers, freed after the tracker reads them. A mod should read the
copy kept by the active client instead.[^fw1]

A mod could also run its own EMS1 job. The request block of the tracking job shows the recipe, a preset register image,
area registers, result slots and the resized-frame queues of the `take_mov` clients as input. It only has input frames
while a `take_mov` client runs.[^inf1]

See also: [Motion search unit](../hardware/motion-unit.md).

## Open questions

| question | state |
|---|---|
| which client bit `0x20` of the client mask is | not known |
| bird class value against the subject menu | 102 inferred from the menu order |
| how often the OM-1 reads the same result again before a new one arrives | not traced |
| does the OM-1 ever use an old result when it skips a new one? | possible on one path, not observed |
| when the OM-1 fits a line through past positions | not traced |
| how long the OM-5 II keeps a slot picked between results | not traced |
| which modes switch on motion AF (mask bit `0x10`) | not seen in a first logging test |

*Open questions on tracking.*

## Further reading

- [Subject detection](subject-detection.md)
- [Face and subject AF options](af-detect.md)
- [Autofocus and tracking AF](autofocus.md)
- [Bringing subject detection to older bodies](subject-detection-older-bodies.md)

## Address reference

<details><summary>Subject list and tracker, OM-5 II 1.1</summary>

| item | address |
|---|---|
| subject list header | `0xa272ad04` |
| first record | `0xa272ad18` |
| valid byte | `0xa272acbc` |
| ready byte | `0xa272aef8` |
| selection byte | `0xa272aef9` |
| DL request copies (header +4, +6, +8) | `0xa272acd0`, `0xa272acd2`, `0xa272acd4` |
| subject request bytes (header +12, +14, +16) | `0xa272b11a`, `0xa272b11c` (subject setting), `0xa272b11e` |
| object id source | `0xa272e09e` |
| native list writer | `0x60639496` |
| writer branch for settings 1, 11, 21 | `0x606392e5` |
| class mapper and table | `0x6063c6b8`, `0x607a8bc0` |
| list reader, ready byte set to 2 | `0x60638543`, `0x606385d1` |
| tracker DL mode flag | `0xa2735c9c` |
| mode-change handler | `0x60646248` |
| gate byte, set at start | `0xa27366d7`, `0x606465b3`–`0x606465c9` |
| tracking-start source (struct +7) | `0xa2733d6f` |
| selected record at start | `0xa2736314` |
| start path | `0x60645360` |
| `mdet_laf_dl_start` | `0x60658731` |
| `mdet_laf_get_fcs_face_tracking_info` | `0x6064581b`, copy at start `0x6064547b` |
| `mdet_laf_chase_get_fcs_fd_data` copy | `0x6064a13b` |
| focus-side tracking info source, enable word | `0x605a616e` (pointer `0xa276605c`), `0xa276607c` |
| `[TR]release_tracking_set` writes | `0x6078248f`, `0x607825d7` |
| `mdet_laf_judge_dl_target_part` | `0x60658c4b` |
| `mdet_laf_dl_search_tracking` | `0x6065957c` |
| `mdet_laf_dl_pos_set` | `0x6065a1b1` |
| `dl_slow_fps`, slow-rate flag | `0x6065a3d6`, `0xa2733d5e` |
| tracker position | `0xa273429a`, `0xa273429c` (`0xa273429a`–`0xa27342a0`) |
| search positions | `0xa27342a8`–`0xa27342ae` |
| ring slot picked, slot index | `0xa27366d6`, `0xa27366d4` |
| DL time-series entries | `0xa2736440`, `0xa2736470` |
| `calc_ems12_offer_data` | `0x6064ec20` |
| restart, `judge_chase_object` | `0x606564a0`, `0x60656697` |
| `start_exec`, `start_notify` | `0x60645c66`, `0x60631761` |

*Subject list and tracker addresses, OM-5 II 1.1.*

</details>

<details><summary>AF side, OM-5 II 1.1</summary>

| item | address |
|---|---|
| AF state machine, tracking object build | `0x60598d7c`, +24 set at `0x60598dbf`–`0x60598dc9` |
| AF state +1366 copy | `0x60597d4c` |
| live-view evaluation client mask, update, clear | `0x620caa98`, `0x602b2af2`, `0x602b2907` |
| AF gates | `0x606d8f97` (DL), `0x606d8f9b` |
| DL AF-point setters (kinds 10, 11, 12) | `0x606d9d45`, `0x606d9d48`, `0x606d9d4b` |
| tracker offer `mdet_laf_get_fcs_coordinates` | `0x606521ea` (valid `0xa2735c9e`, x and y `0xa2735d02`, `0xa2735d04`, in-area byte `0xa2735d07`) |
| `mdet_laf_calc_offer_data` copy, in-area source | `0x6064ff34`, `0xa2734ff4` |
| in-area writes, init | `0x6065acf7`, `0x6065ad0c`, `0x60646f67` |
| `fcs_tracking_get_mdet_coordinates` | `0x60782258` |
| `fcs_coordinate_update_af_area_tracking` | `0x606da818` |
| tracking slot | `0xa2750f74` |
| `fcs_coordinate_set_af_point_tracking` (kind-4 setter) | `0x606d9823` |
| AF point block | `0xa2751110` |
| target choice, target kind byte | `0x606e9a64`, `0xa2752178` (fall-through write `0x606e9c4f`) |
| `tracking_af_area_continue` | `0x606d8f10` → `0x607826b9` |
| focus command word (`FCS_COM_DATA`), `area_continue` | `0xa2750e78`, `0xa2750e7d` |
| `area_continue` copy, command byte +14 build | `0x606d3155` in `0x606d3137`, `0x607574ac` |
| property `0x8c31` copy | `0xa2765e6d` |
| AF+MF state | `*(0xa2766080)+62`, copied at `0x60795f87` |
| C-AF hold `0x1202` writes in `trigger_ready` | `0x60786602`, `0x607878e5`, `0x607886db`, `0x6078bc1b` |
| C-AF start `0x1200` | `0x60786523` |
| AF-point refresh, source-4 call | `0x606e92a9`, `0x606e92d2` |
| setter dispatch, direct kind-4 call | `0x606dada2`, `0x606dade1` |
| C-AF area chooser, state, case byte, table | `0x607234c8`, `0x6215e55c`, `0x6215a954`, `0x607e29e0` |
| case-6 halfword, call, DL kinds | `0x6215a960`, `0x6072044e`, `0x60723547` |
| "C:CAF Restart" step, gate tries | `0x60720c82`, `0x60721587`, `0x607213ab` |
| tracking branch, case-6 write, area check | `0x6071fe58`, `0x60720d54`, `0x6072394a` |
| focus-side tracking state (+84, +85) | `*(0xa2766058)`, +85 set to 2 at `0x607820b3` |
| C-AF first step | `0x60720b36` |
| AF-area init, call, dispatch | `0x606d8bee`, `0x606dadf2`, `0x606d8d26` |
| normal setter (kind 0) | `0x606d91b4` |
| focus command handler, command store | `0x606d2cf3`, `0x606d2e1b` |
| init calls for `0x1100`, `0x1200`, `0x1800`/`0x1a00` | `0x606d2dce`, `0x606d2e0c`, `0x606d2e7a` |
| `abort_request` calls | `0x606d28f5`, `0x606d299a`, `0x606d2be5`, `0x606d2bf8` |
| `special_af_frame` call | `0x607920b5` |
| command table | `0x607d50fc` |
| S-AF and C-AF start cases meet | `0x606d2e14` |
| DL target slots | `0xa2751008`, `0xa2751020`, `0xa2751038` |
| user AF point slot | `0xa2750f1c` |
| index conversion, cell size write | `0x606dae01`, `0x606d8f9f` |
| centre, area in the block | `0xa2751120`, `0xa2751124`, `0xa2751128`, `0xa275112a` |
| area mode copy | `0xa2751114` |
| size recorder, mode 7 sort | `0x6072f55f`, `0x60721d93` |

*AF-side addresses, OM-5 II 1.1.*

</details>

<details><summary>Display and motion, OM-5 II 1.1</summary>

| item | address |
|---|---|
| enable mask | `0xa264353c` |
| frame-mode refresh | `0x602ab1a3` (from `0x602aafa3`) |
| `af_frame_type` | `0x605a78b7` → `0x606dd5ba` |
| mode word to mask, cache | `0x602ae852`, `0x620c908e` |
| mask write | `0x6004692e` |
| cluster object pointer | `0xa27515e4` |
| cluster clear, C-AF cluster set | `0x606dd638`, `0x606ddb73` → `0x606ddbc2` |
| S-AF cluster | `0x606ddb3d` |
| `set_ui_status` and callers | `0x606dd350`, `0x606d2985`, `0x606d2a4b`, `0x606d30ba`, `0x606dd4bf` |
| camera record (movie mode) | `0xa2765e54` |
| AF system type, check, writer | `0xa2750eb4`, `0x606d81ed`, `0x606d85fb` |
| `take_focus` callers of the cluster | `0x6078f026`, `0x6079031d` |
| lock-on frame setter, data, redraw | `0x600469b5`, `0xa2643540`, `0x60046a92` |
| C-AF+TR dispatcher | `0x60596866` |
| AF-frame list setter, lookup | `0x60046a1f`, `0x60046aef` |
| tracking area A and B motion | `0xa2736998`, `0xa273699c`, `0xa273699a`, `0xa273699e` |
| tracking ring index | `0xa2736997` |
| motion AF field x, y, flags | `0x621478ac`, `0x621478cc`, `0x621478ec` |
| motion AF new-result index, valid, grid row and column | `0x62146d9d`, `0x6214769c`, `0x621476a0`, `0x621476a1` |
| tracking job request block, input queues | `0x620cdd8c`, `0x620cdd80`–`0x620cdd8a` |

*Display and motion addresses, OM-5 II 1.1.*

</details>

<details><summary>OM-1 1.9</summary>

| item | address |
|---|---|
| valid-part flag check, flag | `0x6085816e`, `0xa337f081` |
| tracker source write, source | `0x608581e4`, `0xa337834c` |
| committed position | `0x6084a136`, `0xa3379058` |
| cached or current offer | `0x6084abc5`–`0x6084ad56` |
| line fit through past positions, offer write | `0x60851554`, `0x60851c49` |
| matched windows | `0x60858b25`, `0x60859ae8` |
| offer published, read, copied to tracking slot | `0x6084bb00`, `0x6084e982`, `0x608e6c4b` |
| `C:TR`, part setter | `0x60941cca`, `0x608e7782` |
| window half sizes, tuning `0x79a2` indices 187, 189, 33 and 58 | `0x6084cb0c` |
| `slow_fps` | `0x60858749` |
| part chooser, loader | `0x60857ce9`, `0x608418ef` |
| start-up override table source | `0x628ac700` |
| "tracker left the box" flag, report record | `0xa33794d8`, `0xa33794fe` |
| empty AF hook | `0x6092d950` |
| detection manager handler, `idx_near` | `0x6053b8cc`, `0x608e299c` |
| restart handler, `mdet_laf_restart` | `0x60840e06`, `0x608544e0` |
| tracking engine state, detection valid | `0xa337f084`, `0xa337d948` |
| start request | `0xa337a0d4` |
| detection list intake and handling, previously labelled `ems1_pause` | `0x6085aefe`, `0x6085a954` |
| check for a body, power-saving decision, flag stored | `0x6084599a`, `0x60876180`, `0x60845a0e` |
| no-update mark set, mark read, skip that leaves the mark unchanged | `0x6082d1e9`, `0x608554ac`, `0x6082d324` |
| detection list packing, list, tracker's working copy | `0x60837d57`, `0xa3376b58`, `0xa337b5f4` |
| pause flag test, restart check | `0x6085ab68`, `0x6085ab8b` |
| start-point priority in `start_exec` | `0x60840401`, `0x608406e9` |
| AF-point setter dispatch, part byte, tracker setter | `0x608e7738`, `0xa33b0108`, `0x608e5582` |
| phase counter step, fps classes | `0x606fb78f`, `0x606fd940` |
| offer checks | `0x606fd654`, `0x606fd641` |
| 60-a-second mode flag | `0x62a4119c` (`0x606fae73`) |
| picture allocation, failure count | `0x606fde7b`, `0x62a412c8` |
| `mdet_dl_offer_yc_data`, detect task | `0x6082b92c`, `0x6082cb08` |
| `get_last_yc_data_que`, done event, push to tracker | `0x6082d713`, `0x600436d6`, `0x6085aef9` |
| DL power saving | `0x6087609a` |
| profile record table | near `0x609e1460` (36-byte records, name at +16) |
| subject menu value | `0x62a411a3` |
| menu log table | `0x60359120` |
| DL START, CHANGE_MODE | `0x606fb296` → `0x6082b602`, `0x603c58a2` → `0x6082b7ba` |
| cross-CPU call, packer, message copy | `0x60056b1d`, `0x6082bd85`, `0xa3375b98` |
| CPU3 DL task, type | `0x6082cb24`, `0xa3375c74` |
| loader task, event, call | `0x6082d8d2`, `0x600436d2`, `0x6082d9d4` |
| type to index, engine set-up | `0x60833de9`, `0x6082dafa` |
| network resource table | `0x9511ca00` |
| tracker type read, active type | `0x60838d3b`, `0xa3375c75` |
| `tracking_status` | `0x62a411a4` (`0x606fb468`) |
| `osd:upload_af_info`, status set | `0x608e940a`, `0x608e98bc` |
| `set_indicator_on`, `get_af_info`, scaling | `0x608ea258`, `0x608ea6c3`, `0x608ea344` |
| `osd:get_af_info` | `0x608e958b` |
| AF-frame list setter, type, style word | `0x600467ee`, `0xa3209011`, `0xa3209012` (`0x6004686c`) |
| drawer, style lookup | `0x6102e558`–`0x6102ed46`, `0x60046908` |

*OM-1 1.9 addresses.*

</details>

| item | address |
|---|---|
| kind-4 branch gate, stock E-M5 III 1.7 | `0x606fdf69` |
| kind-4 branch gate, E-M1X | `0x6074f28b` |
| `fcs_dl_start_tracking`, E-M1X | `0x606b5d4a` |
| `mdet_dl_start_tracking`, E-M1X | `0x606179de` |

*Stock E-M5 III and E-M1X addresses.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the OM-5 II 1.1 firmware, 2026-11-25.
[^fw2]: Read in the OM-5 II 1.1 firmware, 2026-11-26.
[^fw3]: Read in the OM-1 1.9 firmware, 2026-11-25.
[^fw4]: Read in the OM-1 1.9 and OM-5 II 1.1 firmware, 2026-11-26.
[^fw5]: Counted in our function lineage tables for OM-1 1.9, OM-1 II 1.3 and OM-5 II 1.1, 2026-11-26.
[^fw6]: Read in the stock E-M5 III 1.7 and E-M1X firmware, 2026-11-25.
[^fw8]: Read in OM-1 1.9 firmware, 2026-12-29 and 2026-12-30. Selection at `0x6085816e`–`0x60858198`, copy at `0x6085822e`–`0x60858294`. See the [address reference](#address-reference) for the rest.
[^fw7]: Read in the E-M1X firmware, 2026-11-25.
[^cam1]: Seen on our E-M5 III using XF2 test firmware, 2026-11-25.
[^fixJan]: Corrected 1 January 2027 from the camera tests of 26 and 27 November 2026.
[^cam2]: Seen on our E-M5 III using XF2 test firmware, 2026-11-26.
[^cam3]: Seen on an OM-1, in screenshots and a video frame, 2026-11-26.
[^cam5]: Seen on our E-M5 III using XF2 test firmware, 2026-11-27.
[^inf1]: Inferred, not tested, 2026-11-25.
[^inf2]: Inferred, not tested, 2026-11-26.
[^fix1]: Corrected 2026-11-25 after camera tests and further reading. The older readings are in [History](#history).
[^fix2]: Corrected 2026-11-26 after a camera test. The older reading is in [History](#history).

## History

- 2026-12-30: We removed advice about C-AF and C-AF+TR that we had credited to OM System. We have no source for it.
- 2026-12-30: We said bit `0x20` of the client mask was most likely subject detection. The code doesn't show which client
  it stands for.[^fw1]
- 2026-12-30: We said tracking runs only in C-AF+TR. In our log the tracker also ran in plain C-AF, with our own
  detection code running.[^cam2]
- 2026-12-30: We used our network's idle time to say a pass fits within a live-view frame. In live tracking the average
  pass was longer than that.[^cam2]
- 2026-12-30: We said AF only used the tracker's position when there was no part to follow. On the OM-1 1.9
  one route reads the tracking slot directly. Another looks for a part first.[^fw8]
- 2026-12-30: We said detection stopped after five offers with no detection. The tracker counts checks made
  when motion results arrive. There's also a second way for detection to pause.[^fw8]
- 2026-12-29: we confused a valid part with a change of part on the OM-1. The copy tests validity. We also
  missed the copy on the OM-5 II's slow path.
- 2026-12-29: the age of the picture behind our box was an estimate. We had described it as a test result.
- 2026-12-29: we ruled out motion prediction too readily. One routine fits a line through past tracker positions.
  We don't know when it's enabled.
- 2026-12-29: we said `dl_slow_fps` handled the frames between results. We haven't shown that its branch runs then.
- 2026-12-29: we took `ems1_pause` for a check on the reliability of motion data, and suggested it was there to deal with
  drift. We've withdrawn both readings. On the OM-1 1.9 its list comes from subject detection.
- 2026-12-29: we said the OM-1 picks a bird back up as soon as the detector finds it. The restart checks don't show that.

- 2026-12-29: the text called every detected subject's frame white. On the OM-1 the plain frame can look grey or white.
  The corner chevrons distinguish a subject taken for tracking.[^cam3]

- 2026-12-29: the overview showed detection feeding the tracker and the focus task as if the stock OM-5 II did this. It
  has no detection network, and the functions for a detected AF point are empty. The case 7 result came from our own
  detections in a test build.
- 2026-12-29: we wrote of 495 named OM-1 tracker functions. We identified 495, and 165 of them have names.
- 2026-12-23: the area list gave mode 6 as All. That is the recorder's own number. In the target slot, mode 6 is the cross.
- 2026-12-11: our own tracking tests moved to [Bringing subject detection to older bodies](subject-detection-older-bodies.md), so this page explains the camera's tracker only.
- 2026-11-25: the tracking-start source was first read as written only by the face start, with the value 1. It is a
  copy of the focus side's tracking info, which gives 2 for the DL AF point types.
- 2026-11-25: property `0x8c31` was first read as the "tracking AF on" setting of C-AF+TR, and the kind-4 branch as the
  per-frame C-AF+TR path. Our tests showed it 0 in C-AF+TR. The branch is most likely a start-of-AF path.
- 2026-11-26: the direct kind-4 call in the setter dispatch, and then the source-4 call in the AF-point refresh, were
  each taken as the C-AF+TR writer of AF kind 4. Neither ran. The kind-4 setter itself is the only writer.

