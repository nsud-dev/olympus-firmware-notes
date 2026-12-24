# Feature ports

<!-- house style -->

One press of the shutter on our E-M5 III took eight exposures of 1/8 s each. The camera averaged the eight
frames. The photo covered a second and came out almost exactly as bright as a single 1/8 s exposure.

Olympus calls this effect Live ND. A neutral density (ND) filter cuts the light reaching the sensor. Live ND averages
several shorter exposures instead. It doesn't cut the light, so bright areas can still clip. The OM-5 has Live ND built
in. Our E-M5 III ran a **port**, a version adapted for the camera in test firmware based on stock 1.7.


## Key points

- The OM-5 and E-M5 III share an image engine and have similar amounts of memory. Their shooting software
  disagrees about something as basic as when a burst ends.
- For the same eight exposures at ND8, the OM-5 displays 1 s as the shutter time. Our port used a shutter
  setting of 1/8 s per frame.
- On our E-M5 III one press produced a photo from 2, 4, 8 or 16 frames. Live view could show the blur before
  the shot.
- We chose to close both Live ND and handheld High Res (HHHR), which combines several handheld frames into a larger
  photo. Live ND worked on the camera. We tested parts of the handheld port separately and stopped before a complete
  shot.

## Overview

A Live ND shot depends on two parts of the camera. The **shooting sequence** decides when to ask the sensor
for frames and when to stop. The **image engine**, the processor that works on the picture data, averages
those frames into one image. A successful average told us little about whether the camera could finish a shot
and return to live view.

[Before you start](before-you-start.md) introduces the camera's processors. [Taking a photo](taking-a-photo.md)
describes an ordinary shot.

## 1. Camera hardware

A camera can have the right image engine and still have too little memory for the way another model uses it.
Our first port used the E-M1 III design. Its image buffers, the areas of memory that hold frames, follow a layout
that appears to need about 2 GB. The E-M5 III has about 1 GB. The OM-5's layout fits that amount, which made
the OM-5 1.2 the closer match for Live ND. The newer OM-1 also appears to have about 2 GB and uses a different
generation of image engine.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| memory class per body | [memory map](../hardware/memory-map.md#how-much-memory-each-camera-has) | [code], RAM size [inferred] |
| reference camera | OM-5 1.2 for Live ND and handheld High Res | decision |
| PEN-F | same program format, compatibility with the OM-5 merge job untested | [code] |

*Hardware differences relevant to the two ports.*

Sources: [frame pools](frame-pools-and-memory.md), [image engines](../hardware/image-engine.md#older-and-newer-bodies),
[Live ND](../features/live-nd.md#paths-we-tried-and-dropped-dont-repeat), [handheld High
Res](../features/hhhr.md#other-cameras).
</details>

## 2. The OM-5 shot

The OM-5 has three settings for Live ND. One turns it on, another selects the strength and the third controls
the preview. ND8 means eight frames. The camera divides the displayed shutter time by eight to get the exposure
for each frame.

The firmware divides a shot into **states**. Each state handles the messages that matter at that stage of the shot.
The Live ND capture state asks the sensor for the frames. If noise reduction is due, a second state prepares
another pass with no light reaching the sensor. The end state hands the shot back to the usual finishing sequence.

The image engine runs separate programs, called **jobs**, for the photo and the preview. Job 11 averages a
fixed set of frames for the photo. Job 12 keeps a running average as the view changes.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| OM-5 Live ND properties | 7745 on, 7761 ND number, 7777 LV simulation | [code] |
| OM-5 states | 31 DigitalNd, 32 DarkRdy, 33 End | [code] |
| sensor request | no frame rate specified | OM-5 [code], E-M5 III [camera] |
| frame-rate cap attempts | dropped | [camera] |

*The OM-5's Live ND in the firmware.*

Sources: [Live ND: how Olympus does it](../features/live-nd.md#how-olympus-does-it-om-5-12-our-donor).
</details>

## 3. The E-M5 III

Some Live ND settings already exist in the E-M5 III firmware. Its automatic exposure software recognises the
settings, but the relevant flags stay off and some functions simply return their input. The stock firmware
lacks both the three shooting states and the two averaging jobs.

The first camera result answered a narrower question. Could the image engine average frames that the E-M5 III
already knew how to capture?

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| inactive settings | shooting parameters +119 and +120 zero, exposure IDs 299 to 302 | [code] |
| OM-5 job 11 runs on the E-M5 III image engine | first merged photo | [camera] |
| Live ND shooting states and jobs 11 and 12 | absent from stock 1.7 | [code] |

*What the E-M5 III already has.*

Sources: [Live ND: what the E-M5 III already has](../features/live-nd.md#what-the-e-m5-iii-already-has).
</details>

## 4. The first photo

The first merged photo came from two frames held in memory after an ordinary burst. Job 11 averaged them and
the camera saved the result. Eight frames worked next, then sixteen. The burst still ran at 60 frames per
second, with frames arriving 16.6 to 16.7 ms apart. That limited each exposure to about 1/60 s even when
we selected a slower shutter speed.

Asking the burst for a lower frame rate didn't help. The OM-5 asks the sensor for a longer exposure without
specifying a frame rate. With that kind of request on our E-M5 III, the frames arrived 125 ms apart at 1/8 s.
In the tripod test at ND8 the merged photo came within 0.03 exposure values (EV) of a single 1/8 s shot.
Because the frames are averaged, moving water can blur over a second without the picture getting brighter.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| first merged photo | job 11 on two held frames | [camera] |
| ND8, ND2-ND16 | eight and then sixteen frames | [camera] |
| ND8 tripod comparison | eight 1/8 s frames, within 0.03 EV of one 1/8 s frame | [camera] |
| spacing at 1/8 s | 125 ms with the Live ND sensor request | [camera] |

*First results on our E-M5 III.*

Sources: [camera measurements](../features/live-nd.md#what-we-measured-on-the-camera),
[burst rate](../features/live-nd.md#paths-we-tried-and-dropped-dont-repeat).
</details>

## 5. Shot selection

We called the feature **armed** once the camera had recognised a request for Live ND. In one test the camera hung on the
ordinary single shot that armed it, before any burst.

Several parts of the camera ask the sensor for frames. While armed, the camera had been sending the Live ND
request for all of them. Once only the burst's own requests changed, an ordinary single shot worked again.
Being armed was not enough. The port also had to check that the request came from the Live ND burst.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| request too wide: hang on a single shot | every caller while armed | [camera] |
| armed only for the burst's request builders | three call sites | [camera] |

*Arming on our E-M5 III.*

Sources: [shot selection](../features/live-nd.md#how-our-version-works), [single-shot hang](../features/live-nd.md#history).
</details>

## 6. The shooting sequence

In the full port, the shooting sequence counted the frames and finished the photo on one press. Each time a
Live ND state asked an existing E-M5 III function to do something, the two had to agree on what that function
would do. We called these hand-offs **join points**.

At capture start, for example, the OM-5 kept the requested frame count. The E-M5 III's ordinary burst start
overwrote it with a value meaning “keep going”. An eight-frame request could turn into an endless burst.
In another case the same function tried to write through a missing address and the camera reset.

| hand-off | why it mattered |
|---|---|
| Last frames | The OM-5 skips a placeholder near the end of the sequence. Treating it as a real frame left the sensor with no valid destination. |
| Shutter release | A button event that the current state ignored triggered a long diagnostic report. At fast shutter speeds the delay cost frames. |
| Capture stop | The end state waited for replies to a stop message. Forcing a stop prevented frames already in progress from finishing. |
| Photo | The sensor filled the input buffers. Only the merge wrote the separate output buffer that the camera would save. |
| Live view | The display task waited indefinitely for a signal from the shooting sequence. A missed event in the end state left the display waiting. |

*Examples from the Live ND camera tests.*

With these hand-offs working, the camera took several shots in succession at settings of 1/8 s and 1/125 s
per frame and returned to live view.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| ported states | E-M5 III states 35-37 = OM-5 31-33 | [camera] |
| every join point, with addresses | [Live ND port layers](../firmware/live-nd-port-layers.md) | [code] / [camera] |
| first complete run (capture, end, back to live view) | ported states | [camera] |
| merged ND2-ND16 through the ported states | ported states | [camera] |

*The ported states on our E-M5 III.*

Sources: [shooting states](../features/live-nd.md#porting-the-om-5s-own-live-nd-states),
[camera traces](../firmware/live-nd-port-layers.md#join-points-found-on-the-camera), [repeat
shots](../features/live-nd.md#status).
</details>

## 7. Camera traces

The display wait and the reset could both leave us without a photo. In one case the display task was still waiting. In
the other the camera restarted and lost the log it kept in memory. Only a live trace over the Wi-Fi debug shell told the
two apart.

The camera's Wi-Fi debug shell, a text interface for diagnostics, let us follow events as they happened.
We could see which request went out and which reply was missing even when the camera couldn't save the log.
The emulator helped with menus and settings, but it missed a restart that happened on the real camera at
power-on.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| capture reset | in-memory log lost | [camera] |
| live event trace | [Wi-Fi debug shell](../features/wifi-debug-shell.md) | [camera] |
| power-on restart | absent in the emulator | [emu] |

*Logging tools and what they showed.*

Sources: [capture traces](../features/live-nd.md#how-it-was-solved),
[power-on restart](../features/live-nd.md#power-on-restart).
</details>

## 8. Frame memory

The camera keeps reusable spaces for images in groups called **frame pools**. The OM-5 has extra pools for
Live ND. Our port borrowed space from the E-M5 III's main still-photo pool. Its 20 slots can hold a 16-frame
shot with space for the separate merged image and for frames still arriving.

Slots 1 to 8 occupy one block of memory and slots 9 to 20 occupy another. An early calculation
assumed that each slot followed the previous one at a fixed distance and ended up outside image memory.
The pool itself knew the address of each slot in both blocks.

The preview used smaller frames. Up to 240 of them fitted in the space borrowed from up to 14 still-photo slots. That
left too little room for a 16-frame shot. Normally the preview returned its slots before the photo and started again
afterwards. The exception was the noise-reduction dark pass in section 9, which most likely needed slots the preview
still held.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| two-block address bug, fixed | every address from the pool | [camera] |
| main still pool | 20 slots in two blocks, 1 to 8 and 9 to 20 | [camera] |
| preview window | up to 240 frames in up to 14 borrowed still slots | [camera] |

*Memory for the port on our E-M5 III.*

Sources: [main still pool](frame-pools-and-memory.md#6-the-main-still-pool),
[preview memory](../features/live-nd.md#live-view-preview).
</details>

## 9. Preview and saved photo

With live-view simulation on, the camera showed the blur building up at 30 frames per second. Turning the shutter
dial restarted the average so the old exposure wouldn't linger on screen. The stabiliser's gyroscopes sensed
when the camera moved. Restarting the average then kept the old view from smearing into the new one.
That worked in a first test, but the sensitivity still needed checking with different lenses and slow pans.

With Noise Reduction on, the camera took as many dark frames as light frames. Dark frames record sensor noise
with the light shut out. At ISO 200 the camera merged both sets and saved a photo at ND4 and ND16. At ISO 3200
it saved with Noise Reduction off but reset during the save with it on. The trace suggests the preview still
held memory the dark pass needed. We built a fix that returned those frames earlier but never tested it.

The shooting menu remembered the Live ND settings across power-off. The tests still controlled the feature
from a separate settings page. Control from the shooting menu and shooting in silent single drive went untested.
The separate power-on restart was resolved and the camera started normally.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| live preview | job 12, restart on dial change | [camera] |
| shooting menu | values persisted, control untested | [camera] / [code] |
| dark frames | saved at ISO 200, reset at ISO 3200 | [camera] |
| power-on restart | resolved | [camera] |

*Finishing steps on our E-M5 III.*

Sources: [preview](../features/live-nd.md#live-view-preview), [noise reduction](../features/live-nd.md#noise-reduction),
[menu](../features/live-nd.md#menu), [closing status](../features/live-nd.md#status).
</details>

## Research decisions

We were satisfied with the [Live ND results](../features/live-nd.md#status) and chose to spend the time
documenting the camera and studying what it shares with newer models.

We also chose to stop work on [Handheld High Res](../features/hhhr.md#status) (HHHR). On our E-M5 III
we tested memory availability, loading the four image-engine programs and powering the alignment processor.
We stopped before running those programs on real frames or testing the whole port.

## Other cameras

The E-M1 III and OM-1 family entries are inferred from their firmware. A menu label alone doesn't tell us how
many frames the camera combines.

| camera | Live ND | image processing |
|---|---|---|
| E-M5 III 1.7 | absent in stock firmware | 2 to 16 frames in our tests |
| OM-5 1.2 and OM-5 II 1.1 | ND2 to ND16 | the firmware contains text for higher levels, but the merge takes up to 16 frames |
| E-M1 III 1.6 | up to ND32 | table with room for 32 frames |
| OM-1 1.9 | up to ND64 | accumulates frames during capture |
| OM-1 II 1.3 | up to ND128 | accumulates frames during capture |

*Live ND frame counts and limits by camera.*

Sources: [Live ND on other cameras](../features/live-nd.md#other-cameras),
[frame limits](../features/live-nd.md#how-olympus-does-it-om-5-12-our-donor), [higher
levels](../features/live-nd.md#nd32-and-above).

## Further reading

- [Live ND](../features/live-nd.md) gives the exposure measurements and remaining questions.
- [Live ND port layers](../firmware/live-nd-port-layers.md) explains the hand-offs during a shot.
- [Frame pools and memory](frame-pools-and-memory.md) explains how the camera keeps a frame available.
- [Handheld High Res](../features/hhhr.md) describes how the camera lines up frames.

