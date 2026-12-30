# E-M5 III and OM-5 II compared

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

*Other camera pages: which features each body has in [Camera comparison](comparison.md), whether these notes hold on your camera in [Cameras](cameras.md), which bodies share code in [Firmware source lineage](lineage.md), how the firmware grew in [Firmware history](firmware-history.md) and the hardware the E-M5 III, OM-5 and OM-5 II share in [E-M5 III family hardware](om5-family-hardware.md).*

The E-M5 Mark III, the OM-5 and the OM-5 Mark II look like three generations, but their firmware treats them as one
platform. All three programs expect the same processor, image engine and sensor on nearly the same board. The software
grew newer menus and features with each body, while the hardware changed in only a few places.

We know this in more detail than a desk comparison can give, because our XF2 test firmware is the OM-5 II 1.1 software running on the E-M5 III
and has run on our E-M5 III since late November 2026. Several of the real differences showed up as something that didn't
work at first. Others we have only read in the code. This page collects both and what they taught us. It is research
notes, and it doesn't describe how to build or install such firmware.

Much of this applies to the rest of the range too. If you have looked inside another body and seen the same parts, or
different ones, additions are welcome.

## Summary

- The three bodies are one platform. The OM-5's low-level board code matches the E-M5 III's almost function for function,
  and the OM-5 II keeps most of it, with new drivers for the parts that changed.[^fw1]
- The real hardware changes are few. The OM-5 II has a different Wi-Fi and Bluetooth module, USB-C with a new I/O
  expander, a newer motion sensor, a changed flash shoe start-up and a different dial set-up.[^fw1][^fw2][^cam1]
- Four of the changes were found by a symptom. Wi-Fi, USB, the level gauge and the flash each failed first on our camera,
  then worked once the E-M5 III's own part was served the way it expects.[^cam1]
- Shooting, menus, the image engine, autofocus and the stabiliser needed no change.[^cam1]
- A few things stay open. The phone app link drops after a while in some set-ups.[^cam1]

| area | E-M5 III | OM-5 II | what it meant on our camera |
|---|---|---|---|
| processor, image engine, sensor | as OM-5 | as OM-5 | no change needed[^cam1] |
| Wi-Fi and Bluetooth module | Cypress CYW43455 | Cypress CYW43439 | the wireless side has to be the one written for the older module[^fw1][^cam1] |
| USB | micro-USB | USB-C, new I/O expander | the E-M5 III's expander needs its own driver[^fw1][^cam1] |
| motion sensor | ST chip id 0x6a | ST chip id 0x70 | the level gauge stays off until the older chip is accepted[^fw1][^cam1] |
| flash shoe | E-M5 III start-up | changed start-up | an FL-LM3 is not seen until the shoe is started the E-M5 III way[^cam1] |
| dial set-up | three dial counters | two | one counter fewer to read[^fw2] |
| picture block | fits | 1 MB larger than the E-M5 III's slot | too big as a block, but the pictures in it would fit. The end of the block is empty padding[^fw1] |
| factory calibration | 117 records | 125 records | from the code, not a camera test: records are matched by id and count, so none are misread. The audio trims and eight extra records would start from defaults[^fw3] |
| settings layout | its own | its own | settings start from defaults when switching[^fw1] |

*The differences that matter, and what each one meant in practice.*

## One platform

The quickest way to see how close two bodies are is to pair up their functions and compare the code with addresses
masked out. The driver for the power block shows it well. All 41 of its functions in the E-M5 III pair one to one with
the OM-5's, and 40 of the OM-5's 41 have an exact twin in the OM-5 II.[^fw1] Other drivers changed more. The OM-5 and
OM-5 II set up the SD card slot's pins differently from the E-M5 III, and the OM-5 II has new code for its I/O expander,
Wi-Fi module and motion sensor.[^fw1]

We also compared the chip-id checks, board-byte branches and calibration reads of the E-M5 III and OM-5 II. We found no
other chip-id mismatch in the calls we could resolve, but the lamp, grip and HDMI code did change. The board identity
byte is read at 19 places in each program, all twins, and our camera's value takes the same path in both.[^fw2]

## Wi-Fi and Bluetooth

The OM-5 II moved to a newer wireless module, the Cypress CYW43439. Its Linux side only carries firmware for that chip,
and the E-M5 III has the older CYW43455. So the wireless side has to be the one written for the older module, which
the OM-5 uses. The main program talks to the wireless side in the same way in both, so the two fit together.[^fw1]

With that in place, Wi-Fi joins, Bluetooth pairs and the phone app connects and browses pictures. The app also checks
which camera it is talking to, and it carried on past the Wi-Fi join only once the camera reported itself as an
E-M5 III.[^cam1][^inf1]

The E-M5 III's own wireless programs are not a substitute. They speak a different message set to the main program,
and the same command number means a factory command on one and a heartbeat on the other.[^fw1]

## USB-C and the I/O expander

The OM-5 II's USB-C socket comes with a new I/O expander chip and a rewritten driver for it. The OM-5's expander driver
is the E-M5 III's own, all 56 functions. The OM-5 II keeps only 11 of them.[^fw1]

So the E-M5 III's expander needs its own driver. The first attempt copied the driver module but missed one small
function, the one that builds each message. Calls to it reached a look-alike routine for the new chip, which filled a
different buffer. Every message to the expander went out empty. We had three symptoms that looked unrelated: no way into
the updater with the OK button, no USB, and a reset when Wi-Fi started. With the missing function in place, the OK button
and USB worked, including the USB webcam mode, and the resets stopped. That build also changed two related checks, one
for the OK button and one for the USB cable, so we haven't tested this fix alone. Wi-Fi still needed its module's own
software before it could connect.[^cam1][^fw1] [I/O expander driver swap](expander-driver-swap.md) tells how we found the
missing function.

The lesson is general. When you move a driver between programs, list every function it calls, not only the ones in
its own address range. A look-alike in the host program can answer the call and fail silently.

## Motion sensor and level gauge

The OM-5 II uses a newer ST motion sensor. Its driver checks the chip's id and accepts only the new chip's value, 0x70.
The E-M5 III's chip answers 0x6a, so the driver logs a mismatch and stops, and the level gauge never appears. Accepting
the older chip, with its own start-up value, brings the gauge back. The data registers are the same in both chips.[^fw1][^cam1]

## Flash shoe

The FL-LM3 clip-on flash was not seen at first, although it works on the stock E-M5 III firmware.[^cam2] The OM-5 II
starts the shoe's pins differently. Starting them the E-M5 III way made the flash fire. It now works first time. An early
need to wiggle the flash was most likely dirty contacts.[^cam1]

## What works

Most of the camera needs nothing. On our E-M5 III with the test firmware, these all work:[^cam1]

- shooting, the menus and playback
- the image engine
- autofocus and subject tracking
- the stabiliser, including IS Level and the S-OVF simulated optical viewfinder view
- Wi-Fi, Bluetooth pairing and the phone app
- USB, including webcam mode
- the level gauge
- the FL-LM3 flash
- updating firmware from the card with OK held at power-on

## Open questions

- In some set-ups the phone app drops after about 50 seconds. The camera sends no web traffic before the drop, so the
  app decides before any web request.[^cam1][^inf1]
- Whether the lamps, the grip inputs and HDMI behave the same. Their code changed in the OM-5 II and has not been
  tested on our camera.[^fw2]

## Further reading

- [Camera comparison](comparison.md): the whole range side by side.
- [Firmware history](firmware-history.md): how the code was carried from body to body.
- [Settings map E-M5 III ↔ OM-5 II](settings-map-om5ii.md): how the settings line up.
- [Small devices](../hardware/small-devices.md): the motion sensor and other small chips.
- [Mod catalogue](../features/mods-catalogue.md): the card mods that run on our test firmware.

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the E-M5 III 1.7, OM-5 1.2 and OM-5 II 1.1 firmware, 2026-11-23 to 2026-11-30.
[^fw2]: From our board comparison of the three firmware versions, 2026-11-29.
[^fw3]: Read in the E-M5 III 1.7 and OM-5 II 1.1 firmware, 2026-12-24.
[^cam1]: Seen on our E-M5 III using XF2 test firmware, 2026-11-23 to 2026-12-06.
[^cam2]: Reported from use on our E-M5 III with stock firmware, 2026-11-28. We have no log.
[^inf1]: Inferred from the camera's logs, 2026-11-30.

## History

- At first we thought the expander's debug console code was driver code. It only prints. Corrected on 2026-11-23.
- 2026-12-24: corrected. The calibration records are matched by id and count, so their position causes no misreading.
- 2026-12-29: we had written that every difference showed up as a fault on our camera. Four did, and others are only read in
  the code.
- 2026-12-29: corrected. The SD card slot is not set up the same way on all three bodies, and the 40 exact twins in the
  power block are between the OM-5 and OM-5 II. We had also credited the expander fix alone for the three symptoms, but
  that build had two other changes.

