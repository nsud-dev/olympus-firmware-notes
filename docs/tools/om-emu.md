# What om-emu can do

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-11.*

[om-emu](https://github.com/flatpanda/om-emu) boots the stock firmware of the E-M5 III, the OM-5 and the OM-5 II through
their menus, the Super Control Panel, a shot and playback, and draws most of their screens. It doesn't model
the sensor, the picture, the image engine, power, Wi-Fi or the ARM side. So a passing run tells you that boot, the
interface, menus and settings work, and that a card mod runs once started, but nothing about how a photo looks.
om-emu is written by the om-emu contributors and is MIT-licensed.[^pol1] Our own patches to it are on
[om-emu additions](om-emu-additions.md).

## Summary

- **Three bodies run from their stock firmware.** The E-M5 III 1.7 (model `E137`), OM-5 1.2 (`E144`) and OM-5 II 1.1
  (`E148`) boot and reach the shooting screen.[^emu1]
- **Most screens draw.** The shooting screen, Super Control Panel, picture mode carousel and adjust screens, menus and
  playback all draw. Live view is black, because there is no sensor.[^emu1]
- **No picture, no engine, no power.** Shots and JPEGs come from stand-ins, no image-engine job runs by itself, and
  power-off and sleep stop at an unmodelled read.[^emu1]
- **Good for card mods.** It is a quick check that a mod runs and draws its menus before the mod goes on a
  camera.[^emu1][^inf1]

## Bodies

Each body runs from its own official firmware file.

| body | model | notes |
|---|---|---|
| E-M5 III 1.7 | `E137` | om-emu's own port |
| OM-5 1.2 | `E144` | Super Control Panel, menu, half-press, shutter and playback pass |
| OM-5 II 1.1 | `E148` | stock menus, the picture mode carousel and its side bar draw |

*Bodies checked with om-emu `88e6502`.[^emu1]*

`node emu/bin/fetch-fw.mjs --model CODE` unpacks a body's firmware file. It doesn't download anything, so the official
update file has to be supplied.[^emu1]

## Screens

The screens below draw on the E-M5 III and the OM-5 II. The OM-5 wasn't checked screen by screen.

| screen | E-M5 III | OM-5 II | notes |
|---|---|---|---|
| shooting screen, INFO views | yes | yes | live view is black |
| Super Control Panel and its pickers | yes | yes | cells, values and the picker bar |
| picture mode carousel | yes | yes | icons and names |
| picture mode adjust screens (Color Creator) | yes, INFO opens them | yes, down opens the side bar's dial screen | dial labels and values draw. The colour ring is a vector-GPU drawing, and only our stand-in driver draws it, on the E-M5 III only |
| menus and Gear pages | yes | yes | card mod menu pages too. Rows clip at about 27 characters |
| playback after a shot | yes | yes | the picture is a stand-in, not the real one |
| vector-GPU menus and overlays | yes, with our vector-GPU driver | not ported | |
| bitmaps without a colour table, such as the tone-curve grid | yes, upstream since PR #10 | yes | |

*Screens seen in om-emu.[^emu1]*

## Driving it

A run is a list of tokens, one per button press or check.[^emu1]

- **Controls.** `s1 s2 rec menu info ok up down left right play delete main_dial sub_dial mode_dial lever power lv eye
  iso exp drive afmeter afon` and the joystick `js_*`. There is no `rdial`. The dials are `main_dial:+1` and
  `sub_dial:-1`.
- **One detent per token.** `main_dial:+6` fails with "the GUI did not read the counter word". Send `+1` tokens with
  `wait:400` between them.
- **Wait between carousel moves.** Fast `right right right` drops presses in the picture mode carousel. Use
  `right wait:400` for each step.
- **Super Control Panel to picture mode.** `wait:3000 ok right right right ok` opens the carousel on the E-M5 III and
  the OM-5 II.
- **Color Creator.** On the E-M5 III, 7 × `right` from Natural, then `info`. On the OM-5 II, 7 × `right wait:400`, then
  `down`. A second `down` goes back.
- **Checks.** `shot:NAME.png` saves a screenshot. `read:ADDR:LEN`, `write:ADDR=HEX` and `expect:mem:ADDR=HEX` read,
  write and check memory. `expect:gui~STATE` checks the screen state, `setting:ID` reads a setting and `SET:id=v` sets
  one through its native setter. `trace:PC` and `break:PC` stop at an address.
- **Delete the result file before each run.** A run that crashes while opening the session writes no new file, so an
  old one can look like a pass.

## Limits

The gaps below are the ones we hit on the three bodies. The [om-emu additions](om-emu-additions.md#limits) page lists
the ones that matter for its crash checks.

| limit | what happens |
|---|---|
| live view and the photo | live view is black, and the shot and its JPEG come from stand-ins. A change to the look, tone curves or image processing can't be judged |
| image-engine jobs | no run submits a job by itself, and the engine's own CPU isn't run, so a hook on the engine start path never fires. Call the code directly with a `call:` token instead |
| image engine safe program from flash | a program that reads it from flash stops there, so it must be patched around that read for the run |
| power and sleep | power-off, sleep and wake stop at a read from the power sub-CPU (`0x98e00004`), so restart and power-off routes can't be tested |
| front dial on the Color Creator screen (E-M5 III) | `sub_dial:+1` fails there. `main_dial` works |
| a ninth Gear page | traps at `0x60d41e70`. Stock has at most 8 |
| large allocations | a firmware allocation of `0x6000` bytes or more returns 0. `0x4000` works |
| fresh memory | memory starts at zero, while the camera's holds leftovers. Fill it on purpose to test code that reads before it writes |
| card file names | names longer than 8.3 are refused, and the firmware's own file open shortens long names |
| the start-up chain | om-emu never runs the boot stub or the section loader, so a broken start chain still passes |
| ARM, Wi-Fi, Bluetooth, USB, touch, sensor, lens and flash | not modelled |
| second CPUs | one of CPU 1 and CPU 2 at a time, and only after CPU 0 has booted, with our patches |

*Limits seen with om-emu `88e6502` and our patches.[^emu1]*

## Further reading

- [om-emu additions](om-emu-additions.md), our patches and its crash checks
- [om-emu](https://github.com/flatpanda/om-emu), the emulator itself
- [Testing](../reference/testing.md), how emulator runs fit with the other checks

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^emu1]: Seen in om-emu `88e6502` on the stock firmware of the three bodies, with our patches, 2026-12-08 to 2026-12-10.
[^inf1]: Inferred from how we use it, 2026-12-10.
[^pol1]: om-emu's licence, MIT since its commit `18a8162` on 2026-11-14.


## History

- 2026-12-11: page started from our working notes of 2026-12-10.
