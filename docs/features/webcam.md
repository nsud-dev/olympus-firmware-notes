# USB webcam

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-23.*

The E-M5 III has no webcam mode in its own firmware.[^fw1] Ours has worked as a USB webcam while running XF2, our
[test firmware](../guides/before-you-start.md#test-firmware) that runs the OM-5 II 1.1 software on the E-M5 III.
The webcam mode was the OM-5 II's own.[^cam4] We don't share test builds.

Before that, we tried to add a webcam mode to firmware based on the stock 1.7 software, with the OM-5's as the model.
That port streamed a small fixed test picture but never the live view, and it is parked.[^cam3][^pol1]

The OM-5 turns up on a computer as an ordinary webcam, with no driver to install.[^fw1] The older E-M5 II could be used
as a webcam too, through Olympus's OM-D Webcam software on a computer rather than a webcam mode of its own. The E-M5 III
was not on that software's list,[^ext1] and Imaging Resource reported that this was because it can't be tethered.[^ext2]
A webcam mode was the first feature this project tried to bring over from another camera.

## Summary

- The stock E-M5 III can't act as a USB webcam. Its USB code covers file transfer and remote control only.[^fw1]
- The OM-5 II's webcam mode worked on our E-M5 III using XF2 test firmware.[^cam4]
- Our port to stock-based firmware made the E-M5 III appear to a computer as a webcam and stream a fixed 160 × 120
  test picture, paced at 21.6 frames per second.[^cam3]
- The port's only live view test delivered no frames. The likely cause is that the camera leaves shooting mode when USB
  is connected.[^cam3][^inf2] Changing that would be a large job, so the port is parked.[^pol1]
- The Wi-Fi remote live view could feed a virtual webcam on the computer without any firmware change. It has not been
  tried.[^inf1]

## Running the OM-5 II's webcam mode

USB did nothing at first under XF2, because the test firmware wasn't talking to the E-M5 III's
[I/O expander](../bodies/em5iii-and-om5ii.md#usb-c-and-the-io-expander), the chip that reports the cable. A build that
fixed this, and also skipped a check that ignored the cable, made USB work, including the webcam mode.[^cam4] We haven't
tested whether the second change is needed. The record of that run says only that the mode worked. It doesn't
give the computer, the picture size, the frame rate, how long it ran or whether the sound was checked.

The result shows that the E-M5 III's hardware can run a webcam mode, and suggests that what the stock camera lacks is
software.[^inf3] That fits the [USB controller](../hardware/usb.md#controller), which is the same on the E-M5 III, the
OM-5 and the OM-5 II. The drivers differ.[^fw1]

## Starting point

None of the hidden USB modes we tried, using test firmware based on the stock 1.7 software, gave a way to a live
picture.

- The camera control mode (`camecon`) has no working USB product ID in the stock firmware.[^fw1] Once we gave it
  `0x130`, a computer saw it, but it answered every command with "not supported".[^cam1]
- An orphaned mode of the Picture Transfer Protocol (PTP), mode 6, does file and remote operations only.[^cam1]
- There are no OM-D live-view operations (`0x948x`).[^cam1][^fw1]

See also: [USB](../hardware/usb.md).

## The OM-5 webcam

The port took the OM-5 1.2 as its donor. Its webcam speaks USB Video Class (UVC) 1.0, the standard webcam protocol, and
sends Motion JPEG (MJPEG) at 1280 × 720 and 29.97 or 25 fps.[^fw1]

- Video goes out on isochronous endpoint `0x85` (3 × 1024).[^fw1]
- Sound is USB Audio Class (UAC) 1, stereo at 48 kHz, on endpoint `0x86`.[^fw1]
- The link protocol is `LINK_PROTOCOL_WEB_CAMERA = 8`, and the product ID (PID) is `0x139`.[^fw1]
- The frames come from the movie recorder (MVR) through a ring of 6 slots.[^fw1]

## Streaming over bulk

Webcams normally stream with isochronous transfers, while files go over bulk transfers. The E-M5 III's DWC3 USB driver
has no isochronous path. So the tests streamed over bulk IN endpoint `0x86`, which UVC allows.[^fw1]

## Tests and results

These are the tests of the port, on firmware based on the stock 1.7 software. Tests 2 to 2d were built with another
tool. We reviewed them and checked the bytes.

| test | what | result |
|---|---|---|
| webcam test 1 | PID `0x139` and a UVC configuration descriptor, through a wrapper | **passed**. The Mac lists a UVC camera.[^cam3] |
| tests 2, 2b and 2c | probe and commit, SET_INTERFACE, bulk stream of a fixed 160 × 120 JPEG. 2b fixes the status mask. 2c ends the transfer on reset. | **2c passed**. The test picture comes over UVC and survives a replug.[^cam3] We have no camera result for 2 or 2b. |
| test 2d | pacing with a native 34 ms timer | 21.6 fps[^cam3] |
| live view test (named live-view 2) | the native movie USB output, 320 × 240 JPEG | **failed**. Photo Booth opened the stream but got no frames, and the camera showed "One moment..." throughout.[^cam3] |

*The webcam tests on our E-M5 III and their results.*

The test picture appeared only after the camera was switched to movie mode. We don't know why.[^cam3]

After Photo Booth was restarted or the Mac had slept, the picture came back only when the camera was deselected and
selected again.[^cam3] For the restart, the Mac's log points to the computer, because Photo Booth never called
`startStream` when it was reopened.[^cam2] The sleep case was not traced.

Review found three bugs in the test code.[^fw4] The DEPEVT status mask treated a normal completion as an error (fixed
in 2b), and a reset or disconnect skipped EndTransfer (fixed in 2c). The third was in the pacing, described below.

See also: [Gotchas](../reference/gotchas.md#webcam).

## Timing

Test 2c sent each frame as soon as the last one finished. On the first open the Mac decoded 3,708 frames in about 1.5
seconds, roughly 2,400 a second. The same log counts 12,014 packets and drops 8,306 of them as
`MissingFIDFlip`.[^cam2] Test 2d paced the stream with the camera's own timer. We have no log from 2d, so we don't know
whether pacing cured the drops.

- The firmware clock counts in 1 µs steps.[^fw1]
- The timer create call takes milliseconds.[^fw1]
- In test 2d, a native periodic timer of type 128 sends USB message `0x03fe0001`, which reaches a detour in the USB
  worker.[^fw4]
- A 34 ms timer should give about 29 fps. The 21.6 fps measured fits a bug in 2d, whose minimum gap between frames
  equalled the timer period, so a tick that came slightly early was skipped.[^inf4] The live view test lowered the gap
  to 30 ms, but it never showed a picture, so the effect wasn't measured.

## Why live view failed

This section is about our parked port to stock-based 1.7 firmware. The OM-5 II's own webcam mode
[worked on the same camera](#running-the-om-5-iis-webcam-mode) using XF2 test firmware.

The live-view test switched on the movie recorder's own USB picture output and added the missing code to collect its
frames.[^fw4] No frames came. With USB connected, the camera showed "One moment...", as it had in every earlier test of
the port.[^cam3] We take that to mean it had left shooting mode, so the sensor, live view and movie recorder weren't
running.[^inf2] The fixed test picture was stored in our code, so it didn't need them.[^fw4] It still appeared
only after the camera was switched to movie mode, which we can't explain. We have not traced any of this in the
firmware. Two other causes were never ruled out. The JPEG encoder may not be able to write to the
memory we gave it, or the movie recorder may never have called the code we added.[^fw4]

If the camera did leave shooting mode, the port would need it to stay there while USB is connected. That is large work on
the user interface and its states. XF2 doesn't show how to do it in the port, because XF2 uses the OM-5 II's own USB
driver, movie recorder and menus.[^inf3]

Without a firmware change, the Wi-Fi live view (OI.Share `remocon`) could feed a virtual webcam on the Mac.[^inf1]

## Other cameras

*Also on the OM-5, OM-5 II, OM-3 and OM-1 II. Not on most other cameras. [All cameras](../bodies/cameras.md).*

The OM-5, OM-5 II, OM-3 and OM-1 II have a webcam mode. The E-M1 III, OM-1, PEN-F, E-M5 II and E-M5 III do not. UVC
interface descriptors (video control and streaming) are in block0 of the OM-5 1.2, the OM-5 II 1.1 and the
OM-1 II 1.3, with `WEB_CAMERA` strings.[^fw2] The OM-3 1.1 has the UVC video control descriptor too.[^fw5] The
E-M1 III 1.6, OM-1 1.9 and PEN-F 3.1 have neither the descriptors nor the strings.[^fw2] The E-M1 III and E-M5 II were
on the list for Olympus's OM-D Webcam software, which works from the computer.[^ext1] We have not checked how it gets
its picture.

The E-M5 II 4.1 has no UVC descriptors, the same as the PEN-F. Its PC tether code (`camecon`) is present.[^fw3] See
[older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

See also: [Camera comparison](../bodies/comparison.md#our-features-on-the-other-bodies).

## Further reading

- [USB](../hardware/usb.md) covers the camera's USB modes.
- [E-M5 III and OM-5 II compared](../bodies/em5iii-and-om5ii.md) covers what else worked using XF2 test firmware.

## Address reference

E-M5 III 1.7 addresses unless the OM-5 is named. The port is parked, and its block of unused firmware address space
stays set aside.[^pol1] Functions are block0 addresses (base `0x60021020`).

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
[^cam2]: From a summary of the Mac's log `uvc.log` with test 2c on our E-M5 III, 2026-10-20. The log itself is not in our records.
[^cam3]: Seen on our E-M5 III in the webcam tests, using test firmware based on the stock 1.7 software, 2026-10-19 and 2026-10-20.
[^cam4]: Seen on our E-M5 III using XF2 test firmware, 2026-11-23.
[^fw1]: Read in the firmware.
[^fw2]: Read in the firmware, 2026-11-20.
[^fw3]: Read in the firmware, 2026-11-21.
[^fw4]: Read in the test code, 2026-10-20.
[^fw5]: Read in the firmware, 2026-11-24.
[^inf1]: Inferred, not tried.
[^inf2]: Inferred from the camera's screen and the missing frames in the webcam tests, 2026-10-20. Not traced in the firmware.
[^inf3]: Inferred from the XF2 result and from comparing the USB code of the E-M5 III 1.7, OM-5 1.2 and OM-5 II 1.1.
[^inf4]: Predicted from the test code before the run, and the measured rate fits, 2026-10-20.
[^ext1]: [Olympus OM-D Webcam Beta](https://my.omsystem.com/blog/b/photography-journal_en/posts/om_2d00_d-webcam-beta) (2020), which lists the E-M1X, E-M1, E-M1 II, E-M1 III and E-M5 II. Checked 2026-12-23.
[^ext2]: Imaging Resource, [1 July 2020](https://www.imaging-resource.com/news/2020/07/01/olympus-announces-free-webcam-software-for-select-om-d-cameras). Checked 2026-12-23.

## History

- 2026-12-23: added the XF2 result, which this page had left out. Earlier versions also said we had seen the camera
  switch its shooting pipeline off when USB is connected. We saw the "One moment..." screen and no frames, and inferred
  the rest. They also put the missing picture after a sleep down to the computer, which we had not traced.

