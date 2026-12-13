# Feature ideas

<!-- house style -->
<!-- catalogue -->

*Last reviewed 2026-12-10.*

The OM-5's Live ND holds several raw frames and averages them on the image engine with job 11, and our test firmware
does the same on the E-M5 III. Many of the ideas on this page reuse that. Others come from newer OM System bodies, from
other camera makers and Magic Lantern, the Canon firmware add-on, or are small changes to settings the camera already
has. Each idea carries the same answer word as [Can we...?](../can-we.md), and ideas that have become card mods point to
the [mods list](mods-catalogue.md).

## Summary

- Most of the cheap ideas reuse Live ND, which proved that the camera can hold several raw frames and average them on
  the image engine with job 11.[^cam1]
- Tripod noise reduction is the cheapest idea. It averages several equal full exposures, and random noise falls to 1/√N
  of one frame for N frames. Nothing on the image-engine list has been built yet.[^inf1]
- The camera has no native minimum or subtract. Its own image-engine jobs 0 to 10 are known, and none of them averages,
  subtracts or takes the minimum of frames, so several ideas need a new job.[^fw2][^inf2]
- Some limits are only in the menu. The 7-frame cap of AE bracketing is in the GUI only, and the focus-stacking shot
  count has a setting but no menu item.[^fw1]
- Several ideas are now mods. More focus-stacking shots, zebras, a red night view, a live RGB histogram and a lightning
  trap exist as card mods.[^mods]

## Image engine ideas

Each of these builds on what Live ND already does with several raw frames. Cheapest first:

1. **Tripod multi-frame noise reduction.** **Possible.** The Live ND path with a full exposure per frame, averaged by
   job 11. Noise drops by √N for N frames.[^inf1]
2. **Weighted averages.** **Possible.** Duplicate inputs in job 11 give a weighted mix, so `[acc, acc, acc, new]` gives
   3:1. Repeated inputs already worked on the camera with ND2 and ND4,[^cam1] so weighted averages and running
   accumulators look feasible.[^inf1]
3. **Band records.** **Possible.** Merging only a sub-rectangle, for Live GND-style effects.[^inf1]
4. **A new job for minimum, maximum or subtract.** **Hard.** It would unlock Bright and Dark multiple exposure,
   dark-frame averaging and median stacks. The E-M5 III's own jobs 0 to 10 are known.[^fw2] Job 8 is a hardware memory
   copy, job 2 is the Live Composite raw combine and job 4 is a mesh warp, and none of them averages, takes a minimum or
   subtracts.[^inf2] See [the E-M5 III's own jobs](../hardware/image-engine.md#the-e-m5-iiis-own-jobs-0-to-10).

Further image-engine ideas, not studied in detail, are average-mode multiple exposure, night live view via job 12,
motion trails, Live Composite with base noise reduction, a handheld night mode after Handheld High Res (HHHR), 4-shot
RGB pixel shift, sensor-shift star tracking and Dual ISO, which is the least feasible.[^inf1] In-camera sweep panorama
has its own page: the E-P7 has the full feature, and our bodies keep only the image-engine back end
([panorama](panorama.md)).

## Ideas from newer bodies

The OM-5 1.2 has 1,307 `MODE_*` settings keys that the E-M5 III lacks. Most are renames, and a few are real
gaps:[^fw1]

- **More focus-stacking shots.** **Works** as a card mod, 3 to 8 shots.[^mods] The OM-5 and E-M1 III have
  `MODE_FOCUS_STACKING_NUMBER`, and the E-M5 III only `_ONOFF`.[^fw1]
- **The OM-Log400 movie profile.** **Possible.** The OM-5 has `EXPANDED_CONTRAST_MODE_LOG`, and the E-M5 III only OFF
  and SUPERFLAT.[^fw1] See [movie](movie.md#om-log400).
- **A Bluetooth remote.** **Possible.** The OM-5 has Bluetooth Low Energy (BLE) accessory-remote keys and a blebridge
  that can pair.[^fw1]
- **ARM Linux as a co-processor.** **Not studied.** Linux loaded from the SD card (`arm load4`) could use the ARM's
  NEON unit for number crunching.[^inf3]

A settings key or a menu string is not a feature on its own. We confirm there is code that can be reached, or run the
menu in om-emu, before calling something a gap.[^pol1]

## Shooting tweaks

Some ideas are small changes to settings the camera already has. Several turn out to be limits in the menu rather than
in the shooting code.

### Focus-stack count

**Works** as a card mod for 3 to 8 shots.[^mods] Setting 1448 exists and the menu item is missing. More than 8 shots
needs wider arrays.[^fw1] See [focus stacking](focus-stacking.md).

### Auto exposure (AE) bracketing with more than 7 frames

**Possible.** The 7-frame cap is in the menu, not in the shooting code.

- There is no fixed EV table. One function, called with (count, i, step, order), computes each frame, clamped to
  ±7 EV. The frame count is setting 5.[^fw1]
- Shooting computes each frame itself in the AE module, with the count in property `0x8281`. So the 7-frame cap is in
  the GUI only.[^fw1]
- A bracketing table writer writes count × 6-byte entries without checking. Its only caller is the GUI display, which
  has 7-entry (42 B) buffers. So 9 frames needs bigger buffers first.[^fw1]
- Setting 5's value is the frame count and `MODE_AUTOBKT_9` exists, but the menu lists only 2, 3, 5 and 7.[^fw1]
- A 9-frame version needs a new menu value, bigger GUI buffers and a check of the setting's 15 readers.[^inf3]

### Interval shooting and holy-grail timelapse

**Possible.** A holy-grail timelapse ramps the exposure smoothly from day to night.

- The controller is in the sequencer module, with `receiveIntervalTimerCallback`, a `Shoot` step and a sleep
  timer.[^fw1]
- Long intervals sleep and re-boot the camera (`CAM_INTERVAL_SHOOTING_BOOT`).[^fw1] So an exposure ramp must keep its
  state in a property or a card file.[^inf3]
- Each frame goes from the `Shoot` step through one more step to the OPE shoot request, an ordinary release.[^fw1]
- The ramp hook point is just before one instruction in the `Shoot` step.[^inf3]

### Auto ISO lowest shutter speed

**Stock.** The E-M5 III 1.7 already has it, as the menu item "Lowest S/S Setting" with `MODE_SHUTTER_ISO_LIMIT*`.[^fw1]

## Ideas from other makers

These come from other camera makers and Magic Lantern. How each maps to the E-M5 III is inferred.[^inf3]

- **Raw zebras, a raw histogram and an exposure-to-the-right (ETTR) hint** (Magic Lantern). Zebras **work in test
  firmware** as a card mod, drawn from the finished picture.[^mods] A raw histogram needs more, because the stock
  histogram measures the finished picture ([histogram](histogram.md)).
- **A motion or lightning trigger, and trap focus** (Magic Lantern, Nikon Auto Capture). A lightning trap that fires Pro
  Capture runs in the emulator.[^mods]
- **Holy-grail timelapse or bulb ramping** (Magic Lantern, Nikon and Sony smoothing). See interval shooting above.
- **Highlight-safe multi-frame noise reduction and tripod HDR merge** (Google HDR+). See the image engine ideas above.
- **A manual-focus guide from the on-sensor phase-detect pixels (PDAF)** (Canon). **Not studied.**
- **Automatic horizon correction by rolling the sensor** (Pentax SR). **Possible**: the stabiliser has rotation drives.

Two findings help most of these:

- On-screen display (OSD) draw primitives and a CPU-readable live-view frame pointer, both found in the firmware.[^fw1]
  See [display and live-view frames](../hardware/display.md).
- The in-body image stabilisation (IBIS) command interface. It is an IS sub-CPU with a 57-command set, including
  target-position, constant-speed and rotation drives.[^fw2] See [image stabiliser](../hardware/stabiliser.md).

## Older bodies

- The E-M5 II's engine runs the same program format but has no job 11 or Live ND plumbing. So the image-engine ideas
  would need the same new port as Live ND there.[^fw3]
- The E-M5 (Mark I) has no programs of this format, so they don't apply.[^fw3]
- Shooting tweaks that are plain settings patches would need their own addresses on each body.[^inf5]

See also: [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Further reading

- [Can we...?](../can-we.md) gives a one-line answer to the common questions.
- [Mods list](mods-catalogue.md) has every card mod and how far it has got.
- [Focus stacking](focus-stacking.md) covers the focus-stacking shot count.
- [Movie recording](movie.md) covers the OM-Log400 profile.
- [Live ND](live-nd.md) describes the frame averaging most of these ideas reuse.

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
[^fw2]: Read in the firmware, 2026-11-06.
[^fw3]: Read in the firmware, 2026-11-21.
[^cam1]: Seen on our E-M5 III with Live ND's ND2 and ND4 settings. The weights themselves are inferred.
[^inf1]: Inferred, not traced or tested, 2026-10-29.
[^inf2]: Inferred from the job mapping, 2026-11-06.
[^inf3]: Inferred, 2026-11-05.
[^inf5]: Inferred, 2026-11-21.
[^pol1]: A project rule, 2026-11-05.
[^mods]: Status from the [mods list](mods-catalogue.md), 2026-12-10.

## History

- 2026-12-10: rewritten as current state. Ideas that became card mods now say so, each idea carries an answer word,
  and the brainstorm rounds are no longer described here.

