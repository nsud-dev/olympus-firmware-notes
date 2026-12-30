# Live ND port layers

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

In early tests of Live ND on our E-M5 III, the camera either kept taking pictures or reset itself
about a second into the shot.[^cam1] What went wrong when the same code ran on a different camera?
The E-M5 III has functions that do the same jobs as the OM-5's, but some of them expect different arguments or do something extra.

We took the Live ND steps from the E-M1 III and checked them against the OM-5 1.2. Each call between those steps
and the E-M5 III's own code is a join point. The port is our test firmware, based on the stock E-M5
III 1.7 software. The stock camera has the shooting code described here but not the Live ND steps.
[Live ND](../features/live-nd.md) covers the feature and its results, including the resets that remained, and [Feature
ports](../guides/port-anatomy.md) tells the same story as a guide.

## Summary

- The port has three layers. Our own code sits on the ported Live ND steps, and those sit on the E-M5 III's native
  code.[^fw3]
- We read through the end of the capture on 6 November and found four calls with wrong arguments or event numbers, and
  three helpers that differ from the OM-5's.[^fw1]
- A live trace caught a reset earlier in the shot, before the camera reached any of those four calls. At capture start,
  an E-M5 III function wrote through a pointer our port had left at zero.[^cam1]
- Getting the capture to end was only part of the job. The port also had to merge the frames to make a picture.
  Our E-M5 III saved merged photos at ND2, ND4, ND8 and ND16.[^cam1]
- Checking the arguments isn't enough. When ported code calls an E-M5 III function, compare that function with the OM-5
  one it replaces.[^cam1][^fw2]

The E-M1X has its own version of the output builder discussed below. It takes no record pointer, so the fault we
call F1 doesn't apply there. We compared only the stock code.[^fw4]

*Other cameras: Also on the E-M1X. [All cameras](../bodies/cameras.md).*

## The three layers

The camera's [shooting sequencer](shooting-sequencer.md) moves through numbered states during a shot. The OM-5 has three
for Live ND, called DigitalNd in its firmware. We added them to the E-M5 III under new numbers.

| step | OM-5 1.2 state | our port's state |
|---|---:|---:|
| capture the frames | 31 | 35 |
| take dark frames for noise reduction | 32 | 36 |
| finish the photo | 33 | 37 |

*The Live ND states.[^fw3]*

1. **Native E-M5 III code.** This is the state machine itself, the capture engine with its frame queue, the frame pools,
   the develop pipeline and the camera task. We hook into it and otherwise leave it alone.[^fw3]
    - The OM-5 has the same design with Live ND built in. It tests its Live ND flag, at ctx+2196 in the shooting
      context, in 22 places.[^fw3]
    - The E-M5 III has the plumbing compiled in but switched off.[^fw3]
2. **Ported Live ND states.** We first took them from the E-M1 III, in October, and then checked them instruction by
   instruction against the OM-5 1.2. The OM-5 runs the E-M1 III's software branch on hardware like the E-M5 III's
   ([body comparison](../bodies/comparison.md)).[^fw3]
3. **Our own code.** It arms Live ND from a request file, sends the sequencer into state 35 and writes logs. In the first
   version it also stood in for the OM-5's image-engine calls (begin, add and finish), so nothing was merged. We call
   those the dry stand-ins.

The calls between layers 2 and 1 need particular care. The two sides come from different software branches, so a native helper can do
the same job and still want different arguments.[^fw1] Rule 13 on [Modifying the firmware](patching-techniques.md) comes
from this.

## Join points found on the camera

A reset wiped any log we kept in memory, so on 12 November we traced each run live over the [Wi-Fi debug
shell](../features/wifi-debug-shell.md). Six join points turned up. They are below in the order a shot reaches them, and
the table after them has the addresses.

1. **Capture start.** The E-M5 III's start function writes -1 through three pointers in the request. Two of those writes
   replace the frame count, so a burst of N frames never ends. The OM-5 leaves the third pointer at zero, so on the E-M5
   III the last write goes to address 0 and the camera resets.[^cam1]
2. **Run-dry job.** When few frames remain, the OM-5 hands out a placeholder job with frame id 0 and doesn't try to
   capture it. The E-M5 III's capture call has no such check and follows an empty pointer.[^cam1]
3. **Button release.** Letting go of the button sends an event the ported states didn't handle. The sequencer then prints
   its history, and in a fast series that takes long enough to lose frames.[^cam1]
4. **Stop handshake.** The two cameras tell the sensor to stop at different moments. The ending has to wait for the
   right replies.[^cam1][^fw2]
5. **Output frame.** The photo is developed from a separate frame that the sensor never fills. Until something merges the
   captured frames into it, the saved picture is white,[^cam1] most likely because nothing has written that frame.[^inf1]
6. **Display release.** The display waits, with no time-out, for a signal that only the sequencer can send.[^cam1]

| join point | OM-5 1.2 | E-M5 III 1.7 | what the port does |
|---|---|---|---|
| capture start | `0x602bbb77` writes no status words. The builder `0x602b9405` puts N into the request's frame counts | `0x602b0a5a` writes -1 through three request pointers (+40, +24 then +8, +44). The N-frame sequence becomes endless, and a zero +44 is a write to address 0 (NMI) | uses its own copy of the start without the writes. +44 points at a real word (native value ctx+964, from the StlUhs builder `0x602b4cea`) |
| run-dry job | the supplier (`0x602b9faf`) hands out a frame-id-0 job when three or fewer frames remain. The event-63 handler skips the capture call `0x602c82e1` for it (`0x602b995e`) | `0x602bc619` with id 0 reaches a null descriptor (NMI) | keeps the OM-5's id-0 check |
| button release | | an event with no handler in the state makes the dispatcher `0x602a0f90` print a history dump (`0x60227bb0`). In a fast series this stalls the frame refill and frames are lost | exec 17 and event 39 get the native no-op handler `0x602a14bb` in the Live ND states |
| stop handshake | stop message on entry to the End state, then waits for events 47 and 87 | native burst states send the stop message `0x602b98de` from their event-33 handler (reply event 47). The stop request word `0x6210f59a` stops in-flight frames from finishing | completes the handshake. The stop request word is not used as the end |
| output frame | the sensor doesn't fill the output frame. All N frames go through add (event 63, then 80) | — | reserves a separate output slot at capture start. All N frames go through add, then the merge fills that slot |
| display release | one "resume live view" handler releases when the Live ND flag (`0x620d0dbc`) is set | the display handler `0x6044605d` waits with no time-out for flag 4 on `0x60040e96`, set only through the sequencer's event-83 handler (`0x602b882f`). The native StlEnd handler `0x602b8305` releases only when continue_mode is 0 | the Live ND end state handles events 81, 82 and 83 |

*Join points traced on our E-M5 III, 12 November 2026.[^cam1][^fw2] Both address columns are stock code.*

## The audit of 6 November

Before the live traces we compared the end of the ported capture with the OM-5 by reading. The findings are numbered F1
to F5 in the order we found them, and two more wrong event numbers have no F number. The table describes the port as it stood on 6 November,
before the live traces.

Most of the wrong event numbers have one cause. The OM-5's events 79, 80 and 81 are 81, 82 and 83 in the E-M5 III. Some
calls had been renumbered and others hadn't.

| finding | port site | native target (OM-5 original) | what the audit found |
|---|---|---|---|
| **F1**, state 37 output builder | `0x607a133d` | `0x602b97bf` (`0x602c520b`) | wrong arguments. The native builder wants a yes/no value in register d1 and a pointer to the frame's record on the stack. The port passed a halfword and a null pointer |
| **F5**, completion callback event | `0x607a1989` | posts 81 (native `0x602b8806` posts 83) | wrong number, donor 81 is 83 here |
| reply to request 1537 | `0x607a1435` | native sends 1537 with reply 81 (`0x602b75fe`, `0x602b8784`) | asked for reply 79, which state 37 doesn't handle, so the reply was dropped |
| reply to request 1281 | `0x607a1896` | | asked for reply 80 |
| command 80 to a queue | `0x607a17fa` | queue `0x60040fe0` (`0x60041896`). The E-M5 III's own post there uses 53 (`0x602b28e5`) | open, whether the E-M5 III task reads 80 the same way |
| **F2**, buffer swap | `0x607a13ea` | `0x602b1e26` (`0x602bd249`) | differs. The native one doesn't exchange row flag bit 0 |
| **F3**, finish descriptor | `0x607a0bd8` | `0x602ba0a9` (`0x602c5ca6`) | differs. The native one sets mask `0x500` when ctx+2000 is clear. The OM-5 skips `0x400` when Live ND is on |
| **F4**, state 37 event 82 | `0x607a18d5`, `0x607a18dc` | `0x602a9cd0`, `0x602a5ef9` (`0x602b316f`, `0x602b31be`) | not equivalent. `0x602a9cd0` looks like the counterpart of `0x602b31be` |
| events 46, 56 and 66, finish, job_free, trampolines | finish `0x607a0bcc`, trampolines from `0x607a6c38` | | match the OM-5 instruction for instruction |

*Calls from our port to native helpers in the 6 November audit.[^fw1]*

The audit doesn't show whether F2, F3 and F4 cause a fault.

For F1, the native builder takes the record pointer and reads the value 6 bytes into the structure that the record's +60
field points to. It stores that value at +4 of its output. The OM-5 passes the same value directly, having read it on
entry to state 31 (`0x602b92a4` to `0x602b92c7`, in our port from `0x607a0842`). Our fix passes zero in d1 and the
record saved at `0x607b6000`, which gives the same result.[^fw1]

### What caused the early resets

F1 sits in state 37, at the end of capture. The trace on 12 November caught the reset in state 35, at capture
start.[^cam1] That rules out F1 for this reset. We don't know what caused each of the earlier ones.

## Native code that enters the port

These are the places where the E-M5 III's code enters ours.[^fw1]

- the hook that sends the sequencer into state 35
- eight hooks, W1 to W8, in the native code that prepares a shot
- the pointer words for the added states and their events
- the frame supplier and the template that names it
- the dry stand-ins for begin, add and finish

As audited on 6 November, the native capture ends in this order.[^fw1]

1. The last frame completes.
2. The supplier returns null.
3. The end flag is set.
4. Events 56 and 66 are sent.
5. Finish runs.

## State 37 waits

In the audited version, state 37 waited for events 47 and 87 (low mask `0x9000`) and then moved to state 19. State 19 in
turn waits for the high events 61, 81, 82 and 83.[^fw1] The later port also waits for 81, 82 and 83 in state 37, because
the display needs event 83 while that state is current.[^fw2]

Three native calls inside state 37 wait with no time-out: a kind-7 output, command 38, and the queue sends.[^fw1]

## Open questions

- What the `0x400` descriptor command (F3) does on the E-M5 III.
- Whether the E-M5 III task behind `0x60040fe0` reads command 80 as the OM-5's does.

## Address reference

Block0 addresses, base `0x60021020`. Rows marked port are addresses in our test firmware and are blank in stock 1.7. The
others are stock E-M5 III 1.7 addresses. The tables above carry their own.

| item | address | whose code |
|---|---|---|
| state and event pointer words | from `0x600d04c4` | port |
| supplier template, supplier | `0x607a0ad7`, `0x607a0c83` | port |
| saved frame record | `0x607b6000` | port |
| per-frame completion | `0x602b0ceb` | stock |
| end flag | `0x602b1041` | stock |
| kind-7 output wait | `0x602bc2c1` | stock |
| command 38 wait | `0x602bacb3` | stock |
| queue sends | `0x60227ce5` | stock |

*Join points into the port, and the native waits of state 37.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw4]: Read in the E-M1X firmware. See the Live ND port layers entry in the [camera comparison](../bodies/cameras.csv).
[^fw1]: Read in the firmware, 2026-11-06, in an audit of the ported end-of-capture states.
[^fw2]: Read in the firmware, 2026-11-12.
[^fw3]: Read in the firmware.
[^cam1]: Seen on our E-M5 III using test firmware, 2026-11-12. Our test firmware is based on the stock 1.7 software.
[^inf1]: Inferred from the camera traces, 2026-11-12, not tested directly.

## History

- 2026-12-29: we called the picture saved without a merge white noise. That it is an unwritten buffer is our inference, and
  the page now says so.
- 2026-12-29: this page gave F1, the null pointer in state 37, as the likely cause of the early resets. The live trace of
  12 November had already caught a reset with another cause, at capture start.
- 2026-12-29: it also said that the output frame is the job whose +6 field is 1. On the port that job is one of the N
  sensor frames, and the output frame belongs to a slot reserved at capture start.[^fw2] We haven't checked again what
  the field means on the OM-5.
- 2026-12-29: addresses in our port were listed as E-M5 III 1.7 addresses. They are now marked.

