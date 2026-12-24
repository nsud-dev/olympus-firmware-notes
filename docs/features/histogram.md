# Histogram

<!-- one page -->
<!-- house style -->

*Last reviewed 2026-12-23.*

The E-M5 III can show two curves on the live histogram. Both measure brightness. When the zoom frame is on,
the second curve tells you about the part of the picture inside it. You can compare a face with the whole scene
without moving the camera.[^fw1]

Try changing the picture mode with the exposure fixed. The histogram can move. Olympus put the pixel counter
in the display controller, where it sees the picture after white balance and the tone curve. A pile of pixels
at the right edge tells you about the rendered picture. To find out whether the sensor clipped, you’d need
the [raw frame](#raw-histogram).[^fw1]

[Jump to the firmware addresses](#address-reference)

<span id="key-points"></span>

## Summary

| On the E-M5 III | Application mode | Driver mode | Measurements |
|---|---|---|---|
| Live view | `0x11` | 1, continuous | Brightness over the main area and the smaller area in turn |
| Picture review after a shot | `0x20` | 3, single shot | Brightness, red, green and blue in four separate requests |

*Histogram modes in firmware 1.7. The application and the driver use different numbers for their modes.[^fw1]*

## Channels

Reading the request that starts the live histogram, you’d expect to see red, green and blue as well.
The firmware supplies the driver with a separate buffer for each colour. You can tell which buffers
it uses by following the selection byte at `0x62105acd`.[^fw1]

| Offset in the driver request | Result buffer | Selection |
|---|---|---|
| `+0x04` | Brightness (Y), main area | 1 |
| `+0x08` | Brightness, smaller area | 5 |
| `+0x0c` | Red | 2 |
| `+0x10` | Green | 3 |
| `+0x14` | Blue | 4 |

*The five buffer addresses as the display driver receives them on the E-M5 III.[^fw1]*

In continuous mode the driver needs both brightness addresses. It starts with selection 1. Each time
a measurement succeeds, the completion routine switches areas and starts the next count. The selection
goes from 1 to 5 and straight back to 1. The driver leaves the colour buffers untouched.[^fw1]

### Picture review

Once you’ve taken a photograph, the camera can go over the same picture as many times as it likes.
The camera makes four single-shot requests, stopping between measurements. For each request the driver
checks the main brightness address first, then red, green and blue.
It takes the first non-zero address and ignores the rest. The smaller area doesn’t enter into it.[^fw1]

Take the live-view request above and change only the driver mode to 3. You’ll get one brightness
histogram. To get red, the address at `+0x04` has to be zero and the one at `+0x0c` has to point to
the red buffer. For green, both the main brightness and red addresses have to be zero, and
`+0x10` must point to the green buffer.[^fw1]

## Display hardware

The controller measures one channel at a time. It groups the pixels by brightness or by the value of
the selected colour. Each group is a *bin*. The result for a bin is the number of pixels in that range.[^fw2]

For red, the driver takes selection 2 and subtracts one. You’ll find 1 in bits 24–25 of `HIST2`
at `+0x248`. Green and blue give 2 and 3. Both brightness measurements use 0. To measure a smaller
area the camera changes the window in `AREA19`–`AREA21`.[^fw2]

### Reading the counts

The driver limits the requested bin count at `0x62105aa0` to the range 32–128. The lower-level
routine `hist_prm_set` also has a case for 256.[^fw2]

| Bin count passed to `hist_prm_set` | `HIST2` bits 0–1 (decimal) |
|---|---|
| 64 | 1 |
| 128 | 2 |
| 256 | 3 |
| All other values, including 32 | 0 |

*Bin count settings in the E-M5 III driver. The default case leaves open which other counts the hardware accepts.[^fw2]*

For a 32-bin request, `hist_get_calc_result` reads 16 consecutive 32-bit words starting at `+0x2c00`.
Each holds two counts, the low half first. The routine caps each count at the value in
bits 16–31 of `+0x64c` and gives it a 32-bit slot in the result buffer. The 16 reads fill 128 bytes
in memory. The routine returns 32, the number of counts it copied.[^fw2]

### Drawing the graph

On the INFO screen the graph fits in a box 266 pixels wide and 50 high. The camera draws its border
with long, thin rectangles. It uses filled rectangles for the bars too. The [emulator trace](../hardware/graphics-pipeline.md#osd-drawing-engine)
shows fills three or four pixels wide. The drawing routine works through 128 positions per pass. Even at three pixels apiece, 128 bars side by side would need 384 pixels.
Neighbouring bars may overlap.[^emu1]

We can follow the counts into memory and see the rectangles the camera draws. We haven’t traced
how Olympus turns those counts into bar heights.

## Live RGB histogram

We wanted to see the red, green and blue curves in the viewfinder before taking the shot.
We tried borrowing the picture review routine every half second. An extra graph appeared on our
E-M5 III and followed the scene for a few seconds. Then the controls stopped responding. Even the
power switch had no effect. Live view carried on.[^cam1]

The review routine waits indefinitely for each result. We couldn’t tell whether it had missed a
completion signal. In the next test we stopped continuous measurement, asked the driver for each
colour separately and put a time limit on the wait. Then we restored the two brightness measurements.
The controls kept working on that run.[^cam1]

The log for a later run gives the bin count as 32. We’d chosen that number in software before the
first measurement. Our code used the first 32 counts for each colour. To fill 128 positions across
the graph it drew the first height four times, the second four times and so on.[^cam3]

### Colours

The first curves looked transparent. We’d used the playback colour numbers on a screen with a
different [palette](../hardware/graphics-pipeline.md#osd-buffers-and-palettes). We suspect that explains
their appearance. When our code picked entries 3, 4 and 5 from the live palette on layer 2, we could
see the curves clearly.[^cam1]

### Status

We gave each channel a strip of its own. The camera kept drawing its usual histogram over the strips. In a later test
the display flickered between our stack of little graphs and one big one. The stock curve was being drawn first and our
graphs painted over it, so we replaced the call that draws the stock curve. That worked in the emulator. On our E-M5
III, using XF2 test firmware on 8 December, it drew the three graphs and the display still flickered, so the change
didn't cure it.[^cam2][^own1] We don't know why yet.

## Raw histogram

To check for clipping at the sensor we could count the samples at each colour site in the
[raw live-view frame](../guides/live-view.md#2-the-raw-frame-in-memory). Sampling only part of the frame
could miss a small highlight. Even a count over the entire frame would describe the live-view exposure,
which can differ from the one the camera uses for the photograph.[^inf1]

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P5 and 18 other cameras. [All cameras](../bodies/cameras.md).*

We found matching per-channel code and names in OM-5 and OM-1 firmware. That alone doesn’t tell us
which graphs each camera offers in live view.[^fw3]

## Address reference

| Function or field | E-M5 III firmware 1.7 |
|---|---|
| Application start and stop | `0x602e611a`, `0x602e638e` |
| Driver start, stop and calculation complete | `0x6018ebbe`, `0x6018ec6f`, `0x6018ec9a` |
| Driver mode and selection bytes | `0x62105acc`, `0x62105acd` |
| Requested bin count | `0x62105aa0` |
| Histogram setup and result | `hist_prm_set` `0x60193f6f`, `hist_get_calc_result` `0x6019450a` |
| Channel selection | Setter `0x60194425`, `HIST2` at `+0x248` bits 24–25 |
| Bin selection | `HIST2` at `+0x248` bits 0–1 |
| Count limit | `+0x64c` bits 16–31 |
| Packed counts | `+0x2c00` onwards, two 16-bit counts per word |
| Live-view INFO graph | `draw_shooting` `0x60e1a3dd` |
| Curve drawing | `draw_Histogram_Parts` `0x60e1ae5b` |
| Filled rectangle | `0x60c8ebd9` |

*Firmware addresses and offsets from the display controller’s channel base.[^fw1][^fw2][^emu1]*

## Further reading

- [Display and live-view frames](../hardware/display.md#histogram) covers the driver and diagnostic commands.
- [Display controller](../hardware/vsc-display-controller.md#histogram) lists the register fields and request layout.
- [OSD drawing](../hardware/osd-drawing.md#the-gc-library) describes the graphics context used for the bars.
- The [highlight and shadow warning and focus peaking](../hardware/display.md#highlight-and-shadow-and-peaking)
  also work on the picture going to the display.[^fw1]

## Sources and dates

[^fw1]: E-M5 III 1.7 firmware, 2026-11-22. Application requests, driver start and completion, checked again 2026-12-16.
[^fw2]: E-M5 III 1.7 firmware, 2026-12-15. Display driver, histogram setup and result routines.
[^fw3]: OM-5 1.2 and OM-1 1.9 firmware, 2026-11-20.
[^emu1]: E-M5 III 1.7 drawing routines and INFO screen trace in om-emu. Drawing loop checked 2026-12-15.
[^cam1]: Our E-M5 III with test firmware, 2026-11-22. Colour measurements, controls and palette changes.
[^cam2]: Our E-M5 III with test firmware, 2026-11-22 and 2026-11-23. Stacked graphs and flicker. The last version was also run in om-emu.
[^own1]: Reported by the camera's owner from memory, 2026-12-23. That the mod was loaded and turned on comes from the card's mod log, 2026-12-08, using XF2 test firmware.
[^cam3]: Camera log and the corresponding RGB experiment code, 2026-11-22. Checked the logged count against its writer on 2026-12-15.
[^inf1]: Inferred from the live-view frame layout and exposure settings, 2026-11-23.

## History

- 2026-12-23 · We said the last version had only run in the emulator. It also ran on the camera on 8 December, and the
  display still flickered.
- 2026-12-16 · The earlier description treated every supplied buffer as a request for a measurement.
  Continuous mode uses only the two brightness buffers. The first non-zero main address selects the channel
  in single-shot mode.
