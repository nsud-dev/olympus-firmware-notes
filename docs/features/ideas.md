# Feature ideas

<!-- house style -->
<!-- catalogue -->

*Last reviewed 2026-12-23.*

These are things the E-M5 III doesn't do and might be able to. A few already run on our camera. Others have got as far
as an emulator or a reading of the firmware, and some are only ideas borrowed from other cameras.

The tables start with what is closest to working. Within each one the most useful idea comes first, and that order is
our own judgement. An idea goes higher if it would help with more kinds of picture, and lower if the camera or a
computer already gives you another way to the same result. The answers in bold mean the same as on
[Can we...?](../can-we.md#answers). Everything here is for the E-M5 III on firmware 1.7 unless it says otherwise, and we
don't share test builds.

A card mod is a small piece of our own code that a [loader](card-mods.md) in test firmware reads from the memory card.
The card mods here aren't downloads either. [Live ND](live-nd.md), long-exposure blur without a filter, also worked in
test firmware. We have stopped work on it and it has its own page, so it isn't in these tables. Several ideas below
would reuse its frame averaging.

## Working on our camera

| idea | what it gives you | answer | how far it has got |
|---|---|---|---|
| [Focus-stack count](focus-stacking.md#shot-count) | stacks of 3 to 8 shots instead of always 8 | **Works** | a card mod, tried with 5 shots.[^mods] More than 8 is untried and would probably need longer buffer lists in the firmware.[^inf3] |
| [Zebras](mods-catalogue.md#zebras) | blown highlights in red and blocked shadows in blue, over live view | **Works in test firmware** | flat colour rather than stripes, judged from the finished picture and not the raw data[^mods] |
| [Red night view](mods-catalogue.md#red-night-view) | red screens that spare your night vision | **Works** | a card mod. It changes the display, not the photo.[^mods] |

*Ideas that have worked on our E-M5 III.*

A lowest shutter speed for auto ISO was on our list too, but it is **Stock**. The menu item is "Lowest S/S Setting". We
found it in the firmware and have no record of trying it.[^fw1]

## Started, not finished

| idea | what it gives you | answer | how far it has got |
|---|---|---|---|
| [Live RGB histogram](histogram.md#live-rgb-histogram) | red, green and blue graphs before you take the shot | **Possible** | test firmware drew the three graphs on our camera. In the first test the controls, including the power switch, [stopped responding](histogram.md#live-rgb-histogram). The next version kept working, but in a later test the display flickered between our graphs and the usual one. A later version meant to cure that drew the three graphs on 8 December, using XF2 test firmware, and still flickered.[^mods] |
| [Lightning and motion trap](mods-catalogue.md#lightning-trap) | Pro Capture fired by a flash in the sky or by something moving | **Possible** | a card mod for [XF2 test firmware](../guides/before-you-start.md#test-firmware) runs in the emulator. It has to read the [live-view picture](#drawing-over-live-view), which it hasn't done on the camera.[^mods] |
| [Panorama joined in the camera](panorama.md) | one wide JPEG without a computer | **Possible** | the camera's guided Panorama already takes the frames, and a card mod could join them. So far our stitcher runs only on a PC.[^pano] |

*Ideas with something built that isn't finished.*

## Studied, but not tried as a feature

We know roughly where most of these would go. Most of the last one needs a program for the [image
engine](#image-engine-ideas), the part of the chip that merges frames, and nobody has written it. None has been tried on
the camera as a feature of its own.

| idea | what it gives you | answer | how far it has got |
|---|---|---|---|
| [Tripod noise reduction](#tripod-noise-reduction) | a cleaner photo of anything that keeps still | **Possible** | the averaging it needs worked on our camera, in test firmware we have stopped work on. We haven't measured the noise.[^cam1] |
| [Holy-grail timelapse](#interval-shooting-and-holy-grail-timelapse) | exposure that follows the light from day into night | **Possible** | we have a likely place to change the exposure[^inf3] |
| [Merging in bands](#merging-in-bands) | a sky darkened in steps, like a graduated filter | **Possible** | bands worked in small test images on our camera.[^cam2] The smooth curve of the OM-1 II's [Live GND](live-gnd.md) would be harder. |
| [Brackets of more than 7 frames](#auto-exposure-ae-bracketing-with-more-than-7-frames) | a wider or finer exposure bracket in one go | **Possible** | the limit is traced to the menu and the display[^fw1] |
| [Bluetooth remote](#bluetooth-remote) | a shutter release without a cable or phone | **Possible** | the OM-5's version is compared with ours[^fw4] |
| [OM-Log400](#om-log400) | a flat movie picture for colour grading | **Possible** | the missing parts are known[^fw1] |
| Star tracking by moving the sensor | round stars in long exposures | **Possible** | we haven't tracked stars yet. A logging probe ran on our camera using XF2 test firmware.[^mods] The [stabiliser](../hardware/stabiliser.md#command-set) has drives to study.[^fw2] |
| [Automatic horizon correction](#turning-the-sensor) | small tilts levelled by turning the sensor | **Possible** | the stabiliser has a rotation drive, which we haven't tried[^fw2] |
| [Weighted averages](#weighted-averages) | a merge that favours some frames over others | **Possible** | repeated frames worked on our camera. Uneven weights are untested.[^cam1] |
| [Darkest, brightest or subtracted frames](#a-new-job-for-minimum-maximum-or-subtract) | Bright and Dark multiple exposure, passers-by removed | **Hard** | darkest and subtracted frames need a new image-engine program. Brightest [may not](#a-new-job-for-minimum-maximum-or-subtract).[^inf2] |

*Ideas we have studied.*

## Not studied in detail

| idea | what it would give you | what we know |
|---|---|---|
| Raw histogram, raw zebras and an exposure-to-the-right (ETTR) hint | a warning when the sensor itself clips | the stock histogram can't do it, because it measures the finished picture. It would mean [counting samples in the raw live-view frame](histogram.md#raw-histogram).[^inf3] |
| Handheld night mode | tripod noise reduction without the tripod | the frames have to be aligned first. The OM-5's [Handheld High Res (HHHR)](hhhr.md) lines up raw frames. The camera's own focus stacking aligns too, but only [developed pictures](../hardware/image-engine.md#reuse).[^inf2] |
| Manual-focus guide | arrows showing which way to turn the ring, and how far | the firmware works out a [defocus amount](autofocus.md) from the on-sensor phase-detect pixels (PDAF). We don't know whether it does so in manual focus.[^inf3] |
| Trap focus | a shot taken when the subject comes into focus | nothing yet[^inf3] |
| Night live view | a steadier, cleaner view in the dark | our Live ND port [averaged live-view frames](live-nd.md#live-view-preview) in test firmware.[^cam1] We haven't tried that for night use.[^inf1] |
| Average-mode multiple exposure | exposures mixed without the picture getting brighter | the same averaging as tripod noise reduction[^inf1] |
| Live Composite with base noise reduction | cleaner star trails and city lights | several base frames would be averaged before the composite starts[^inf1] |
| Four-shot RGB pixel shift | full colour at every pixel, at 20 MP | the sensor would have to move by whole pixels[^inf1] |
| Motion trails | a ghosted trail behind a sharp subject | needs [weighted averages](#weighted-averages)[^inf1] |

*Ideas we haven't studied in detail.*

## Image engine ideas

The [image engine](../hardware/image-engine.md) is the part of the chip that merges frames, and its programs are called
jobs. The E-M5 III has its own jobs 0 to 10. We found none that averages frames, takes the darkest value or
subtracts.[^inf2] The averaging below is the OM-5's job 11, which ran on our E-M5 III as part of our [Live
ND](live-nd.md) port.[^cam1] That port was test firmware based on the stock 1.7 software. We have stopped work on it
with no plan to resume,[^pol2] so any of these ideas would have to pick it up again. None of the ideas in this section
has been built as a feature of its own.

### Tripod noise reduction

**Possible**, and the cheapest of the image-engine ideas. Average N raw frames with the same exposure and the random
noise falls to 1/√N of one frame. Eight frames would leave about a third.[^inf1] Job 11 doesn't align anything, so both
the camera and the subject have to keep still.

Our Live ND port already did the averaging. Its shutter setting was the time of each frame, so it averaged full
exposures. In one tripod scene, eight frames at 1/8 s came out as bright as a single 1/8 s shot, within 0.03 EV. We
haven't measured whether the noise fell. In an earlier test the JPEGs got smaller as the number of frames went up, but
[less noise or more blur could each do that](live-nd.md#what-we-measured-on-the-camera).[^cam1]

Google's HDR+ suggests a variation. Underexpose every frame to protect the highlights, average them, then lift the
shadows. On a tripod that would double as an HDR merge.[^inf3]

### Weighted averages

**Possible.** If a frame is listed more than once in job 11's inputs, it counts more than once. With `acc` as the result
so far and `new` as the next frame, `[acc, acc, acc, new]` would mix them 3:1. Repeated inputs worked on our camera with
ND2 and ND4.[^cam1] Uneven weights, and a running average that never holds more than a few frames, are
inferred.[^inf1]

### Merging in bands

**Possible.** Job 11 can merge a band of rows instead of the whole frame, and a black frame among the inputs darkens the
result by a known amount. Both worked in small test images on our camera.[^cam2] Different mixes in different bands
would give a graduated filter in steps.[^inf1] The smooth curve of the OM-1 II's [Live GND](live-gnd.md) runs on a newer
image engine, which is why the full feature is **Hard**.

### A new job for minimum, maximum or subtract

**Hard**, because it means writing an image-engine program. It would open up Bright and Dark multiple
exposure and median stacks, which remove things that move between frames.[^inf1] Averaged dark frames don't need it. Our
Live ND port [averaged them with job 11](live-nd.md#noise-reduction) and left the subtraction to the camera, though we
couldn't tell whether that reduced the noise.[^cam1]

The brightest value may not need a new job. Job 2, which Live Composite uses, combines two or three raw frames and most
likely keeps the brighter value at each pixel. We haven't proved that.[^inf2] The full list is under
[the E-M5 III's own jobs](../hardware/image-engine.md#the-e-m5-iiis-own-jobs-0-to-10).

## Interval shooting and holy-grail timelapse

**Possible.** A holy-grail timelapse changes the exposure smoothly from day to night. The hard part is remembering where
the ramp had got to, because the camera can power off between frames.

- The controller is in the sequencer module, with `receiveIntervalTimerCallback`, a `Shoot` step and a sleep
  timer.[^fw1]
- Long intervals power the camera off and start it again for the next frame (`CAM_INTERVAL_SHOOTING_BOOT`).[^fw1] So an
  exposure ramp must keep its state in a property or a card file.[^inf3] The
  [sleep page](../firmware/sleep-and-power-off.md#interval-shooting) has the timing.
- Each frame goes from the `Shoot` step through one more step to the OPE shoot request, an ordinary release.[^fw1]
- The place to set the next frame's exposure is just before one instruction in the `Shoot` step.[^inf3]

The [addresses](#address-reference) are below.

## Auto exposure (AE) bracketing with more than 7 frames

**Possible.** As far as we've read, the shooting code has no 7-frame limit. The cap comes from the menu, and from a
display that has room for 7. We haven't shot a bracket longer than 7.

- There is no fixed EV table. One function, called with (count, i, step, order), computes each frame, clamped to
  ±7 EV. The frame count is setting 5.[^fw1]
- Shooting computes each frame itself in the AE module, with the count in property `0x8281`.[^fw1]
- Setting 5's value is the frame count and `MODE_AUTOBKT_9` exists, but the menu lists only 2, 3, 5 and 7.[^fw1]
- A bracketing table writer writes count × 6-byte entries without checking. Its only caller is the GUI display, which
  has 7-entry (42 B) buffers, so 9 frames would overrun them.[^fw1]
- The setting's 15 readers all treat the count as a single number. The display's buffers are the only arrays in the
  way.[^fw5]

A 9-frame version needs a new menu value, and either bigger display buffers or a display that stops counting at
7.[^inf3]

## Ideas from newer bodies

The OM-5 1.2 has 1,307 `MODE_*` settings keys that the E-M5 III lacks. Most are renames, and a few are real gaps.[^fw1]
One of them, the focus-stack count, already has its setting in the E-M5 III and only lacks the menu item.[^fw1]

A settings key or a menu string is not a feature on its own. We confirm there is code that can be reached, or run the
menu in om-emu, our camera emulator, before calling something a gap.[^pol1]

### Bluetooth remote

**Possible.** The OM-5 has Bluetooth Low Energy (BLE) accessory-remote keys, and its `blebridge`, the Bluetooth program
on the camera's [ARM processor](../hardware/arm-coprocessor.md#bluetooth-le), can pair with one.[^fw1] The E-M5 III's
`blebridge` knows 8 command codes and the OM-5's knows 19.[^fw4] So the work is on both processors, with the OM-5's
Bluetooth programs on one and the button handling and a pairing menu on the other.[^inf5]

### OM-Log400

**Possible.** The OM-5 has `EXPANDED_CONTRAST_MODE_LOG`, and the E-M5 III only OFF and SUPERFLAT.[^fw1] Much of the
exposure plumbing is there. The curve selection, View Assist and a menu value [are missing](movie.md#what-is-missing).

## Building blocks

### Drawing over live view

Focus guides and trap-focus markers need to draw on the screen, and a motion trigger needs to read the picture. The
firmware has [line, rectangle and bitmap calls](../hardware/display.md#osd-the-gui-layers) for the on-screen display
(OSD).[^fw1] It also saves the address of the current [live-view image](../hardware/display.md#live-view-image). We
haven't checked that address on the camera, or shown that the CPU can safely read pixels there. Our first probe reset
the camera.[^cam3]

### Turning the sensor

The in-body image stabilisation (IBIS) has its own processor, and the firmware names 57 commands for it. Two drives
matter here, one at constant speed and one in rotation. The stabiliser handles both, but in stock firmware only a debug
command sends them. It ignores the command to drive to a target position.[^fw2] The rotation drive is what automatic
horizon correction would use. We don't know whether it can hold an angle through an exposure.[^inf5] See
[image stabiliser](../hardware/stabiliser.md#command-set).

## Ideas from other makers

Raw exposure tools, motion detection, trap focus and bulb ramping come from Magic Lantern, the Canon firmware add-on.
Nikon has Auto Capture, and both Nikon and Sony smooth the exposure of a timelapse. Averaging underexposed frames is
Google's HDR+, the focus guide is Canon's, and Pentax levels the horizon by rolling the sensor. How each would work on
the E-M5 III is inferred.[^inf3]

## Older bodies

- The E-M5 II's engine runs the same program format but has no equivalent of the OM-5's job 11 and no Live ND plumbing.
  So the image-engine ideas would need the same new port as Live ND there.[^fw3]
- The E-M5 (Mark I) has no programs of this format, so they don't apply.[^fw3]
- Shooting tweaks that are plain settings patches would need their own addresses on each body.[^inf6]

See also: [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Further reading

- [Can we...?](../can-we.md) gives a one-line answer to the common questions.
- [Mods list](mods-catalogue.md) has every card mod and how far it has got.
- [Live ND](live-nd.md) describes the frame averaging that the image-engine ideas reuse.

## Address reference

E-M5 III 1.7 block0 addresses (base `0x60021020`).

| item | address |
|---|---|
| AE frame computation (count, i, step, order) | `0x6044260d` |
| AE module per-frame computation | `0x60448f9a`, `0x6044a127` |
| bracketing table writer (count × 6-byte entries) | `0x60308658` |
| its GUI caller, with 7-entry buffers | `0x607d289c` |

*AE bracketing.*

| item | address |
|---|---|
| interval `Shoot` step | `0x6099addf` |
| interval sleep timer | `0x6087502e` |
| next step of each frame | `0x6099abdf` |
| OPE shoot request | `0x60800901` |
| ramp hook point (just before) | `0x6099adf4` |

*Interval shooting.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware, 2026-11-05.
[^fw2]: Read in the firmware, 2026-11-06, and in the stabiliser's own program, 2026-11-23.
[^fw3]: Read in the firmware, 2026-11-21.
[^fw4]: Read in the E-M5 III 1.7 and OM-5 1.2 firmware, 2026-11-07. See [ARM co-processor](../hardware/arm-coprocessor.md#bluetooth-le).
[^fw5]: Read in the firmware, 2026-11-23.
[^cam1]: Seen on our E-M5 III using test firmware based on the stock 1.7 software, October and November 2026. See [Live ND](live-nd.md#what-we-measured-on-the-camera).
[^cam2]: Seen on our E-M5 III in small test images, 2026-11-19. See [the merge rule](../hardware/image-engine.md#the-merge-rule).
[^cam3]: The reset was seen on our E-M5 III using test firmware, 2026-11-05. Its cause isn't settled. See [the live-view probe builds](../hardware/display.md#the-live-view-probe-builds).
[^inf1]: Inferred, not traced or tested, 2026-10-29.
[^inf2]: Inferred from the job mapping, 2026-11-06.
[^inf3]: Inferred, 2026-11-05.
[^inf5]: Inferred, 2026-11-06 and 2026-11-07.
[^inf6]: Inferred, 2026-11-21.
[^pol1]: A project rule, 2026-11-05.
[^pol2]: Project decision, 2026-11-24.
[^mods]: Status from the [mods list](mods-catalogue.md), [histogram](histogram.md#status) and [Can we...?](../can-we.md), 2026-12-23. Each says what was seen on the camera and what ran in the emulator. The RGB histogram result of 8 December is what the camera's owner remembers, reported 2026-12-23.
[^pano]: PC tests and firmware reading, 2026-12-08. See [panorama](panorama.md). Nothing has run on a camera.

## History

- 2026-12-23: sorted by how close each idea is and how useful we think it would be. The ideas used to be grouped by
  where they came from.
- 2026-12-23: averaged dark frames don't need a new image-engine program, because our Live ND port made them with job
  11.
- 2026-12-23: three corrections. We said the live-view address was readable by the CPU, which we haven't shown. We
  listed a target-position drive as usable, but the stabiliser ignores that command. We also said the E-M5 III's jobs 0
  to 10 were all known, but job 1's purpose is unknown and we can't yet prove how job 2 combines frames.
- 2026-12-10: rewritten as current state. Ideas that became card mods now say so, each idea carries an answer word,
  and the brainstorm rounds are no longer described here.

