# USB

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

Can an E-M5 III work as a USB webcam? Ours did. You do have to be a little careful about which firmware
we were running when it did, though.

With its own firmware the E-M5 III offers Storage, MTP (Media Transfer Protocol) and PCM Recorder, for use
with an audio recorder.[^ext1] The OM-5 has the same USB controller and a webcam mode using USB Video Class
(UVC). So in October 2026 we tried adding a mode like the OM-5's to the E-M5 III's 1.7 firmware. We got a
small, fixed picture across. We never got live view. That [webcam project](../features/webcam.md) is parked.[^cam3]

Webcam mode worked in November, on the very same camera. By then we were running the OM-5 **II**'s own
webcam mode under [XF2 test firmware](../guides/before-you-start.md#test-firmware).[^cam2]

## Summary

- The E-M5 III, OM-5 and E-M1 III have the same Synopsys USB controller at the same address, so the difference is in the
  driver. The E-M5 III driver lacks the usual video transfer code.[^fw1]
- Video normally uses isochronous transfers, which the stock E-M5 III driver lacks. The OM-5 has video and audio classes.[^fw1]
- Each mode reports a product ID (PID) under the Olympus vendor ID (VID). Some share a PID.[^cam1][^fw1]
- We found no hidden tethered live view to unlock. The PTP operations other OM-D bodies use for live view and capture
  are not in the E-M5 III's firmware.[^fw3] That leaves open a workaround or new code, and we have built neither.
- A USB firmware update can't rescue a camera that won't start, because the main program has to start the update
  itself.[^fw1]

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III and E-M1X. Mostly the same on the E-PL7 and E-P5. The E-PL7 uses a different USB controller with another register layout, not the Synopsys DWC3 of the E-M5 III. [All cameras](../bodies/cameras.md).*

## Controller

The USB controller is a Synopsys DWC3 (DWC_usb3). It sits at the same address on the E-M5 III, OM-5, OM-5 II and
E-M1 III, so the hardware is not what separates them.[^fw1] To see why one can stream video and another can't, we have to
look at the driver. The E-P5 and E-PL7 are a different case. Neither has that controller.

For copying files there's a bulk endpoint in each direction, OUT `0x05` and IN `0x86`. The E-M5 III also
has the control endpoint EP0 and lists interrupt endpoint `0x83`.[^fw1]

A webcam usually sends its pictures at regular intervals using what's called an *isochronous* transfer.
The stock E-M5 III driver has no code for that. You can send video over bulk USB, as we did with the fixed
picture, but that still leaves you with the problem of getting a fresh picture to send.[^cam3]

The OM-5 has the isochronous path and the video and audio classes (UVC and UAC). We counted about 78 extra
functions, roughly 22 KB, across the USB code as a whole.[^fw1]

The OM-5 and E-M1 III also have USB-C power delivery code and registers. The E-M5 III, with its micro-USB port, never
touches them.[^fw1] The OM-5 has a micro-USB port too, so we think its copy is inherited from the E-M1 III. The OM-5 II adds the
USB-C hardware.

## USB modes

As far as the computer is concerned, changing a menu setting can give you a different USB device. The vendor ID
(VID) stays the same, `0x07b4` for Olympus. The product ID (PID) can change.[^cam1]

You can get quite misleading results this way. With a PID we supplied in test firmware,
gphoto2 on the computer listed our E-M5 III as an Olympus E-M1. That didn't get us very far with camera control.[^cam1]

| mode | PID | notes |
|---|---|---|
| Storage | `0x012e` | |
| MTP | `0x012f` | the firmware gives its print class the same PID[^fw1] |
| camera control (camecon) | `0x0130` | the stock firmware gives it the junk PID `0xf102`.[^fw1] With `0x0130` set by our test firmware gphoto2 lists it as "Olympus E-M1", and every PTP operation returns `0x2005`.[^cam1] |
| PCM Recorder | — | listed in the connection menu[^ext1] |
| hidden USB Mode value 1 (icon-only in the menu table below) | `0x0132` | a HID PC remote (zoom frame, AFL), not tethering[^cam1] |
| OM-5 webcam | `0x0139` | UVC. We made the E-M5 III announce it in our first webcam test.[^cam1] |

*USB modes and the PID each one reports. The stock E-M5 III has no webcam mode.*

### From menu choice to device

There are several numbers in play here. The firmware calls its USB classes TPC. Follow a menu choice through the code and it goes like this.[^fw1]

1. The menu value is stored as an internal setting.
2. It is turned into a TPC class.
3. The TPC class picks a PID.
4. The PID picks a configuration descriptor.

In the stock code, TPC class 7 (camecon) and class 6 both fall through to the same default PID, `0xf102`.[^fw1]

### Mode tables

The camera numbers the menu choices and the internal classes separately.

| table | entries |
|---|---|
| USB Mode menu options | Auto 255, Storage 0, MTP 4, icon-only 1, Print 2, PCM Recorder 6[^fix1] |
| debug console `usb tpc` | storage 0, mtp 4, camecon 7, print 1, pcmlink 8 |

*USB Mode menu values and the classes listed by the debug console.[^fw1]*

Take Print. It's 2 in the menu and 1 in the console's list of classes. Look up 1 in the menu table instead
and you're looking at the option with just an icon. That's the hidden PC remote from the first table.

The manual doesn't list the icon-only or Print options among the connection choices.[^ext1]

## Tethering

Tethering uses numbered requests in the Picture Transfer Protocol (PTP). It would have been nice to find a tethered live view already in the firmware, waiting to be switched on. We didn't. Other
OM-D bodies use PTP operations in the `0x948x` range for live view and capture, and none of them are in the E-M5 III's
firmware.[^fw3]

Their absence doesn't rule out a workaround or new code. The firmware still has camera-control tasks, one of them with a
name that suggests live view, but we found no working route to them.[^fw1]

- The firmware has a DeviceInfo list that no stock USB mode uses. Its vendor operations include values in the ranges `0x9116` to `0x9125`
  and `0x902c` to `0x902f`.[^fw3]
- The PTP responder registers two vendor operations of its own, gated on a session flag. `0x94b5` receives a console
  line and runs it or posts it to the user shell. `0x94b6` returns the captured output. This is a lead only, because USB
  work is parked.[^fw2]

## Firmware update over USB

A USB firmware update sounds like a way back for a camera that won't start. The main program has to start the update
itself, though, so it is not an independent rescue path.[^fw1]

## Tools

On our Mac (macOS 15 or later) we used `system_profiler SPUSBHostDataType` to list devices. The older `SPUSBDataType` came back
empty.[^cam1] Look for vendor `0x07b4` and compare the product ID with the table above.

## Further reading

- [USB webcam](../features/webcam.md) describes the webcam tests.
- [Recovery](../firmware/recovery.md) explains why USB updates are no rescue for a camera that will not start.

## Address reference

E-M5 III 1.7 addresses unless another camera is named. Functions are block0 addresses (base `0x60021020`).

| item | address |
|---|---|
| DWC3 controller base | `0x98f0c000` |
| GCTL, DCFG, DCTL, DSTS | base + `0xc110`, `0xc700`, `0xc704`, `0xc70c` |
| DEPCMD for endpoint n | base + `0xc80c` + 16n |
| USB-C power delivery registers (OM-5, E-M1 III) | `0x98f10044` to `0x98f1004c` |
| OM-5 isochronous and UVC/UAC code | `0x60cd0000` to `0x60ce9000` (OM-5) |

*Controller and registers.*

| item | address |
|---|---|
| internal USB mode setting | `0x621de554`, written at `0x60c56ccc` |
| TPC class selection (api_comm) | `0x602d78b0`, `0x602d79b7` |
| PID selection (TPC_ON switch) | `0x6129ece5` |
| configuration descriptor dispatcher | `0x60c31082`, `0x60c31090` |
| USB Mode options, first of six 12-byte records | `0x61074fe4`[^fix1] |
| debug console `usb tpc` table | `0x60e5c868` |
| PTP mode index | `0x6235a002` |
| PTP vendor operation gate flag | `0x62358c58` |
| orphaned DeviceInfo list 6 | `0x613ae1f6` |
| `start_usb_firmup` | `0x609ee601` |

*Functions, tables and variables.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware.
[^fw2]: Read in the firmware, 2026-11-05.
[^fw3]: Read in the firmware, 2026-10-19: the PTP operation lists and the code that uses them.
[^cam1]: Seen on our E-M5 III. We used modified 1.7 firmware for the tests with `0x0130`, `0x0132` and `0x0139`.
[^cam2]: Seen on our E-M5 III running OM-5 II 1.1 XF2 test firmware, 2026-11-23.
[^cam3]: Seen on our E-M5 III in tests based on stock 1.7, 2026-10-19 and 2026-10-20.
[^fix1]: Corrected 2026-12-29 from the records in the 1.7 firmware. See [History](#history).
[^ext1]: [E-M5 Mark III manual](https://download.omsystem.com/pages/inst/em5m3/manual_em5m3_ENU.pdf#page=208), pp. 151 and 208.
    Checked 2026-12-29.

## History

- 2026-12-30: We said the camera called itself an E-M1. That was the name gphoto2 gave the product ID.[^cam1]

- 2026-12-29: we left out the interrupt endpoint when describing the driver, and counted the extra USB code as webcam code.

- 2026-12-29: the USB Mode values were paired with the wrong options. Each option had the value of the one after it, and
  the table's address, given as `0x61074fd2`, was inside the list before it.
- 2026-12-29: we said every mode has its own PID, and listed remote control among the modes the camera offers. Some modes
  share a PID, and the remote control mode is hidden.
- 2026-12-29: we said there was no hidden tethered live view. We found none, which doesn't rule out a workaround.

