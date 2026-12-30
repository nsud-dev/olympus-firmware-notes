# Live ND


<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

Live ND gives moving water or clouds the blur of a long exposure by averaging several shorter exposures into one photo,
with nothing on the lens.[^fw1][^man1] A real neutral density (ND) filter cuts the light reaching the sensor. Live ND
doesn't, so bright areas can still clip.[^man1] In the firmware it goes by `DIGITAL_ND`, `DigitalNd` and
`iseq_nd`.[^fw1]

The OM-5 has Live ND, and the E-M5 III doesn't, even though the two have [closely related image chips](../hardware/soc-overview.md) and probably [the same sensor](../hardware/sensor.md). Bringing it over was
this project's main goal, and the research closed with our port working on one E-M5 III.[^pol1] Nothing is released to
install, and we don't share test builds.

The two cameras use the shutter setting differently. On the OM-5 and OM-5 II it is the time the combined photo covers,
so at ND8 a displayed 1 s is eight 1/8 s exposures.[^fw1] In our port it is the time of each frame, so ND8 at 1/8 s
takes eight frames 125 ms apart and the photo covers about a second.[^cam9]

<a id="summary"></a>

## Status

One press in silent high-speed burst drive took 2, 4, 8 or 16 frames on our E-M5 III and merged them into one photo. The
port accepts S and M, but our notes don't record a merged shot in S. The whole port ran on test firmware based on the
stock 1.7 software. The main shots below all used the OM-5's [shooting states](#porting-the-om-5s-own-live-nd-states),
ported to the E-M5 III.

| ND | each frame | ISO | Noise Reduction | result |
|---|---|---|---|---|
| ND2, ND4, ND8, ND16 | 1/8 s | not noted | not in the port yet | one merged photo each[^cam2] |
| ND16 | 1/125 s | 200 | not in the port yet | a plain white photo at first, with half the frames lost[^cam2] |
| ND16 | 1/125 s, then 1/8 s | not noted | not in the port yet | with that fixed, four presses in a row merged, three at 1/125 s and one at 1/8 s[^cam2] |
| ND4 | 1/8 s | 200 for On, not noted for Off | Off, then On | both saved[^cam6] |
| ND16 | 1 s | 200 | On, then Off | both saved[^cam6] |
| ND16, lens cap on | 1 s | 3200 | Off | saved, with the hot pixels still in the merged photo[^cam6] |
| ND16 | 1 s | 3200 | On | the camera reset during the save, twice. A third try, with the live-view preview kept out of the photo memory, hung.[^cam6] |

*Live ND shots with the ported states on our E-M5 III. "Each frame" is the shutter setting.*

With LV Simulation on, live view showed the blur building up before the shot ([Live-view
preview](#live-view-preview)).[^cam2] We couldn't tell whether the dark frames reduced noise ([Noise
reduction](#noise-reduction)).[^cam6] We chose the ND level with a file on the card, and later on a hidden settings
page.[^cam1][^cam6] Live ND also had rows in the camera's own shooting menu, but those only stored their values.[^cam6]
The later test builds also restarted the camera once at every power-on ([why](#power-on-restart)).[^cam7]

We were satisfied with how the port worked and stopped here to document the camera's systems and study how much
of the design newer bodies share.[^pol1] A fix for the ISO 3200 reset, a version driven by the menu and one for silent
single drive were built and [never run](#never-run-on-the-camera).[^fw9]

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, OM-3, OM-1 II and OM-1. Not on most other cameras. [All cameras](../bodies/cameras.md).*

The OM-5 is the closest match to the E-M5 III, so it is the source of this port.

| camera | Live ND | notes |
|---|---|---|
| OM-5 | built in, ND2 to ND16 | the source of this port |
| OM-5 II | built in, ND2 to ND16 | a menu edit exposes ND32 and ND64, but the merge still stops at 16 frames ([ND32 and above](#nd32-and-above))[^fw10][^ext1] |
| E-M1 III, E-M1X | built in, up to ND32[^fw11] | the E-M1 III has the same engine and needs about twice the memory |
| OM-1 | built in, up to ND64[^fw11] | a newer engine. The method carries over, the engine programs don't. |
| OM-1 II | built in, up to ND128[^fw11] | has the newer engine too |
| OM-3 | built in, ND2 to ND64[^ext2] | its firmware shares the OM-1 II code that goes up to ND128, but OM System lists ND64 as the maximum[^fw11][^ext2] |
| E-M5 III | none in stock firmware, ND2 to ND16 in our port | this page |
| E-M5 II | none | its engine reads the same program format, so a port might be possible, but everything around it is different code |
| E-M5 (Mark I) | none | no engine of this kind, so very likely impossible |

*Live ND on related cameras.[^fw1][^fw4][^ext1][^ext2]*

## ND32 and above

On an OM-5 II, a menu edit can offer ND32 and ND64, but the camera's merge still stops at 16 frames. The frame table
holds at most 16 inputs, and the camera's code accepts a count from 1 to 16, although the engine program itself could
merge up to 32.[^fw8][^fw10][^ext1] A camera with OMKit's LIVEND module is different (see the end of this section).

The exposure does follow the new number. At ND64 the firmware asks for frames of 1/64 of the displayed time each.
Averaging keeps the merged photo at about the brightness of one source frame.[^fw1] So if the shot completes and merges
the first 16 frames, the brightness should look right for ND64, while the blur should span only about a quarter of the
displayed time, or half of it at ND32.[^inf7] We haven't checked whether an OM-5 II with only this menu edit completes such
a shot. OMKit reports that with its own merge switched off, the camera keeps the first 16 frames and fails to write shots
longer than 4 s at ND32 or 8 s at ND64.[^omk1]

**How to compare the blur.** On a tripod with steady subject motion, compare ND16 at a displayed 1/2 s with ND64 at a
displayed 2 s, at the same aperture and ISO. The predicted frame time is 1/32 s in both. Similar streaks would be
consistent with a 16-frame merge, and a 64-frame merge should give streaks about four times as long. Only a frame trace
shows the input count.[^inf7][^inf8]

A real ND32 would need about 1 GB to hold 32 full frames until the end, more than the E-M5 III's whole 20-slot photo
memory. The frames have to be merged while the shot is still running.[^inf6] There are two pieces of work on this, and
we have tested neither on a camera.

- [Beyond ND16](#beyond-nd16) is our own design for the E-M5 III, modelled and never built.[^inf6]
- [OMKit's LIVEND module](https://github.com/necrostaz/omkit/blob/main/docs/modules/livend/README.md) merges groups of
  frames during the shot on the OM-5 II. OMKit reports real ND32 and ND64 from it.[^omk1]

The bodies with native ND32 and above have a larger frame table or running accumulators, and about twice the
  memory.[^fw11]

## Terms

The “armed” entry describes the early tests with a request file. In later tests we chose the ND level on a
hidden settings page.[^cam1][^cam6]

| term | meaning |
|---|---|
| ND2, ND4 … ND16 | the strength of the effect, 1 to 4 stops. ND8 means 8 frames merged. |
| job 11, job 12 | image-engine programs from the OM-5. Job 11 merges the frames of a photo and job 12 builds the live-view preview. See [Image engine](../hardware/image-engine.md). |
| route 4, StlUhs | the burst capture path. Our first versions took their frames there. The final port enters the ported states from it. See [Shooting sequencer](../firmware/shooting-sequencer.md). |
| armed | our test builds' stand-in for the OM-5's Live ND switch. It means the user has asked for Live ND, by a request file on the card plus S or M mode. Unarmed, the shooting hooks are meant to fall through to the stock code. |
| Tv | shutter time |
| N | number of frames |

*Terms used on this page.*

## How Olympus does it (OM-5 1.2, our donor)

On the OM-5 1.2 the shutter time you set is the time the combined photo covers. The firmware divides it by the number of
frames to get each frame's exposure, and the [image engine](../hardware/image-engine.md) averages the
frames.[^fw1][^man1] The OM-5 II manual lists the fastest settings as 1/30 s at ND2, 1/15 s at ND4, 1/8 s at ND8 and
1/4 s at ND16,[^man1] which fits a shortest frame of about 1/60 s.[^inf9]

Three dedicated steps in the camera's shooting sequence run the shot. The first captures the frames, the second takes
dark frames for noise reduction, and the third finishes the photo. The averaging is done by a small program for the
image engine, which the camera loads when it needs it. The live view preview works the same way, with a second engine
program.

- Live ND on is prop 7745, the ND number is prop 7761 and LV Simulation is prop 7777. Prop 7761 values 1 to 5 are ND2 to
  ND32 in the menu text, but the OM-5 offers only ND2 to ND16.[^fw1]
- The still-photo path takes up to 16 frames. Image-engine job 11 averages them, using a clipping value calculated from
  the white balance (WBClip).[^fw1]
- ND codes 1 to 4 are ND2 to ND16. The light table caps at 16.[^fw1]
- The firmware also converts the per-frame time back to the displayed time by multiplying it by the frame count.[^fw1]
- `frame_max` (30 × digital time) is used only by the live-view preview. That is job 12, in the module `iseq_ndlv`, with
  start, add and roll steps.[^fw1]
- Three shooting states run the shot, 31 DigitalNd, 32 DarkRdy and 33 End. They are entered when `continue_mode` is 4
  and the Live ND flag at ctx+2196 is set.[^fw1]
- DigitalNd sends its own type-7 sensor request, with kind `0x400`, flag 1 and fps 0. This lets frames be slower than
  1/15 s.[^fw1]
- The combined photo can cover at most 64 s, so each frame can last at most 64 s divided by the number of frames.[^fw1]
- The OM-5 and OM-5 II merges stop at 16 frames, although the engine's merge job can take up to 32 inputs. Their ND32,
  ND64 and ND128 strings are shared menu text.[^fw1]
- The OM-1 and OM-1 II have native ND64 and ND128 with the same `iseq_nd` design. Their levels go to 6 and 7, the light
  table to 64 and 128, and six `9BIT_BAYER` accumulators accumulate rather than hold frames. Their image-engine jobs
  can't be reused, but the logic can.[^fw1]
- The E-M1 III has the same engine and a 32-frame table.[^fw1]

## What the E-M5 III already has

The E-M5 III already contains some of the OM-5's Live ND settings, compiled in but switched off. It does not have the
three shooting steps or the two engine programs. So the port brings those over.

- The OM-5 plumbing is compiled in but switched off. Take-parameters +119 and +120 are zero, the functions are identity
  stubs, and AE ids 299 to 302 exist.[^fw1]
- The image-engine jobs and the DigitalNd states are absent.[^fw1]
- The E-M5 III image engine runs the OM-5's job 11 and job 12 unchanged, and both gave correct results in our
  tests.[^cam1][^cam2]

## How our version works

The two engine programs come from the OM-5. The three shooting steps are rebuilt for the E-M5 III and call its own
functions wherever the OM-5 calls its own.

- **Trigger.** In the file-based tests, a silent single shot (drive 30) read the ND level from the card and armed
  Live ND. Only that drive could read the request file or write logs. A separate press in silent high-speed burst
  drive in S or M took the frames for the photo. The burst wrote no logs.[^fw3][^cam1] Later the hidden settings page
  armed it, with no silent single first.[^cam4]
- **Shooting states.** Our port of the OM-5's three Live ND states, E-M5 III states 35 to 37, captures N frames and ends
  the shot, as on the OM-5.[^cam2]
- **Long frames.** The Live ND capture path sends a sensor request with kind `0x400` and fps 0, so each frame lasts as
  long as the shutter setting. The request goes out only from the Live ND shot's own request builders.[^cam1][^cam9]
- **Merge.** The frames are kept as they arrive. At the end, OM-5 job 11 averages them into a separate output frame,
  which the camera develops and saves as the photo.[^cam2]
- **Record check.** Our port also patches the stock image-engine worker, the task that starts engine jobs. The patch,
  which we call the bridge, checks each job 11 record and stops the worker if it refuses one, and the camera then hangs
  the next time it needs the engine.[^cam1] The check is ours. Stock 1.7 has no code at its address.[^fw12] [Safe
  submission](../hardware/image-engine.md#safe-submission) lists its rules.
- **Memory.** The main image pool has 20 slots in two blocks. Ids up to 8 are in the first block and ids 9 to 20 in the
  second, so a slot address must come from the pool, never from a stride. ND16 holds 16 source frames there, and the
  incoming frames and the merged photo need room too, which is why the port stops at ND16. Its own code also refuses
  more than 16 inputs. An early ND16 test merged into one of its input frames. The later port uses a separate output
  frame.[^cam1][^cam2]
- **Live view.** The OM-5's job-12 preview, described in [Live-view preview](#live-view-preview). The merge and the
  preview share the image engine, so our port waits for a running preview job before it merges.[^cam6] Before we
  added that wait, some shots skipped the merge and saved a white photo, or a dark frame with Noise Reduction on.[^cam6]

## What we measured on the camera

Averaging keeps the exposure, and only the motion blur builds up. The brightness and file sizes below come from one
scene each.

- In the ND2 and ND4 test photos at 1/8 s, a moving foot shows in two and about four overlapping positions. At ND8 it is
  about eight, and at ND16 it is smeared over many.[^cam2]
- A burst without the sensor request change runs at 60 fps (16.6 to 16.7 ms) at every shutter time we set, so frames
  clamp to about 1/60 s. With the request, frames follow the set time, 125.0 ms apart at 1/8 s.[^cam1]
- A merged ND8 (8 × 1/8 s) at ISO 200 on a tripod has the same brightness as a single 1/8 s shot, within
  0.03 EV.[^cam9]
- In early tests job 11 took 32.5 ms for 2 inputs, about 87 ms for 8 and 142.5 ms for 16.[^cam1] With the ported states
  we logged 76 ms for 8 inputs and 142 ms for 16.[^cam2]
- In an early test, before the ported states, the merged JPEG got smaller as N rose. It was 3.96 MB at ND2, 3.23 MB at
  ND4 and 2.64 MB at ND8.[^cam1] Less noise or more blur could each do that.[^inf1]
- The single frames can be tried without any firmware change. For a photo that covers T seconds in N frames, set the
  shutter to T/N in M mode. The OM-5's shutter step tables are byte-identical
  in the E-M5 III.[^fw1]

## Porting the OM-5's own Live ND states

In our first versions we merged the frames ourselves after a native burst. The OM-5 instead runs three dedicated
shooting states, DigitalNd, DarkRdy and End. They capture exactly N frames, hand each to the merge engine and finish the
shot. We ported those states as E-M5 III states 35 to 37.

The light frames are taken in DigitalNd. When a dark pass is due, DarkRdy prepares it and DigitalNd runs again with the
dark flag set, so the dark frames come in the same way. End then hands over to the native end states.[^cam6]

```mermaid
flowchart LR
  RDY["StlRdy2"] --> ND["DigitalNd (35)"]
  ND --> Q{"dark pass due?"}
  Q -- "yes" --> DK["DarkRdy (36)"]
  DK --> ND
  Q -- "no" --> EN["End (37)"]
  EN --> E1["StlEnd1"]
  classDef focus stroke-width:3px
  class ND,DK,EN focus
```
*The Live ND shooting states, our ported ones in bold. StlRdy2 and StlEnd1 are the stock states before and after them.*

A dark pass is due when the shot was not aborted, the noise reduction flag is 1 and the dark flag is still 0.[^fw5]

### How it was solved

At first the camera either never ended the capture or reset itself about a second later. No log in memory survived the
reset. Tracing every run live over the camera's own [Wi-Fi debug shell](wifi-debug-shell.md) replaced that
guessing.[^cam2] Each traced run showed one place where an E-M5 III function behaves differently from the OM-5 function it stands in for.

- **Capture start.** The E-M5 III's start function writes -1 through three request pointers. That turns the N-frame
  sequence into an endless burst. A zero pointer there is a write to address 0, which was the reset. The port uses its
  own copy of the start without those writes.[^cam2]
- **Run-dry frame.** Near the end the OM-5 hands out a placeholder job with frame id 0 and skips the capture call for
  it. The port has to keep that check.[^cam2]
- **Display at the end.** The display task's "resume live view" handler waits, with no timeout, for a flag that only the
  sequencer's event 83 sets. The Live ND end state must handle events 81, 82 and 83.[^cam2]
- **Output frame.** The OM-5 merges all N frames into a separate output frame that the sensor never fills.[^fw5] Without the
  merge, the saved photo is most likely an unwritten buffer.[^inf1]
- **Button release.** An event with no handler in the current state makes the dispatcher print a history dump. At fast
  shutter speeds the dump stalls the frame refill and loses frames, which gave the white photo at 1/125 s. The release
  events need no-op handlers.[^cam2]

The general lesson is to compare each E-M5 III function that ported code calls with the OM-5 function it replaces, not
just the arguments.

The [join points found on the camera](../firmware/live-nd-port-layers.md#join-points-found-on-the-camera)
compare the two bodies at each step, including the display release and the choice of output frame.
[Live ND port layers](../firmware/live-nd-port-layers.md) gives the addresses for the ported and native code.

## Live-view preview

With LV Simulation on, the OM-5's live view shows the blur before you shoot. It keeps a ring of recent
live-view frames. On every new frame it averages the last `frame_max` of them with image-engine job 12. `frame_max` is
30 per second of the digital exposure time, up to 240. The switch is made per frame inside the live-view module, not by
the shooting states.[^fw5]

The preview needs job 12 and also its setter, which fills the image engine's parameter window.[^fw1]

### What we built

The E-M5 III has none of that code, so we added it step by step.

| step | what it proved | result |
|---|---|---|
| plumbing | `frame_max` and the digital time from the E-M5 III's own AE match the OM-5's rule | passed[^cam2] |
| memory peeks | the live-view raw frame on the E-M5 III is 1456 × 1088 pixels, in rows of 1664 bytes[^fix9] | passed[^cam2] |
| job 12 on stored frames | job 12 runs on E-M5 III frames. Its reset, add, slide and average steps give correct results. | passed[^cam2] |
| job 12 on live view | the per-frame hook works. Job records carry the CPU they run on, so jobs from the live-view task (CPU 2)[^fix9] must be counted separately. | first live preview, 8 frames[^cam2] |
| full window | the window follows the dial up to 240 frames, kept in up to 14 borrowed main frames. Live view runs at 30 fps with LV Simulation on, as on the OM-5. | passed[^cam2] |
| hand-back | borrowed frames go back before a photo. Menu and playback don't pass that point. | passed[^cam3] |
| restarts | the blur restarts when the shutter speed changes. The first frames after a photo are skipped. | passed[^cam4] |
| shake restart | the blur restarts when the camera moves, judged from the stabiliser's gyro readings as on the OM-5 | felt right in a first test, never tuned further[^cam4] |

*The preview port step by step, with the camera result of each step.*

In the preview test the camera returned the borrowed frames before the photo and resumed the preview
afterwards.[^cam3] The light lines that showed for a moment after a photo are gone.[^cam4] The
[ISO 3200 test](#noise-reduction) raised a separate question about how early the dark pass needs those
frames.[^inf5]

### Restarting the blur when the camera moves

If you move the camera, the averaged preview smears the old view into the new one. So the OM-5 throws the average away
and starts again. It decides from the stabiliser's gyro, not from the picture.[^fw2]

1. With each live-view frame, the stabiliser reports how far the camera turned.
2. The firmware converts that into live-view pixels, one number across and one up and down.
3. The OM-5 compares each number against a limit and restarts when either is over it.

The limit grows with the exposure time. It is normal up to 16 s, twice as large from 16 s and four times as large from
32 s, because with a long exposure a little movement is expected anyway. After a restart, the OM-5 keeps restarting for
500 ms, so the blur doesn't build up again while the camera is still settling.[^fw2]

The E-M5 III's stabiliser sends the same report once per live-view frame. Its firmware has the same conversion routines
but never applies them in live view. We call those native routines on each report and use the OM-5's rule.[^cam4]

| camera | gyro reading |
|---|---:|
| on a table | 0 |
| held still in the hand | about 13 |
| picked up | about 250 |
| panned | about 360 |

*Gyro readings on our E-M5 III, the larger of the two numbers per frame. Rough values.[^cam4]*

With a limit of 40, the preview kept building up when held still and restarted on a real move. That felt right in a
first test.[^cam4]

Our first try compared the pictures instead, using a sample of pixels from frame to frame. It reacted only to a big,
sudden move. A hand waved in front of the lens set it off while the gyro didn't change.[^cam4] A picture test can't tell
a moving subject from a moving camera. A moving subject, such as water or clouds, is exactly what Live ND is for, so the
gyro is the right input.

The limit, the exposure-time scaling and the hold time are copied or guessed values. They were never tuned for other
lenses, slow pans or long exposures.[^inf1]

See also: [Stabiliser](../hardware/stabiliser.md), which describes the gyro reports.

### Focusing

The preview survives repeated autofocus.[^cam5] Two problems had to be fixed for that.

- A logger we had added for camera requests wrote over the preview's settings words. After about ten autofocus presses
  the preview stopped for good. Turning the logger off fixed it.[^cam5]
- Each autofocus press asks the sensor for mode 9 at 120 fps and then for mode 0. Frames from those mode changes drew
  white lines over the preview with continuous AF (C-AF). The preview now skips frames by the requested sensor mode, and the
  lines are gone.[^cam5]

### Memory for the preview

The OM-5 keeps a dedicated ring of frame buffers for the preview. Like all its buffer pools, that ring is built at every
power-on and simply sits unused when the preview is off. There is no switch to a different memory layout.[^inf2]

On the E-M5 III our preview borrows main frames while it runs. That keeps changes out of start-up, where a
fault could stop the camera before the main program's card updater runs.[^inf2] The [boot-area
loader](../firmware/recovery.md#the-boot-area-loader) has a separate updater that can still run in some
cases.[^fix10] A dedicated preview pool would be created when the preview starts and removed when it ends.[^inf2]

## Noise reduction

On the OM-5, the dark pass is the camera's normal dark-frame noise reduction. After the light frames, it takes dark
frames. The image side builds the same job-11 record from them and stores the result as the dark frame for the normal
subtraction.[^fw5]

On the E-M5 III, the stock noise reduction decision says no for any sequential drive, before it reads the setting. The
port clears that for Live ND shots.[^fw6] The dark pass also has to send the single-shot request, as the OM-5 does, and
its finish request has to carry the OM-5's dark-pass values.[^fw6]

With Noise Reduction on, our port merges the light frames, then the same number of dark frames (exposures with no
light, which record only the sensor's own noise), and the camera saves a normal photo. This worked at ND4 with 1/8 s
frames and at ND16 with 1 s frames, both at ISO 200.[^cam6] We couldn't tell whether the subtraction reduced noise.
Even the plain 1 s shots had no hot pixels to remove.[^cam6]

At ISO 3200 and ND16 with 1 s frames, the camera saved the photo with Noise Reduction off. With it on, the
camera reset during the save after the dark pass.[^cam6] The trace showed buffer warnings. When the preview
borrowed no frames those warnings disappeared, but that run later hung.[^cam6] We suspect the preview still
held frames the dark pass needed.[^inf5] The work stopped before we ran [a fix](#never-run-on-the-camera).

## Menu

In our port Live ND has rows in the E-M5 III's own shooting menu, and the values survive power-off.[^cam6] They only
stored the settings. The hidden settings page still controlled the shot.[^cam6]

The screenshots show the stock OM-5 II 1.1 menu in an emulator. There the path is Shooting Menu 2, then 1. Computational
Modes, then Live ND Shooting. That row is greyed in P and enabled in S and M. Its page has Live ND
Shooting Off or On, ND Number and LV Simulation. ND Number lists ND2 to ND16 and wraps.[^emu1]

<p class="shots">
<a href="../images/live-nd-menu-row.webp"><img src="../images/live-nd-menu-row.webp" alt="The Live ND Shooting row in Shooting Menu 2" width="360"></a>
<a href="../images/live-nd-page.webp"><img src="../images/live-nd-page.webp" alt="The Live ND Shooting page" width="360"></a>
<a href="../images/live-nd-nd-picker.webp"><img src="../images/live-nd-nd-picker.webp" alt="Picking the ND number" width="360"></a>
</p>

*Left, the Live ND Shooting row in the shooting menu, with its help text. Middle, the Live ND page with the on switch, the ND number and LV Simulation. Right, picking the ND number. OM-5 II 1.1, emulator screenshots.*

## Never run on the camera

Four changes to the port were built and never run.[^fw9] [Beyond ND16](#beyond-nd16), below them, is a design we never
built.

- **Noise Reduction at ISO 3200.** The preview hands its borrowed frames back at the start of every shot, before the
  camera sets aside memory for the dark frames. It is meant to stop the [reset during the save](#noise-reduction).
- **Control from the shooting menu.** The rows in the shooting menu arm Live ND and set the ND level, in step with the
  hidden settings page.
- **Silent single drive.** One press in silent single takes the Live ND photo. An earlier version once did what looked
  like a Live ND shot in that drive, and the camera then reset ([Open questions](#open-questions)).[^cam4]
- **Saved tuning values.** The preview's tuning values are kept through power-off.

### Beyond ND16

This is our desk design for a real ND32 and ND64 ([why a menu change isn't enough](#nd32-and-above)). We modelled it
and never built it.[^inf6] It merges the frames in groups of 8 while the shot is still running, which is the OM-1's
accumulate-as-you-go idea built from the OM-5's own merge job.

**The idea has since been used.** An OMKit contributor took up merging groups during the shot and built
[LIVEND](https://github.com/necrostaz/omkit/blob/main/docs/modules/livend/README.md), a module that adds ND32 and ND64
to the OM-5 II. OMKit reports test shots that kept all 32 and all 64 frames.[^omk1]

Here is how the E-M5 III design would work.[^inf6]

1. Every 8 frames, job 11 averages them into the first frame of the group. The other 7 slots go back to the pool.
2. When two group results of the same weight exist, a 2-input job 11 averages them into one. This works like a binary
   counter, so only a few results are held at once.
3. ND32, ND64 and ND128 are 4, 8 and 16 groups, so exactly one result is left at the end. It sits in the first frame,
   where the camera's own finish expects the photo.

A simulation with the merge rule measured on our camera, and the job times measured there, gave these results.[^inf6]

- Every merge is a plain average of 8 or 2 inputs, so there is no bias. The extra rounding adds about 0.35 LSB of
  noise in the 12-bit raw, against 0.29 LSB for a single merge of all frames. Midtones carry 2-4 LSB of noise after
  averaging, so it doesn't show there.
- With groups of 8, no frame is lost at any shutter speed for ND32, ND64 and ND128. At most 19 of the 20 pool slots are
  in use.
- Groups of 4 overload the image engine at 1/60 s. Groups of 16 hold too many frames and lose some at 1/30 s and
  faster.
- At 1/60 s the engine is 84-88 % busy, so the margin is thin. The design therefore asks for 1/30 s or slower at ND64
  and ND128, where the engine is about 44 % busy.
- The photo is ready about 150-215 ms after the last frame.

The main unknown on the E-M5 III is whether job 11 can run while the burst is still capturing. Our port always merged
after the capture. The OM-1 merges during capture on newer hardware, and OMKit describes LIVEND doing so on the
OM-5 II.[^omk1]

Five camera steps would prove it, each a card mod with a log.[^inf8]

1. A log-only probe on a normal ND16 shot. It runs one small merge while frames are still arriving, and records the
   merge times, the frame period and the free memory slots. This is the go or no-go step.
2. ND32 at 1/8 s or slower, with every merge logged.
3. ND32 at any shutter speed, and ND64 at 1/30 s or slower.
4. A tripod check on moving water. ND16 at 1/2 s and ND64 at 2 s use the same frame length, so a real ND64 shows four
   times the streak length and less noise.
5. Noise reduction and the live-view preview with the new levels.

If the first step shows that the engine can't merge during capture, the fallback is two bursts of 16 merged at the
end, with a short gap in the motion between them.


## With High Res Shot

No OM body combines Live ND with High Res Shot. The OM-5 II, OM-1, OM-1 II and OM-3 manuals all list them as mutually
exclusive, both ways round.[^hr-man] The firmware keeps them apart in five places, and each one picks exactly one mode
per shot.[^hr-fw]

1. **Settings.** A resolver walks a fixed priority list and reports the first active setting as the one that blocks
   the others. High Res Shot comes first and Live ND later, then Live GND.
2. **Shot kind.** One function returns a single kind per shot, High Res 8, Live ND 11 and Live GND 37. It tests High
   Res before Live ND.
3. **Sequence part.** The C++ shooting layer picks one sequence part per shot, hand-held High Res or Live ND
   (DigitalNDFilter), and Live ND only when High Res is off ([C++ shooting layer](../firmware/cpp-shooting-layer.md)).
4. **Sequencer route.** The function that picks the shooting state sends Live ND to its own state and tripod High
   Res to its burst. The
   OM-1 II adds one branch for DigitalGnd.
5. **Memory layout.** One layout is picked per shot. High Res forces its own, while the free-shots count tests Live ND
   first, so with both on the two would disagree. The code assumes the pair never happens.[^hr-inf]

Nothing in the hardware forbids a combination. Live ND's merge outputs the same packed 12-bit raw frame a capture does,
and tripod High Res's compose (image-engine job 9, see [Still develop](../firmware/still-develop.md)) takes 8 such
frames. The two use different job slots, and both shoot Silent Single with the electronic shutter.[^hr-fw] On an OM-5
II, a combination could go this far.[^hr-inf]

- **Tripod High Res with ND2 to ND8.** Possible in principle, but a large piece of work. Tripod High Res holds its 8
  frames in the first of the main photo memory's two blocks, leaving about 11 slots, room for up to 8 ND frames per
  position. A 16-frame merge takes about 143 ms on our camera,[^hr-cam] so 8 merges add about a second. Moving subjects
  would blend across the 8 positions, because job 9 only matches black level and brightness and has no motion handling.
  The main unknown is whether the stabiliser steps the sensor on its own clock during the burst, which would put extra
  frames out of step.
- **Tripod High Res with ND16.** The same, with the 16 frames merged in two batches of 8.
- **Hand-held High Res with Live ND.** No. Each blurred sub-frame gives the alignment nothing sharp to lock onto, and
  hand-held High Res already uses the spare memory.
- **High Res with Live GND.** The OM-1 II's Live GND runs on its newer image engine. The OM-5 II has the Live GND
  settings but no engine behind them, so a graduated filter would have to be designed first
  ([Live GND](live-gnd.md)).

## Paths we tried and dropped (don't repeat)

Two early ideas turned out to be wrong. They are listed here so that nobody repeats them.

- An earlier port based on the E-M1 III's Live ND was replaced by the OM-5 version. The OM-5's buffer layout fits the
  E-M5 III's memory of about 1 GB. The E-M1 III's needs about 2 GB.[^inf1]
- Capping the burst frame rate to get longer frames was the wrong model. The OM-5 never caps the frame rate. It asks
  the sensor for longer frames, with kind `0x400` and fps 0.[^fw1] The same request gave us long frames on the
  E-M5 III.[^cam1]

## On the E-M5 II and E-M5 (Mark I)

The two older E-M5 bodies have no Live ND. Whether a port could reach them depends first on whether their image engine
can run the OM-5's merge programs.

- **E-M5 II 4.1.** It has no Live ND code.[^fw4] Its image engine runs the same 320-bit program format. The stub and the
  memcpy job are byte-identical to the E-M5 III's, so the OM-5 jobs 11 and 12 might load.[^fw4] But the job setters,
  frame pools, sensor modes and capture path are different code on a different chip, with 21% of register constants
  shared.[^fw4] A port would be a new project with the PEN-F as the code reference, starting with one OM-5 job run on
  an E-M5 II.[^inf3]
- **E-M5 (Mark I) 2.3.** There are no programs of this format anywhere in the firmware, so there is no engine to run the
  merge.[^fw4] A port is very likely impossible.[^inf3]

See also: [Older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Power-on restart

This was a fault of our test builds, not of Live ND. The later ones restarted the camera once at every power-on. One of
our memory sections ended exactly where another processor core's start-up code is staged. The restart was gone in a
later combined test build that had the section end back at its stock value and the settings page that used the extra
space switched off.[^cam7] It had other changes too, so the section end is the most likely cause, not a proven
one.[^inf4]

At every start, stock firmware stages a 6 KB block of code for the other two cores, and the restart paths copy it
again. Our builds had raised the end of section 10 so that it ended on the first byte of that block. The two did not
overlap, but there was no margin.[^fw7] The exact mechanism is not known.[^inf4] The strongest candidate is the boot
loader's access monitor. Until the section is ready, it watches a window that ends at the section end. Its end address
is inclusive, and it folds uncached addresses onto cached ones, so the raised window covered the first word of the
block. Cores 1 and 2 are started before the loader. Core 2 copies the block at once. Core 1 copies it only after
clearing about 4.7 MB, so its read can fall inside the armed window.[^fw7] Whether the monitor sees core 1 is
unproven.[^inf4] The emulator never reproduced the restart, because it doesn't model the start order of the
cores.[^emu2]

The lesson is a rule for every build. Never end a section or our region flush against memory another core uses. Leave a
gap of at least one cache line, and better a full 4 KB page.[^pol2] A cache line is 16 bytes on the MN103 cores and 32
bytes on the ARM Cortex-A9 cores. The margin proven on the camera is 12 KB, between the end of section 10 and the block
on other test firmware.[^cam7] Our pre-flash check fails a build with less than 32 bytes of margin and warns under 4
KB.[^fw7]

See also: [Gotchas](../reference/gotchas.md) and [Caches](../hardware/caches.md).

## Open questions

- **Single-drive trigger.** In single drive, the stream was cut after 1 frame, and the cause was not found.[^cam1] The
  trigger stayed the silent high-speed burst. In a later ND8 test the second silent single shot looked like Live ND.
  Live view returned, then the camera reset.[^cam4]
- **Shake restart.** The limit, scaling and hold time still need tuning for other lenses and focal lengths, slow pans and
  long exposures.[^cam4]
- **Noise reduction.** The ND16 merge at ISO 200 with Noise Reduction on has lifted shadows,[^cam6] perhaps because the
  dark frame is applied with a black-level offset.[^inf5]
- **Sharpness.** The Live ND photos in the first noise reduction tests were softer than the plain shots taken after
  them.[^cam6] The lens may not have been refocused, and we didn't repeat the test with focus fixed.[^inf5]
- **Power-on restart.** Whether the access monitor sees core 1's read is unproven.[^inf4]

## Further reading

- [Feature ports](../guides/port-anatomy.md) walks through this port step by step.
- [Image engine](../hardware/image-engine.md) explains the engine programs that do the merging.
- [Wi-Fi debug shell](wifi-debug-shell.md) is how we watched the camera during tests.

## Address reference

E-M5 III 1.7 addresses unless a body is named. Functions are block0 addresses (base `0x60021020`).

| item | address |
|---|---|
| Live ND light table (OM-5) | `0xa26f0644` |
| ND step selector (OM-5 II) | `0x6023c850` |
| ND step selector (OM-5 1.2) | `0x60239afb` |
| ND step selector in our E-M5 III port | about `0x607a9d4f` |
| shutter step tables, byte-identical in OM-5 and E-M5 III | `0x604d32ae`, `0x604d3328`, `0x604d337a` |
| OM-5 per-frame preview | `0x6035d032` |
| OM-5 job-12 parameter setter | `0x6032a739` |
| OM-5 shake judge | `0x6059d3d8` |
| High Res and Live ND: settings blocker resolver (OM-5 II) | `0x602d88e9` |
| shot-kind function (OM-5 II, OM-1 II) | `0x602de9c2`, `0x603f4a6f` |
| take-state chooser (OM-5 II, OM-1 II) | `0x602be491`, `0x603d3316` |
| still layout selector, free-shots function (OM-5 II) | `0x602bc06a`, `0x602bc5e0` |

*Live ND code and tables on the OM-5, OM-5 II and OM-1 II, and the twins we use.*

| item | address |
|---|---|
| main image pool, first block (ids up to 8) | `0xb0000000` |
| main image pool, second block (ids 9 to 20) | `0xc4000000` |
| image-engine parameter window | `0x9d000000` |
| E-M5 III capture start (writes -1 through the request pointers) | `0x602b0a5a` |
| event dispatcher | `0x602a0f90` |
| history dump called on an unhandled event | `0x60227bb0` |
| native no-op handler | `0x602a14bb` |
| live-view frame routine, preview hook point | `0x6034931b` |
| stabiliser reply completion | `0x601146f2` |
| stabiliser unit converters | `0x60129190`, `0x601291bc` |
| noise reduction decision | `0x602bb83e` |

*E-M5 III functions, tables and memory used by the port.*

| item | address |
|---|---|
| section-10 end word | `0x60045e24` |
| section-10 end, stock | `0x61478000` |
| section-10 end, raised in the test builds | `0x61483000` |
| section-10 end with the proven 12 KB margin | `0x61480000` |
| code block for the other two cores, staged at start | `0xa1483000` |
| flash source of that block | `0x41be2000` |

*Memory behind the power-on restart.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware.
[^cam1]: Seen on our E-M5 III using test firmware. Our test firmware is based on the stock 1.7 software.
[^inf1]: Inferred, not tested directly.
[^cam2]: Seen on our E-M5 III using test firmware, 2026-11-12, traced live over the Wi-Fi debug shell. Our test firmware is based on the stock 1.7 software.
[^cam3]: Seen on our E-M5 III using test firmware. The hand-back fix was confirmed on 2026-11-15. Our test firmware is based on the stock 1.7 software.
[^cam4]: Seen on our E-M5 III using test firmware, 2026-11-17. Our test firmware is based on the stock 1.7 software.
[^cam5]: Seen on our E-M5 III using test firmware, 2026-11-18. Our test firmware is based on the stock 1.7 software.
[^cam6]: Seen on our E-M5 III using test firmware, 2026-11-19. Our test firmware is based on the stock 1.7 software.
[^cam7]: Seen on our E-M5 III using test firmware, 2026-11-22. Our test firmware is based on the stock 1.7 software.
[^ext1]: The menu entries were reported by another project from its owner's OM-5 II, not our camera, on 2026-11-15. Its guide says finished 32- and 64-frame exposures haven't been seen on a camera. The matching addresses were read in the firmware by this project, 2026-11-18.
[^ext2]: [OM System's OM-3 page](https://explore.omsystem.com/us/en/cameras/om-3), Live ND feature text and specifications, read 2026-12-29. It lists six levels from ND2 to ND64. We haven't checked the menu on an OM-3.
[^fw2]: Read in the OM-5 1.2 firmware, 2026-11-17.
[^fw3]: Read in the firmware, 2026-11-05.
[^fw4]: Read in the E-M5 II 4.1 and E-M5 2.3 firmware, 2026-11-21.
[^fw5]: Read in the OM-5 1.2 firmware, 2026-11-12.
[^fw6]: Read in the firmware, 2026-11-18 and 2026-11-19.
[^fw7]: Read in the firmware, 2026-11-22.
[^fw8]: Read in the firmware, 2026-11-18.
[^fw10]: Read in the OM-5 II 1.1 firmware, 2026-12-11.
[^fw11]: Read in the firmware of those bodies, 2026-12-11.
[^fix10]: Corrected from the E-M5 III [recovery findings](../firmware/recovery.md#the-boot-area-loader) of 2026-11-23.
[^fix9]: Corrected 2026-11-30. The older reading is in [History](#history).
[^fw9]: Built in test firmware and never run on the camera. The noise reduction fix and the menu-driven version date from 2026-11-19, the silent single version from 2026-11-20. Our test firmware is based on the stock 1.7 software.
[^inf2]: Read in the firmware, with the design choice inferred, 2026-11-15.
[^inf3]: Inferred from the firmware facts, 2026-11-21.
[^inf4]: Inferred from the firmware, 2026-11-22, not tested.
[^inf5]: Inferred from the test photos and traces, 2026-11-19, not tested on the camera.
[^emu1]: Seen in an emulator running the OM-5 II 1.1 firmware, 2026-11-05.
[^emu2]: Seen in an emulator, 2026-11-22.
[^inf6]: Inferred from a desk design and simulation, 2026-12-03, not built or tested on the camera.
[^inf8]: Proposed 2026-12-11, not built.
[^inf7]: Inferred from the firmware, 2026-12-11. Brightness assumes the merge divides by the frames it holds, as our port's merge does. Not tested on a camera.
[^man1]: OM-5 II instruction manual, Live ND Shooting section (fastest shutter speed per ND number), read 2026-12-13.
[^inf9]: Inferred from the manual's fastest speeds, 2026-12-13, not measured.
[^cam9]: Seen on our E-M5 III using test firmware, 2026-11-05, frame times in the shot log and brightness from the photos. Before the shooting states were ported. Our test firmware is based on the stock 1.7 software.
[^fw12]: Read in the stock E-M5 III 1.7 firmware, 2026-12-23. The address holds no code there.
[^hr-fw]: Read in the OM-5 II 1.1 and OM-1 II 1.3 firmware, 2026-12-07.
[^hr-man]: OM-5 II, OM-1, OM-1 II and OM-3 instruction manuals, High Res Shot and Live ND sections, read 2026-12-07.
[^hr-cam]: Measured on our E-M5 III using test firmware based on the stock 1.7 software, 2026-11-12.
[^hr-inf]: Inferred from the firmware, 2026-12-07. Nothing built or run.
[^pol1]: Project decision, 2026-11-24.
[^pol2]: Project rule, 2026-11-22, after the power-on restart was found.
[^omk1]: Reported by the OMKit project in its [LIVEND notes](https://github.com/necrostaz/omkit/blob/main/docs/modules/livend/README.md), OM-5 II 1.1, 2026-12-15, read 2026-12-24, and again on 2026-12-29 for its merge-off setting, in a copy from 21 December. We haven't tested it. That it started from this design comes from our own contact with the contributor, 2026-12-16.

## History

- 2026-12-29: we called the image chip and sensor identical. The firmware alone can't establish that.

- 2026-12-29: the white photo was recorded on the camera. An unwritten buffer is our explanation for it.

- 2026-12-29: we listed the OM-3 with up to ND128, from its firmware. OM System offers it with ND2 to ND64.[^ext2]
- 2026-12-29: we said it was unchecked whether an OM-5 II finishes a menu-only ND32 or ND64 shot. We still haven't checked, but
  OMKit has reported limits for a similar setting. The page now gives them as OMKit's result.
- 2026-12-23: we gave the raised section end as the settled cause of the power-on restart. The test firmware without the
  restart also had our settings page switched off, and other changes, so the section end is only the most likely cause.
- 2026-12-23: we wrote that without Live ND asked for, the camera behaved exactly as stock. The hooks were meant to do
  that, but the test builds also restarted once at every power-on.
- 2026-12-23: we wrote that the E-M5 III only ran job 12 to completion. Its results were checked and correct on
  2026-11-12.
- 2026-11-30: the live-view raw frame was read as 2912 × 544 pixels in rows of 3328 bytes. Job 12 works only with the
  OM-5 numbers 1456 × 1088, so each 3328-byte row is two 1664-byte sensor rows. The live-view task was called CPU 1.
  It is the movie-recorder task on CPU 2. The conclusion that live-view jobs are not counted as CPU 0 jobs still holds.
- 2026-11-05: giving the long-frame sensor request to every caller while Live ND was armed hung the camera at the
  arming single shot. Since then it goes only to the Live ND burst's own request builders.
- 2026-11-05: we first read the OM-5's first sensor frame as landing in the output frame, which made the first frame the
  merge target. Corrected 2026-11-12. The output frame is written only by the merge.
- 2026-11-12: we first thought the capture ends when the frame supplier runs dry. It ends because the OM-5 capture is an
  N-frame sequence. The E-M5 III start function had made it endless.
- 2026-11-12: a white photo at 1/125 s was first read as a per-frame resource limit. The cause was the button release
  having no handler, and the history dump it triggered.
- 2026-11-12: the E-M5 III live-view frame record was first thought to lack the raw frame handle at +16. It carries it,
  like the OM-5. Our dump showed 0 because the handle is cleared on release.
- 2026-11-12: before the preview port, live view after a Live ND shot ran at the shot's frame time. The long-frame
  request stayed on because `continue_mode` stayed 4 until the next Standby.
- 2026-11-17: advice to keep Noise Reduction off for Live ND was over-cautious. The port already skipped noise reduction
  for Live ND shots. The dark pass was added later.
- 2026-11-18: guarding the two image-engine dispatch hooks with the section ready bit did not remove the power-on
  restart, so they were not the cause.
- 2026-11-18: the preview dying after about ten autofocus presses was first blamed on stuck status words. The cause was
  the request logger.
- 2026-11-19: the C-AF white lines were first blamed on a live-view raw pool that overlaps the borrowed frames. The
  cause was the sensor mode change.
- 2026-11-19: a crash on the dark step was first read as a fault in a camera task handler. It was an external NMI with a
  bus-error signature. The likely cause was the dark pass sending the burst request instead of the single-shot request.

