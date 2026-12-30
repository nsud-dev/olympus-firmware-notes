# What om-emu can do

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

[om-emu](https://github.com/flatpanda/om-emu) runs the stock firmware of the E-M5 III, OM-5 and OM-5 II on a computer.
You can go through the menus, take a shot and play it back. Where a part of the camera isn't modelled, a named stand-in
answers in its place. A pass shows what the menu or card mod did in the emulator. The same code can fail on a camera,
and the saved picture can't tell you how the camera would render a photo.

om-emu is written by the om-emu contributors and is MIT-licensed.[^pol1] It changes quickly, so this page keeps two
things apart. What it can do now comes from its documentation at `9aa22f3d`, the public version on 29 December 2026. What
we saw ourselves comes from runs of `88e6502` with [our patches](om-emu-additions.md), from 8 to 10 December.

## Summary

- In our December runs the E-M5 III 1.7 (model `E137`), OM-5 1.2 (`E144`) and OM-5 II 1.1 (`E148`) reached the shooting
  screen. The menus, Super Control Panel and playback all appeared.[^emu1]
- Live view is black until you turn on a scene. The scene can be a drawn one or your own picture. Neither goes through a
  model of the sensor.[^up1]
- On these three bodies a stand-in takes the shot. The saved picture shows the scene, not the camera's processing of
  it.[^up1]
- The OM-5 and OM-5 II can run their power-off as far as the point where the supply is cut. On the E-M5 III the session
  closes instead.[^up1]
- A session doesn't start the camera from reset, so a build that can't start may still pass.[^up1]

## What it does now

"By default" means an ordinary session does this without being asked. "Optional" means you have to turn it on. We read
these in om-emu's own documentation and list of tests, and haven't checked them ourselves.[^up1]

| part | E-M5 III 1.7 | OM-5 1.2 and OM-5 II 1.1 | limit |
|---|---|---|---|
| live view | black by default, optional scene | same | no sensor and no camera image processing |
| shot and saved picture | stand-in, by default | same | full-size pictures in the player, small and coarse ones in scripted sessions |
| still computed from its raw frame | optional, only tried by hand | optional | 4:3 pictures only. Leaves out the camera's noise filter and sharpening |
| power-off | the session closes, with no supply cut | runs to the supply cut, by default | om-emu says this wasn't checked against a camera |
| sleep and wake | none | optional | the emulator simulates standby |
| a restart the firmware asks for | not in om-emu's tests | optional | by default the session ends there, so a crash isn't hidden |
| Color Creator's colour ring | optional, drawn by the firmware's own library | same | local player only, and only this screen is checked. Art Filter ends the session |
| image-engine programs | jobs 8, 6 and 1 tested on their own | none | no session on these bodies runs a job's program |
| CPU 1 | optional | optional | without CPU 2, and with few of its start-up tasks |
| touch, lens and hot-shoe flash | stand-ins | stand-ins | no real lens, and no measured flash timing |
| USB and Wi-Fi | not modelled | not modelled | the options for these are for the OM-1 family |

*om-emu at `9aa22f3d`, 29 December 2026, by body.[^up1]*

The OM-1, OM-1 II and OM-3 go further. Their own shooting tasks run, over stand-ins for the sensor and image
processing.[^up1] A result there doesn't carry over to the three bodies on this page.

The colour ring has two histories. In early December our own stand-in driver drew it, on the E-M5 III only.[^emu1] Since
27 December om-emu has a model of the vector GPU, and the firmware's own library draws the ring on all three bodies.
Parts of that work are adapted from xulfr's fork, as om-emu's
[own notes](https://github.com/flatpanda/om-emu/pull/49) say.[^up1]

## Firmware files

Each body runs from its own official firmware file, which om-emu doesn't include. `node emu/bin/fetch-fw.mjs --model CODE`
checks and unpacks it, and downloads it from the vendor if it isn't there yet.[^up1]

## Screens we checked

We went through these screens on the E-M5 III and the OM-5 II in December. On the OM-5 the Super Control Panel, menu,
half-press, shutter and playback passed, but we didn't check it screen by screen.

| screen | E-M5 III | OM-5 II | notes |
|---|---|---|---|
| shooting screen, INFO views | yes | yes | live view was black, with no scene turned on |
| Super Control Panel and its pickers | yes | yes | cells, values and the picker bar |
| picture mode carousel | yes | yes | icons and names |
| picture mode adjust screens (Color Creator) | yes, INFO opens them | yes, down opens the side bar's dial screen | dial labels and values drew. The colour ring needed our stand-in driver, on the E-M5 III only |
| menus and Gear pages | yes | yes | card mod menu pages too. Rows clip at about 27 characters |
| playback after a shot | yes | yes | the picture is a stand-in, not the real one |
| vector-GPU menus and overlays | yes, with our vector-GPU driver | not ported | |
| bitmaps without a colour table, such as the tone-curve grid | yes, upstream since PR #10 | yes | |

*Screens seen in om-emu `88e6502` with our patches, 8 to 10 December 2026.[^emu1]*

## Driving it

A run is a list of tokens, one per button press or check. These recipes worked in the December runs.[^emu1]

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

These still apply to the three bodies at `9aa22f3d`.

| limit | what it means for a test |
|---|---|
| the photo | a change to the look, tone curves or image processing can't be judged |
| image-engine jobs | no session on these bodies runs an engine program, so a pass says nothing about the engine's work. In our December runs no job was submitted either, so a hook on the engine start path never ran. We called the code directly with a `call:` token instead[^emu1] |
| the start-up chain | a session never runs the boot stub or the section loader, so a broken start chain still passes |
| fresh memory | memory starts at zero, while the camera's holds leftovers. Code that reads before it writes can pass here and fail on the camera. An option fills the heap with junk. It doesn’t fill the picture pools |
| card file names | names longer than 8.3 are refused on a FAT32 card. An exFAT card takes them |

*Limits in current om-emu.[^up1]*

We met the next group in December and haven't checked them on a newer version.

| limit | what happened |
|---|---|
| image engine safe program from flash | a program that reads it from flash stops there, so it had to be patched around that read for the run |
| front dial on the Color Creator screen (E-M5 III) | `sub_dial:+1` failed there. `main_dial` worked |
| a ninth Gear page | trapped at `0x60d41e70`. Stock has at most 8 |
| large allocations | a firmware allocation of `0x6000` bytes or more returned 0. `0x4000` worked |
| long card file names | the firmware's own file open shortened them |
| second CPUs | with our patches, one of CPU 1 and CPU 2 at a time, and only after CPU 0 had started |
| power and sleep | power-off, sleep and wake stopped at a read from the power sub-CPU (`0x98e00004`). The OM-5 and OM-5 II now get past this, as the first table shows |

*Limits seen with om-emu `88e6502` and our patches, 8 to 10 December 2026.[^emu1]*

[om-emu additions](om-emu-additions.md#limits) has the limits that matter for our crash checks.

## Further reading

- [om-emu additions](om-emu-additions.md), our patches and their crash checks
- [om-emu](https://github.com/flatpanda/om-emu), the emulator itself
- [Testing](../reference/testing.md), how emulator runs fit with the other checks

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^emu1]: Seen in om-emu `88e6502` on the stock firmware of the three bodies, with our patches, 2026-12-08 to 2026-12-10.
[^up1]: From the om-emu project's documentation, change notes and test list at
    [`9aa22f3d`](https://github.com/flatpanda/om-emu/commit/9aa22f3d), read 2026-12-29. We haven't repeated its tests.
[^pol1]: om-emu's licence, MIT since its commit `18a8162` on 2026-11-14.


## History

- 2026-12-29: brought up to om-emu `9aa22f3d`. We had written the December limits as if they still held, among them the
  black live view and the power-off stop. We had also said that `fetch-fw.mjs` doesn't download anything, which was wrong
  for the version we used too.
- 2026-12-11: page started from our working notes of 2026-12-10.
