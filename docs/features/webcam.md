# USB webcam

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-11.*

Plug an OM-5 into a computer and it turns up as an ordinary webcam, with no driver to install. The older E-M5 II could
be used as a webcam too, through Olympus's OM-D Webcam software on a computer rather than a webcam mode of its own. The
E-M5 III was not on that software's list,[^ext1] which is why a webcam mode was the first feature this project tried to
bring over.

Our E-M5 III now introduces itself to a computer as a webcam, streams a small picture of its own and copes with being
unplugged and plugged back in. What it won't do is stream the real live view, because the camera switches its shooting
pipeline off whenever USB is connected.[^cam3] Changing that would be a large job, so the work is parked, with a block
of unused firmware address space set aside for it (see [Address reference](#address-reference)).[^pol1]

A webcam speaks the USB Video Class (UVC), and its sound uses the USB Audio Class (UAC). Webcams normally stream with
isochronous ("iso") transfers, while files go over bulk transfers. MVR is the camera's movie recorder module, and the
product ID (PID) is how the computer tells what kind of USB device it is looking at.

## Summary

- The OM-5 has a webcam mode. It streams Motion JPEG at 1280 × 720 with stereo sound over the standard webcam protocol,
  so computers need no driver.[^fw1]
- The E-M5 III never had one. Its USB code covers file transfer and remote control only.[^cam1]
- Our tests made the E-M5 III appear to a computer as a webcam and stream a fixed 160 × 120 test picture of its own,
  paced at 21.6 frames per second.[^cam3]
- Streaming the real live view failed, because the camera switches its shooting pipeline off while USB is connected.
  Fixing that would be a large change, so the work is parked.[^cam3][^pol1]
- The Wi-Fi remote live view could feed a virtual webcam on the computer without any firmware change. It has not been
  tried.[^inf1]

## Starting point

The E-M5 III never had USB webcam support, so it has to be ported.[^cam1]

- camecon (PID `0x130`) has no command handler.[^cam1]
- The orphaned PTP mode 6 does file and remote operations only.[^cam1]
- There are no OM-D live-view operations (`0x948x`).[^cam1]

See also: [USB](../hardware/usb.md).

## The OM-5 webcam

The donor is the OM-5 1.2. Its native webcam is UVC 1.0, sending Motion JPEG (MJPEG) at 1280 × 720 and 29.97 or
25 fps.[^fw1] It uses the standard webcam protocol, so computers need no driver. Because the frames come from the movie
recorder, the picture matches what the camera would record.

- Video goes out on isochronous endpoint `0x85` (3 × 1024).[^fw1]
- Sound is UAC1 stereo at 48 kHz on endpoint `0x86`.[^fw1]
- The link protocol is `LINK_PROTOCOL_WEB_CAMERA = 8`, and the PID is `0x139`.[^fw1]
- The frames come from the movie recorder through a ring of 6 slots.[^fw1]

## Streaming over bulk

The E-M5 III's DWC3 USB driver has no isochronous path. So the tests streamed over bulk IN endpoint `0x86`, which UVC
allows.[^fw1]

## Tests and results

Tests 2 to 2d were built with another tool. We reviewed them and checked the bytes.

| test | what | result |
|---|---|---|
| webcam test 1 | PID `0x139` and a UVC configuration descriptor, through a wrapper | **passed**. The Mac lists a UVC camera.[^cam3] |
| tests 2, 2b and 2c | probe and commit, SET_INTERFACE, bulk stream of a fixed 160 × 120 JPEG. 2b fixes the status mask. 2c ends the transfer on reset. | **2c passed**. The camera's own picture comes over UVC and survives a replug.[^cam3] |
| test 2d | pacing with a native 34 ms timer | 21.6 fps[^cam3] |
| live-view test 2 | the native movie USB output, 320 × 240 JPEG | **failed**. Photo Booth froze, and the camera shows "One moment...". The USB-connected state turns the shooting pipeline off.[^cam3] |

*The webcam tests on our E-M5 III and their results.*

Most of what went wrong on the computer side, such as a black picture after reopening an app, was the computer
waiting for the camera to start again. It was not a camera fault. The host log shows what the Mac did.[^cam2]

- On the first open the camera streams unpaced, at about 2,400 fps. Many packets are dropped as `MissingFIDFlip`.
- When Photo Booth is reopened, the host never calls startStream. So the black picture is on the host side.
- An app restart or a sleep needs the camera deselected and reselected.
- The picture appeared only in movie mode.

Review found three bugs, which were then fixed.[^cam3] They were the DEPEVT status mask, the missing EndTransfer on
reset or disconnect, and the pacing gate, which has to equal the period.

See also: [Gotchas](../reference/gotchas.md).

## Timing

Without proper pacing, the camera sent far too many frames and the computer dropped most of them. Test 2d paced the
stream with the camera's own timer.

- The firmware clock counts in 1 µs steps.[^fw1]
- The timer create call takes milliseconds.[^fw1]
- In test 2d, a native periodic timer of type 128 sends USB message `0x03fe0001`, which reaches a detour in the USB
    worker.[^fw1]

## What a fix would need

A fix would need the camera to stay in shooting mode while USB is connected. That is large work on the user interface
and its states. The best states flashed so far are test 2d and test 2c.[^cam3]

Without a firmware change, the Wi-Fi live view (OI.Share `remocon`) could feed a virtual webcam on the Mac.[^inf1]

## Other cameras

*Also on the OM-5, OM-5 II, OM-3 and OM-1 II. Not on most other cameras. [All cameras](../bodies/cameras.md).*

The OM-5, OM-5 II and OM-1 II have a webcam mode. The E-M1 III, OM-1, PEN-F, E-M5 II and E-M5 III do not. UVC
interface descriptors (video control and streaming) are in block0 of the OM-5 1.2, the OM-5 II 1.1 and the
OM-1 II 1.3, with `WEB_CAMERA` strings.[^fw2] The E-M1 III 1.6, OM-1 1.9 and PEN-F 3.1 have neither. Any webcam use
on those goes another way, which has not been checked.[^fw2]

The E-M5 II 4.1 has no UVC descriptors, the same as the PEN-F. Its PC tether code (`camecon`) is present.[^fw3] See
[older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

See also: [Camera comparison](../bodies/comparison.md#our-features-on-the-other-bodies).

## Further reading

- [USB](../hardware/usb.md) covers the camera's USB modes.

## Address reference

E-M5 III 1.7 addresses unless the OM-5 is named. Functions are block0 addresses (base `0x60021020`).

| item | address |
|---|---|
| reserved for the webcam (lower section 9) | `0x613bb000` to `0x613d4000` |
| test 1 descriptor wrapper | `0x613bb000` |
| clock, 1 µs | `0x60022e5c` |
| timer create | `0x6006be97` |
| USB worker detour (test 2d) | `0x60c2e2d6` |

*E-M5 III addresses used by the webcam tests.*

| item | address |
|---|---|
| UVC descriptors | `0x60f76da4` |
| descriptor builder | `0x60cdb87f` |
| movie recorder frame ring | `0x60ce02cb`, `0x60ce0304`, `0x60ce0374` |

*OM-5 1.2 webcam addresses.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^pol1]: Project decision, 2026-10-20.
[^cam1]: Seen on our E-M5 III in USB tests 1 to 4.
[^cam2]: Seen on our E-M5 III, host log `uvc.log`, 2026-10-20.
[^cam3]: Seen on our E-M5 III.
[^fw1]: Read in the firmware.
[^fw2]: Read in the firmware, 2026-11-20.
[^fw3]: Read in the firmware, 2026-11-21.
[^inf1]: Inferred, not tried.
[^ext1]: Olympus OM-D Webcam Beta (2020), supported bodies E-M1X, E-M1, E-M1 II, E-M1 III and E-M5 II, as announced in July 2020.

