# Can we…?

<!-- house style -->
<!-- catalogue -->

*Last reviewed 2026-12-10.*

This is a collection of ideas asked about, or mentioned in passing, each with a short answer and the page that explains it. The answers are
for the E-M5 Mark III or equivalent unless a row says otherwise. "Our camera" means the E-M5 III these notes were written on.

This is a research wiki. A "works" answer means it worked on our camera, not that a download exists. We don't share test
builds, and the pages explain how things work rather than how to install them.

## Summary

- **Already in the camera.** Some requests need no change at all. The shutter count, geotagging from the phone and a
  debug shell over Wi-Fi are all in the stock firmware.
- **Working on our camera.** Focus stacking with any lens, a 3 to 8 shot count, Live ND, colour and mono profiles,
  zebras, a red night view and Doom have all worked on our E-M5 III.
- **Possible, not finished.** The 29:59 movie limit, open gate video, star autofocus, a Panasonic
  aperture ring and in-camera panorama have no known blocker. Each is somewhere between a desk study and a test build.
- **Blocked by the hardware.** The OM-1's detection networks, 10-bit video and tethered live view over USB (the OM-1 way) need
  hardware or code the E-M5 III doesn't have. They would need workarounds or a from-scratch implementation.

## Answers

Each answer starts with one of these words, so the tables can be scanned down the middle.

| answer | meaning |
|---|---|
| **Stock** | the camera already does it, with no changes |
| **Works** | worked on our E-M5 III with the stock 1.7 firmware and a small change, such as a card mod. Card mods need the mod loader, which is flashed once |
| **Works in test firmware** | worked on our E-M5 III using test firmware. It isn't something you can install |
| **Possible** | no blocker found. It is a desk study or an unfinished build |
| **Hard** | possible in principle, but large, risky or both |
| **No** | blocked by the hardware or by missing code, with the reason given |
| **Not studied** | nobody has looked yet. Corrections and findings are welcome |

*What each answer means.*

## Shooting

| can we… | answer | page |
|---|---|---|
| focus stack with any lens? | **Works.** The lens list is one check, and a card mod skips it on the stock firmware. | [Focus stacking](features/focus-stacking.md) |
| choose how many shots a focus stack takes? | **Works**, from 3 to 8. More than 8 needs more frame memory than the camera sets aside. | [Focus stacking](features/focus-stacking.md) |
| have Live ND, like the OM-5? | **Works in test firmware.** ND2 to ND16 in one press, with a live preview of the blur. The research is closed. | [Live ND](features/live-nd.md) |
| have Live ND beyond ND16? | **Possible**, not with the OM-5's method. Its merge stops at 16 frames, and the photo memory holds 20. It would need frames merged mid-shot to free memory. Changing the menu entry alone to ND64 should give the right brightness, but the blur would cover only a quarter of the shown time (half for ND32). Untested. | [Live ND](features/live-nd.md#beyond-nd16) |
| have Live GND? | **Hard.** The OM-1 II's gain curve runs on a newer image engine. A design on top of Live ND exists but was never built. | [Live GND](features/live-gnd.md) |
| combine Live ND with High Res Shot? | **Possible in principle, not tried.** No body offers it and the firmware keeps the two apart, but nothing in the hardware forbids it. A tripod version with ND2 to ND8 would be a large piece of work. | [Live ND](features/live-nd.md#with-high-res-shot) |
| shoot Handheld High Res? | **Possible, unproven.** The OM-5's engine programs load and the memory is free, but a full shot was never made. The research is closed. | [Handheld High Res](features/hhhr.md) |
| bracket more than 7 exposures? | **Possible.** The 7-frame cap is only in the menu. The menu's buffers need enlarging first. | [Feature ideas](features/ideas.md#auto-exposure-ae-bracketing-with-more-than-7-frames) |
| ramp exposure in a timelapse? | **Possible.** The interval timer and the place to hook it are mapped. Nothing is built. | [Feature ideas](features/ideas.md#interval-shooting-and-holy-grail-timelapse) |
| average frames to cut noise on a tripod? | **Possible**, and the cheapest image-engine idea. It reuses Live ND's frame averaging. | [Feature ideas](features/ideas.md#image-engine-ideas) |
| catch lightning automatically? | **Possible.** A card mod that fires Pro Capture on a flash or on movement works in the emulator. It hasn't run on the camera. | [Mod catalogue](features/mods-catalogue.md#lightning-trap) |
| sweep a panorama in the camera, like the E-P7? | **Possible.** The image-engine back end is still in the camera, but the sweep code is gone. Our own stitcher is the planned route. | [Panorama](features/panorama.md) |
| focus on stars? | **Possible.** It is small but joins autofocus in 25 to 40 places. A test build exists and has never run. | [Star autofocus](features/starry-sky-af.md) |
| track stars by moving the sensor? | **Possible.** The stabiliser has the drive modes tracking needs, and a logging probe has run on our camera. Nothing is built. | [Image stabiliser](hardware/stabiliser.md) |

*Exposure, stacking and other shooting ideas.*

## Picture and colour

| can we… | answer | page |
|---|---|---|
| get Color and Mono Profiles, like the PEN-F? | **Works in test firmware.** The processing was already in the E-M5 III. Our builds add the selection and an editor with a colour wheel. | [Colour and mono profiles](features/pen-f-profiles.md) |
| show an RGB histogram in live view? | **Possible.** The firmware supports it, and the three curves drew on our camera, but they are not steady yet. | [Histogram](features/histogram.md) |
| show true sensor clipping? | **No**, not with the stock histogram. It measures the finished picture, not the raw data. | [Histogram](features/histogram.md) |
| show zebras? | **Works in test firmware**, as solid colour rather than stripes. | [Mod catalogue](features/mods-catalogue.md#zebras) |
| turn the screens red for night work? | **Works.** It changes only the display, not the photo. | [Mod catalogue](features/mods-catalogue.md#red-night-view) |
| add aspect ratios such as 65:24? | **Not studied.** | |

*Picture modes, colour and viewing aids.*

## Video

| can we… | answer | page |
|---|---|---|
| remove the 29:59 movie limit? | **Possible.** The limit is one number. A card mod raises it to 2 hours in the emulator, and it hasn't run on the camera. | [Movie recording](features/movie.md) |
| add OM-Log400? | **Possible.** Much of the plumbing is there. The curve choice, View Assist and the menu value are missing. | [Movie recording](features/movie.md) |
| record open gate (full 4:3) video? | **Possible**, at reduced resolution. 2560 × 1920 at 30p is the best first target. | [Open gate video](features/open-gate.md) |
| record 10-bit video? | **No.** It would need a newer encoder, as in the OM-1. | [Open gate video](features/open-gate.md) |
| record higher-bitrate 4K? | **No.** The encoder is H.264 up to level 5.1, and the E-M1 III with the same chip has the same limits. | [Movie recording](features/movie.md) |
| send clean video over HDMI? | **Not studied.** | |
| use the camera as a USB webcam? | **Hard.** On our E-M5 III with a test build, the camera showed up as a webcam and streamed a fixed test picture. Live view would need shooting to stay on with USB plugged in. Parked. Without any change, the Wi-Fi remote live view could feed a virtual webcam on a computer, untested. | [USB webcam](features/webcam.md) |

*Movie recording and video output.*

## Autofocus

| can we… | answer | page |
|---|---|---|
| detect birds and animals? | **Works in test firmware**, in progress. Our own detection runs on the camera's image engine and the AF point follows a detected bird. Tracking is not finished. | [Bringing subject detection to older bodies](features/subject-detection-older-bodies.md) |
| use the OM-1's detection networks? | **No.** They run on an extra core and an AI block the E-M5 III doesn't have. | [Face and subject AF options](features/af-detect.md) |
| get Face Selection and C-AF Center Start from the OM-5? | **Possible.** They are ordinary OM-5 code. Face and eye detection itself is already in the camera. | [Face and subject AF options](features/af-detect.md) |

*Subject detection and focus options.*

## Connections and accessories

| can we… | answer | page |
|---|---|---|
| geotag photos? | **Stock**, from the phone app's GPS track over Wi-Fi. Real-time Bluetooth geotagging like the OM-5's is possible but a big job. | [Geotagging and the hot shoe](features/geotagging-and-hotshoe.md) |
| put a GPS in the hot shoe? | **Hard.** The shoe is a flash bus, not an accessory port. It would need custom hardware. | [Geotagging and the hot shoe](features/geotagging-and-hotshoe.md) |
| use a Bluetooth remote? | **Possible.** The OM-5 has the remote's keys and pairing. Nothing is built. | [Feature ideas](features/ideas.md#ideas-from-newer-bodies) |
| shoot tethered with live view over USB? | **No.** The commands other OM-D bodies use for it are not in the E-M5 III's firmware. | [USB](hardware/usb.md) |
| get Sync IS with Panasonic lenses? | **Hard.** There is no switch to flip, because the lens decides. A split between lens and body is the best bet. Studied only. | [Sync IS](features/sync-is-panasonic.md) |
| use a Panasonic or Leica aperture ring? | **Possible.** Body-side hooks only, about ten of them. One read-only check on the camera comes first. | [Panasonic aperture rings](features/panasonic-aperture-ring.md) |
| control the camera from a laptop? | **Stock**, with care. A card file starts a debug shell over Wi-Fi. A few of its commands can erase calibration. | [Wi-Fi debug shell](features/wifi-debug-shell.md) |

*Wireless, USB, lenses and the hot shoe.*

## Camera and firmware

| can we… | answer | page |
|---|---|---|
| see the shutter count? | **Stock.** The camera keeps it as counter R on a hidden maintenance page. The `sdk dbgall` command of the stock [Wi-Fi debug shell](features/wifi-debug-shell.md) prints that page, read in the firmware but not yet tried on a camera. | [Shutter](hardware/shutter.md#shutter-count-and-the-other-counters) |
| run our own code on the camera? | **Works.** After one flash, small programs load from the card at start-up, and they can be written in C. | [Card mods](features/card-mods.md), [C mod kit](features/c-kit.md) |
| play Doom? | **Works in test firmware**, at about 16 to 20 frames a second. | [Doom](features/doom.md) |
| run OM-5 II software on an E-M5 III? | **Works in test firmware.** Our test firmware, XF2, is the OM-5 II 1.1 software running on the E-M5 III. The page lists the few hardware differences that mattered. We don't share test builds. | [E-M5 III and OM-5 II](bodies/em5iii-and-om5ii.md) |
| recover a camera after a bad flash? | **Usually.** Holding OK at power-on starts a card updater below the main program. A power cut while the main program is written is the dangerous moment. | [Recovery](firmware/recovery.md) |
| do any of this on another body? | **Partly.** The notes hold to different degrees on 24 other cameras. | [Cameras](bodies/cameras.md) |
| remap buttons beyond the stock options? | **Not studied.** | |
| unlock more menu languages? | **Not studied.** | |

*Code, recovery and other bodies.*

## Sources and dates

Each answer summarises the page it links to, as that page stood on 2026-12-10. The evidence and its dates are in the
footnotes of each linked page.

## History

- First version, 2026-12-10.

