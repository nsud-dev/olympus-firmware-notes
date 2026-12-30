# Can we…?

<!-- house style -->
<!-- catalogue -->

*Last reviewed 2026-12-29.*

This is a collection of ideas asked about, or mentioned in passing, each with a short answer and the page that explains it. The answers are
for the E-M5 Mark III or equivalent unless a row says otherwise. "Our camera" means the E-M5 III these notes were written on.

This is a research wiki. A "works" answer means it worked on our camera, not that a download exists. We don't share test
builds, and the pages explain how things work rather than how to install them.

## Summary

- **Already in the camera.** Some requests need no change at all. Geotagging from the phone and a debug shell over Wi-Fi
  are in the stock firmware. Of the two, we have only tried the shell on our camera.
- **Working on our camera.** Focus stacking with a lens the camera refused, a five-shot stack and a red night view have
  worked as card mods. Live ND, colour and mono profiles, zebras and Doom have worked in test firmware.
- **Possible, not finished.** The 29:59 movie limit, open gate video, star autofocus, a Panasonic
  aperture ring and in-camera panorama are at different stages, from a desk study to a test build.
- **Out of reach for now.** The E-M5 III lacks the extra processor core and AI hardware the OM-1 uses for detection,
  and 10-bit video would need a newer encoder. Tethered live view over USB has a different obstacle. The
  E-M5 III firmware lacks the commands other OM-D bodies use, so it would need a workaround or new code.

## Answers

Scan the middle column for the answer. These are the most common terms.

| answer | meaning |
|---|---|
| **Stock** | already in the stock 1.7 firmware, with nothing to flash. The row says whether we have tried it on our camera |
| **Works** | worked on our E-M5 III as a card mod on 1.7 firmware. Our mod loader is flashed once, and each change after that is a file on the card. We have run our own code this way on the stock 1.7 with only the loader added. The focus stacking and red night view results come from 1.7 builds that had other changes in them too |
| **Works in test firmware** | worked on our E-M5 III with a complete test build flashed. It isn't something you can install. The build is a modified 1.7 unless the row says [XF2](guides/before-you-start.md#test-firmware), which is the OM-5 II 1.1 software running on the E-M5 III |
| **Possible** | nothing we know of rules it out, but the design or build is unfinished and may have open problems |
| **Hard** | possible in principle, but large, risky or both |
| **No** | blocked, with the reason given |
| **Not studied** | we haven't looked into it yet. Corrections and findings are welcome |

*What each answer means.*

## Shooting

| can we… | answer | page |
|---|---|---|
| focus stack with any lens? | **Works, with a limit.** We stacked with a lens the stock camera refused. The card mod skips the list of approved lenses, but a lens-type check remains. | [Focus stacking](features/focus-stacking.md) |
| choose how many shots a focus stack takes? | **Works.** The mod allows 3 to 8, and we tried 5 on the camera. More than 8 is untried and would probably need larger buffer tables. | [Focus stacking](features/focus-stacking.md) |
| have Live ND, like the OM-5? | **Works in test firmware.** ND2 to ND16 in one press, with a live preview of the blur. With Noise Reduction on, the camera reset at ISO 3200, and our fix was never run. The research is closed. | [Live ND](features/live-nd.md) |
| have Live ND beyond ND16? | **Possible**, not with the OM-5's method. Its merge stops at 16 frames, and the photo memory holds 20. It would need frames merged mid-shot to free memory. Changing the menu entry alone to ND64 should give the right brightness, but the blur would cover only a quarter of the shown time (half for ND32). We haven't tried the menu change or a mid-shot merge. OMKit reports real ND32 and ND64 on the OM-5 II from its own module, which merges mid-shot. | [Live ND](features/live-nd.md#beyond-nd16) |
| have Live GND? | **Hard.** The OM-1 II's gain curve runs on a newer image engine. A design on top of Live ND exists but was never built. | [Live GND](features/live-gnd.md) |
| combine Live ND with High Res Shot? | **Hard**, and not tried. No body offers it and the firmware keeps the two apart, but nothing in the hardware forbids it. A tripod version with ND2 to ND8 would be a large piece of work. | [Live ND](features/live-nd.md#with-high-res-shot) |
| shoot Handheld High Res? | **Works in test firmware.** Our E-M5 III took and combined a handheld shot using [XF2](guides/before-you-start.md#test-firmware). We have no record of how the picture came out. We stopped the separate OM-5 1.2 port after loading its four programs and checking memory and ARM power, before trying them on real frames. | [Handheld High Res](features/hhhr.md) |
| bracket more than 7 exposures? | **Possible.** The cap is in the menu and the shooting-screen display. As far as we've read, the shooting code has no 7-frame limit. It needs a new menu value, and either bigger display buffers or a display that stops counting at 7. | [Feature ideas](features/ideas.md#auto-exposure-ae-bracketing-with-more-than-7-frames) |
| ramp exposure in a timelapse? | **Possible.** The interval timer and the place to hook it are mapped. Nothing is built. | [Feature ideas](features/ideas.md#interval-shooting-and-holy-grail-timelapse) |
| average frames to cut noise on a tripod? | **Possible**, and the cheapest image-engine idea. It reuses Live ND's frame averaging. | [Feature ideas](features/ideas.md#tripod-noise-reduction) |
| catch lightning automatically? | **Possible.** A card mod that fires Pro Capture on a flash or on movement works in the emulator. It hasn't run on the camera. | [Mod catalogue](features/mods-catalogue.md#lightning-trap) |
| sweep a panorama in the camera, like the E-P7? | **Possible.** The camera's image pipeline still accepts the sweep requests, but the sweep code is gone. Our own stitcher is the planned route. | [Panorama](features/panorama.md) |
| focus on stars? | **Possible.** It is small but joins autofocus in 25 to 40 places. A test build exists and has never run. | [Star autofocus](features/starry-sky-af.md) |
| track stars by moving the sensor? | **Possible.** A logging probe ran on our camera using XF2 test firmware. We haven't tracked stars yet. The stabiliser ignores the target-position command, but has constant-speed and rotation drives to study. | [Image stabiliser](hardware/stabiliser.md), [commands the stabiliser ignores](hardware/is-controller.md#commands-luke-ignores) |

*Exposure, stacking and other shooting ideas.*

## Picture and colour

| can we… | answer | page |
|---|---|---|
| get Color and Mono Profiles, like the PEN-F? | **Works in test firmware.** The processing was already in the E-M5 III. Our builds add the selection and an editor with a colour wheel. | [Colour and mono profiles](features/pen-f-profiles.md) |
| show an RGB histogram in live view? | **Possible.** Both stock live curves measure brightness. Our E-M5 III drew the three colour graphs in test firmware, but the display flickered between them and the usual histogram. A later version meant to cure that drew the three graphs on 8 December, using XF2 test firmware, and still flickered. | [Histogram](features/histogram.md) |
| show true sensor clipping? | **No**, not with the stock histogram. It measures the finished picture, not the raw data. | [Histogram](features/histogram.md) |
| show zebras? | **Works in test firmware**, both the modified 1.7 and [XF2](guides/before-you-start.md#test-firmware), as solid colour rather than stripes. | [Mod catalogue](features/mods-catalogue.md#zebras) |
| turn the screens red for night work? | **Works.** It changes only the display, not the photo. | [Mod catalogue](features/mods-catalogue.md#red-night-view) |
| add aspect ratios such as 65:24? | **Not studied.** | |

*Picture modes, colour and viewing aids.*

## Video

| can we… | answer | page |
|---|---|---|
| remove the 29:59 movie limit? | **Possible.** The limit is one number. A card mod raises it to 2 hours in the emulator, and it hasn't been tested on the camera. | [Movie recording](features/movie.md) |
| add OM-Log400? | **Possible.** Much of the plumbing is there. The curve choice, View Assist and the menu value are missing. | [Movie recording](features/movie.md) |
| record open gate (full 4:3) video? | **Possible**, at reduced resolution. 2560 × 1920 at 30p is the best first target. | [Open gate video](features/open-gate.md) |
| record 10-bit video? | **No.** It would need a newer encoder, as in the OM-1. | [Open gate video](features/open-gate.md) |
| record higher-bitrate 4K? | **Not studied.** The firmware sets a target of 100 Mbit/s for 4K and 235 for Cinema 4K, with maximums of 105 and 250. We haven't looked at raising them. | [Movie encoder](firmware/movie-stack.md#bitrate-table-mbits) |
| send clean video over HDMI? | **Not studied.** | |
| use the camera as a USB webcam? | **Works in test firmware.** The OM-5 II's webcam mode worked on our E-M5 III using [XF2](guides/before-you-start.md#test-firmware). Stock firmware has no webcam mode. A separate port to the modified 1.7 streamed a fixed 160 × 120 test picture but no live view, probably because the camera leaves shooting mode when USB is connected. That port is parked. Wi-Fi live view could feed a virtual webcam on a computer without a firmware change, untested. | [USB webcam](features/webcam.md) |

*Movie recording and video output.*

## Autofocus

| can we… | answer | page |
|---|---|---|
| detect birds? | **Works in test firmware.** On our E-M5 III using [XF2](guides/before-you-start.md#test-firmware), our bird model runs on the image engine and the AF point moves to a detected bird. Tracking is not finished. | [Bringing subject detection to older bodies](features/subject-detection-older-bodies.md) |
| use the OM-1's detection networks? | **No.** They run on an extra core and an AI block the E-M5 III doesn't have. | [Face and subject AF options](features/af-detect.md) |
| get Face Selection and C-AF Center Start from the OM-5? | **Possible.** They are ordinary OM-5 code. Face and eye detection itself is already in the camera. | [Face and subject AF options](features/af-detect.md) |

*Subject detection and focus options.*

## Connections and accessories

| can we… | answer | page |
|---|---|---|
| geotag photos? | **Stock**, from the phone app's GPS track over Wi-Fi. The manual describes it and the code is there, but we haven't tried it on our camera. Real-time Bluetooth geotagging like the OM-5's is possible but a big job. | [Geotagging and the hot shoe](features/geotagging-and-hotshoe.md) |
| put a GPS in the hot shoe? | **Hard.** The shoe is a flash bus, not an accessory port. It would need custom hardware. | [Geotagging and the hot shoe](features/geotagging-and-hotshoe.md) |
| use a Bluetooth remote? | **Possible.** The OM-5 has the remote's keys and pairing. Nothing is built. | [Feature ideas](features/ideas.md#bluetooth-remote) |
| shoot tethered with live view over USB? | **No**, not with the stock firmware. It lacks the commands other OM-D bodies use. It would need a workaround or new code, and we haven't built either. | [USB](hardware/usb.md#tethering) |
| get Sync IS with Panasonic lenses? | **Hard.** Panasonic lenses use Dual IS, which the E-M5 III doesn't support. A split between lens and body is the best bet. Studied only. | [Sync IS](features/sync-is-panasonic.md) |
| use a Panasonic or Leica aperture ring? | **Possible.** Body-side hooks only, about ten of them. We still need to find where the lens reports the ring position. | [Panasonic aperture rings](features/panasonic-aperture-ring.md) |
| control the camera from a laptop? | **Stock**, with care. A card file starts a debug shell over Wi-Fi. The network has no password, and we can't promise it stays off once the file is removed. On our camera we have used it to read information and watch shots, but haven't tried its button-press command. Some of its commands can damage the camera, and `flash` can erase the factory calibration. | [Wi-Fi debug shell](features/wifi-debug-shell.md) |

*Wireless, USB, lenses and the hot shoe.*

## Camera and firmware

| can we… | answer | page |
|---|---|---|
| see the shutter count? | **Not safely yet.** The camera keeps it as counter R on a hidden maintenance page. The `sdk dbgall` command of the stock [Wi-Fi debug shell](features/wifi-debug-shell.md) should print that page, but it isn't on our list of safe commands. It can switch external flash control on and off, and we haven't tried it on a camera. | [Shutter](hardware/shutter.md#shutter-count-and-the-other-counters) |
| run our own code on the camera? | **Works.** After one flash, small programs load from the card at start-up, and they can be written in C. | [Card mods](features/card-mods.md), [C mod kit](features/c-kit.md) |
| play Doom? | **Works in test firmware**, using [XF2](guides/before-you-start.md#test-firmware), at about 16 to 20 frames a second. | [Doom](features/doom.md) |
| run OM-5 II software on an E-M5 III? | **Works in test firmware.** Our test firmware, XF2, is the OM-5 II 1.1 software running on the E-M5 III. The page lists the few hardware differences that mattered. We don't share test builds. | [E-M5 III and OM-5 II](bodies/em5iii-and-om5ii.md) |
| recover a camera after a bad flash? | **It has worked twice, on one camera.** Holding OK at power-on can start a card updater below the main program. Both times we recorded our E-M5 III failing to start, a card update brought it back, each time with a test build on the card. We have no record of the stock file doing that, and recovery after a power cut while the main program is written is untested. If the boot area itself is damaged, a card can't rescue it. | [Recovery](firmware/recovery.md) |
| do any of this on another body? | **Partly.** We compared the notes with the firmware of 24 other cameras, and they hold to different degrees. Our own camera tests were all on the E-M5 III. | [Cameras](bodies/cameras.md) |
| remap buttons beyond the stock options? | **Not studied.** | |
| unlock more menu languages? | **No.** On the E-M5 III we found nothing to unlock. Its firmware has the same 34 languages for every sales region and no region check on the Language row. The OM-5 II has a Japan-only check that disables the row, as we saw in the emulator. We found no way to change that with a normal firmware update. | [Maintenance](firmware/maintenance.md#destination-sales-region-code) |

*Code, recovery and other bodies.*

## Sources and dates

The answers draw on the linked pages as of 2026-12-23, with changes listed below. Each page gives the
evidence and its dates.

## History

- 2026-12-29: Possible was defined as no blocker found. Some of those ideas have open problems, listed on their pages.
- 2026-12-29: the USB tethering answer was a plain No. It now says that this is about the stock firmware. The 4K answer
  now separates target bitrates from maximums.
- 2026-12-29: we said the image-engine back end of the sweep panorama is still in the E-M5 III. We know that its image
  pipeline accepts the requests. Some of the E-P7's engine programs may be only in the OM-5 II.
- 2026-12-29: the recovery answer now says that both rescues were on one camera, and what a card can't fix.
- 2026-12-23: we answered No to higher-bitrate 4K because of the encoder's level limit. The same encoder has a
  235 Mbit/s setting for Cinema 4K, so that limit doesn't settle it.
- 2026-12-23: marked which stock features we have tried on our camera, and which test results used XF2.
- 2026-12-16: answered the menu languages question.
- 2026-12-16: clarified the webcam, bird detection, histogram and star tracking results.
- 2026-12-16: distinguished the handheld shot using XF2 test firmware from the unfinished OM-5 port.
- First version, 2026-12-10.

