# Mod catalogue

<!-- house style -->
<!-- catalogue -->

*Last reviewed 2026-12-29.*

A card mod is a small program the camera loads from the memory card at start-up. Each one adds or changes one thing,
and each has its own On/Off row on a Mods page in the camera menu. Removing the file from the card removes the mod.
How the loader works is on [Card mods](card-mods.md). This page lists the mods we have built so far, what each one
does and how far it has got.

Most of these mods run on our E-M5 III using test firmware. The early ones ran on a modified 1.7. The later ones use
XF2, which is the OM-5 II 1.1 software running on the E-M5 III. The heat log and a few small example mods also ran on
the stock 1.7 with only our loader added.[^cam3] Some mods are finished features. Others are
probes that log what the camera does, so that a later feature can be built on facts.

## Summary

- The mods in the table cover focus stacking extras, four viewing aids, a release helper, a status lamp, a camera report, a
  movie limit change, a lightning trap, two menu changes and Doom.[^code1]
- Most mods follow their Mods row at once, with no restart. Turning a row Off puts back every byte the mod
  changed.[^cam1][^code1]
- Some mods are probes. Heat, stabiliser, motion, hot shoe, raw-frame and autofocus loggers answer research questions
  and write their findings to the card.[^code1]
- Focus stacking, any-lens stacking, the red night view, the zebra view and Doom have all worked on our
  camera.[^cam1][^cam2]
- Several mods have passed in om-emu but have not been run on the camera yet. Each section says so.[^emu1]

| mod | what it does | state |
|---|---|---|
| Focus stacking shots | sets the stacking shot count from 3 to 8 | works, tried with 5[^cam2] |
| Any-lens stacking | allows focus stacking with lenses the camera otherwise refuses | works[^cam2] |
| Red night view | turns the screens red for dark-sky work | works[^cam1][^cam2] |
| RGB clipping view | shows which colour channel is clipping | on the everyday card[^cam1] |
| Zebras | marks highlights and shadows on live view | works as solid colour, test firmware[^cam1] |
| Live RGB histogram | red, green and blue curves in the live histogram | draws, not yet steady[^cam2] |
| Steadiest moment | waits up to 0.3 s for a still moment before the shutter | on the everyday card[^cam1] |
| Status lamp | is meant to blink the front lamp to report mod status | on the everyday card[^cam1] |
| Camera report | writes the camera's settings and health to text files | on the everyday card[^cam1] |
| Movie limit | raises the movie clip limit to 2 hours | om-emu only[^emu1] |
| Lightning trap | fires Pro Capture when the sky flashes or something moves | om-emu only[^emu1] |
| Hide menu items | hides menu items this body has no hardware for | on the everyday card, test firmware[^cam1] |
| Hidden menu rows | shows menu rows the software keeps hidden | partly works, test firmware[^cam1] |
| Doom | the game, from playback | works, using XF2[^cam1] |

*The user-facing mods. "Everyday card" means it loads with the everyday set on our camera. Its own effect has not been checked separately.*

## Focus stacking shots

The camera's focus stacking mode always takes 8 shots. Close-up subjects with a shallow scene often need fewer, and
each extra shot is another chance for the subject to move. This mod adds a shot count from 3 to 8. With the mod on,
a 5-shot stack gives 5 frames and the in-camera composite as normal.[^cam2]

## Any-lens stacking

In-camera focus stacking is normally limited to a list of lenses. The limit is a lens check, not a hardware need. This
mod skips the check, so lenses outside the list can stack. A general lens-type check still applies. It passed on the
camera with a lens outside the list.[^cam2]

## Red night view

Night-sky and astronomy work needs dark-adapted eyes. A white menu at full brightness ruins them. This mod sets the
display hardware to show only red, on both the rear screen and the viewfinder. It changes how the picture is shown,
not the photo that is saved.[^cam2][^fw1]

## RGB clipping view

The live histogram shows brightness, which can hide one colour channel clipping on its own, such as a red flower in
sun. This mod changes the display so the clipping channel shows in its own colour. Like the red view, it works on the
displayed picture and leaves the saved photo alone.[^code1]

## Zebras

Zebras mark the parts of live view that are too bright or too dark. On our test firmware the mod shows them as flat
red highlights and blue shadows, rather than moving stripes. The first version, on 1.7-based test firmware,
fought the camera, which rewrites the same display settings, and was withdrawn. A second one, which hooks the display
driver, worked on that firmware too.[^cam1][^cam2]

## Live RGB histogram

The stock live histogram is one curve. This mod draws separate red, green and blue curves in the same box. The early
camera runs drew the right colours, but the stock curve drew over them or flickered. The current version replaces the
stock curve call to stop that. It passed in om-emu, but on the camera the display [still
flickered](histogram.md#status).[^cam2][^emu1][^own1]

## Steadiest moment

A handheld shot taken at the wrong instant shakes. The stabiliser reports how much the camera moves on every frame.
When the shutter is fully pressed, this mod holds the release for at most 0.3 s until a frame is as still as the
quietest of the last sixteen. Then the shot goes ahead as normal. It also writes a short log of the movement around
each shot.[^code1][^emu1]

## Status lamp

A mod has no screen of its own while the camera is busy. This mod is meant to blink the front lamp in short codes, so a
mod can report a state without drawing anything. We have no record of what the lamp did on the camera, so which output controls the lamp
is [still unconfirmed](../guides/writing-a-card-mod.md#the-lamp-example). A file on the card can select another output.[^code1]

## Camera report

This mod writes the camera's settings, property list and health report to text files on the card. The files are
plain text, useful for comparing settings or for a bug report.[^code1]

## Movie limit

The camera stops a movie clip after a fixed time. This mod raises the limit to 2 hours. It changes one number and
puts it back when its row goes Off. It has run in om-emu only.[^emu1]

## Lightning trap

Lightning is too fast to catch by hand. On a tripod, with Pro Capture set, this mod learns the scene for 2 s and then
holds a half press, so Pro Capture keeps its buffer of frames. When the sky suddenly brightens, it fires a full press
and the camera saves the frames from just before the flash. A second mode does the same for movement in the lower
part of the frame, such as a bird landing. It has passed in om-emu but has not run on the camera.[^code1][^emu1]

## Hide menu items

Our test firmware's menus offer a few things the E-M5 III's hardware can't do.
A menu item that does nothing is confusing, and one that waits for missing hardware can be worse. This mod hides those
items. It changes only which rows the menu lists, and its row puts them back when switched Off.[^code1][^cam1]

## Hidden menu rows

The software also carries a few finished menu rows that it never shows. This mod lists them. On our camera, IS Level
and Assign Save Folder work. The live-view frame rate row showed no clear change, and the Photo/Movie Separate boxes
would not tick.[^cam1]

## Doom

Doom runs from playback with the camera's own buttons, in a doubled window over the playback screen. It is the
largest program we have run on the camera and is described on [Doom](doom.md).[^cam1]

## Probes

Probes are mods built to answer a question. They change nothing in the camera and write what they see to the card.
Each one feeds a research page.

| probe | what it logs | state |
|---|---|---|
| heat and battery log | sensor and body temperatures and battery state every 10 s | ran, test firmware and stock 1.7[^cam1][^cam3] |
| stabiliser state | the stabiliser's mode and replies, for star tracking | ran, test firmware[^cam3] |
| motion unit | the [motion search unit's](../hardware/motion-unit.md) results | runs in om-emu[^emu1] |
| hot shoe | the flash shoe's messages | ran, test firmware[^cam1] |
| raw frame | one live-view raw frame, for a raw-based histogram | runs in om-emu[^emu1] |
| autofocus log | the camera's own per-frame focus log | runs in om-emu[^emu1] |
| hello | a test mod that writes a file and checks memory | ran, stock 1.7[^cam3] |

*Probes. The findings are on the [heat limits](../hardware/thermal.md) and other hardware pages.*

## Further reading

- [Card mods](card-mods.md): how the loader finds, loads and switches mods.
- [Writing a card mod](../guides/writing-a-card-mod.md): a mod from first line to card file.
- [C mod kit](c-kit.md): writing mods in C.
- [Focus stacking](focus-stacking.md): the shot count and lens check in detail.
- [Histogram](histogram.md): how the live histogram is drawn.

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the E-M5 III 1.7 firmware, 2026-11-22. See [Card mods](card-mods.md).
[^code1]: Read in our mod sources and their notes, 2026-11-22 to 2026-12-06.
[^emu1]: Seen in om-emu, 2026-11-22 to 2026-12-05.
[^own1]: Reported by the camera's owner from memory, 2026-12-23, of a run on 2026-12-08 using XF2 test firmware. See [Histogram](histogram.md#status).
[^cam1]: Seen on our E-M5 III using test firmware, 2026-11-24 to 2026-12-06.
[^cam2]: Seen on our E-M5 III using test firmware based on 1.7 and an earlier loader, 2026-11-22.
[^cam3]: Seen on our E-M5 III, 2026-12-06.

## History

- 2026-12-29: we said the motion probe logs the motion sensor. It logs the motion search unit, which measures how the
  picture moves between frames. We also said the status lamp mod blinks the front lamp, which we haven't confirmed.
- The first zebra mod, on 1.7-based test firmware, was withdrawn on 2026-11-22. The camera kept rewriting the display
  settings it used.

