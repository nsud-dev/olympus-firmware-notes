# Doom on the camera

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-06.*

Running Doom is the traditional way to show that a device can be programmed. It needs a real processor, a few megabytes
of memory, a picture you can draw into, buttons and files. Doom has run on calculators, printers and at least two
other cameras. This page explains how we got it running on our E-M5 III using test firmware, and why each part works
the way it does. Our test firmware is based on the OM-5 II software.

The port is not the goal in itself. Doom is a demanding, well-known C program, so it makes a good test of the
camera's processor, memory and screen, and of our [C kit](c-kit.md). Almost every problem we hit on the way was a
problem any larger camera program would hit. The fixes now help every mod. This page is research notes, not a
download. Doom's game data is not ours to share, and the camera side is test firmware.

The small numbers after a fact link to [Sources and dates](#sources-and-dates), which say how the fact is known and when.
On the notes site the number's colour shows the evidence: green = seen on our camera, blue = read in the firmware,
grey = inferred or seen in an emulator.

## Summary

- **Playable.** Doom runs on our E-M5 III using test firmware, with a doubled 640 × 400 picture over playback, the
  camera's own buttons as controls and game data read from the card.[^cam1]
- **Native, not Linux.** The game runs on the camera's main MN103 processor, the same core that runs the camera, at
  about 200 MHz. The camera's ARM co-processor is not used.[^cam1]
- **About 16-20 frames a second.** A frame takes about 50-63 ms on the camera. Doom's own cap is 35.[^cam1]
- **Borrowed memory.** Doom lives in one of the camera's big picture buffers, which it borrows on start and gives back
  when it quits.[^cam1][^fw1]
- **Two lessons for every mod.** A one-instruction loop bug left memory full of junk that the emulator never showed,
  and a hidden "line length" setting scrambled the picture. Both are described below.[^cam1]

| part | how the port does it | state |
|---|---|---|
| processor | the camera's main MN103 core, at low priority | works[^cam1] |
| program | doomgeneric, built with stock GCC and our C kit | works[^cam1][^code1] |
| memory | one borrowed picture buffer of about 33 MB | works[^cam1] |
| picture | a spare overlay plane, doubled to 640 × 400 by the display hardware | works[^cam1] |
| buttons | read from the key state, and filtered so the camera ignores them | works[^cam1] |
| game data | WAD files from a folder on the card, picked by name | works[^cam1] |
| saves | files on the card | works in om-emu[^emu1] |
| sound and music | effects mixed live, music pre-rendered and streamed from the card | works in om-emu, not yet heard on the camera[^emu1] |

*What each part of Doom needs and where the camera supplies it.*

<a href="../images/doom-emu-demo-hall.webp"><img src="../images/doom-emu-demo-hall.webp" alt="Doom's demo in om-emu: a hall in the first level" width="320"></a>
<a href="../images/doom-emu-demo-fight.webp"><img src="../images/doom-emu-demo-fight.webp" alt="Doom's demo in om-emu: a fight beside a wall" width="320"></a>
<a href="../images/doom-emu-demo-shotgun.webp"><img src="../images/doom-emu-demo-shotgun.webp" alt="Doom's demo in om-emu: the shotgun in a stone room" width="320"></a>

*The Freedoom demo running in om-emu with the same Doom program the camera runs. Each frame was read from Doom's
picture buffer and doubled, as the camera shows it. These are emulator screens, not camera photos. They show only
the game window. On the camera the 640 × 400 window does not fill the 720 × 480 screen, so a border of the playback
screen and some of its icons stay visible around it.[^emu2][^cam1]*

## Where it runs

The camera has two kinds of processor. The main MN103 cores run the camera itself. A small ARM co-processor runs Linux
for Wi-Fi and Bluetooth. Linux looks like the easy home for a game, but it cannot read the card, it is switched off
unless wireless is on, and it cannot reach the screen or the buttons. Every one of those would still need code on the
MN103 side, so the ARM route only adds work.

So Doom runs on the main processor, beside the camera's own tasks. A first probe measured the core before any game code
was written. A simple instruction takes about 4.6-4.9 ns, so the core runs at about 200 MHz. That is several times
what Doom needed on its original PCs. The same probe showed the one condition for that speed. Code must run through
the memory cache. Run from uncached memory, the same loop was 25 times slower.[^cam2]

Doom runs as its own task at a lower priority than the camera's housekeeping, and it sleeps once a frame. The power
switch, the card and the camera's own checks keep running while it plays. It is started only from playback, with the
sensor idle, never during a shot or a recording.[^code1][^fw1]

## The program

Doom comes from **doomgeneric**, a version of the open-source Doom engine made to be ported. The platform part is six
small functions: start, draw a frame, sleep, read the clock, read a key and set a title. Everything else is the
original game.

It is built with the C kit, a stock GNU compiler and C library for the camera's processor. The kit's start code, file
calls and memory calls sit under Doom, so Doom calls `fopen` and `malloc` like any C program. The kit turns those into
calls to the camera's own card and clock functions. The whole game is about 420 KB of code and data.[^code1]

A small card mod, the Doom loader, stays resident and waits. Holding INFO for two seconds in playback starts it. The
loader borrows a picture buffer, reads `DOOM.BIN` from the card into it, fixes up the addresses, and runs it on its own
task. When Doom quits, the loader gives the buffer back.[^code1][^cam1]

## Memory

Doom wants a few megabytes in one block. The camera keeps its memory in fixed pools of picture buffers, which it uses
for every shot. The largest are about 33 MB each, and several are free whenever the camera sits in playback. Our Live
ND work had already shown how to borrow one through the camera's own pool calls and give it back unchanged.[^fw1][^cam1]

Doom gets one of these buffers. The program sits at the start. Its memory zone and the C library's heap use most of
the rest, about 30 MB in all. The game's zone takes 6 MB of it.[^emu1]

The camera's memory can be seen through two windows, one cached and one uncached. The program and its data run
through the cached window, for speed. The 8-bit screen Doom draws into sits in the uncached window. Doom draws in
columns, and a column write through the cache drags a whole cache line in for every pixel.[^cam2]

## The picture

The camera's display hardware stacks several planes on top of each other: live view or playback at the back, menus and
icons on top, and a spare 32-bit plane with its own transparency between them. Colour Creator and the level gauge use
that spare plane for their own drawings. Doom borrows it the same way. It points the plane at its own buffer, sets the
size and format, switches it on, and puts every setting back when it quits.[^cam1][^fw1]

Doom draws 320 × 200 pixels with an 8-bit palette. Once a frame, the port turns that into the 32-bit picture the plane
reads. The display hardware can also scale a plane, so the camera doubles the picture to 640 × 400 at no cost to the
processor.[^cam1] The doubled window sits in the middle of the 720 × 480 screen. The playback screen stays behind it, so a
border of it, with some of its icons, still shows around the game.[^cam1]

The first pictures came out as horizontal dashes. The cause was one setting, the plane's **line read length**. It tells
the display hardware how many bytes to fetch for each line. The camera's own code sets it from the plane's width every
time a menu uses the plane. Doom changed the width but kept the old length, left over from live view. With the length
set to match Doom's width, the picture was clean at once.[^cam1][^fw1]

## Buttons

Doom reads the buttons through the camera's own key state call, which reports each key as held or not. The arrows
move, OK fires, INFO opens Doom's menu, the function buttons use and change weapons, and Erase quits. A press lasts 100
to 200 ms, so polling every 10 ms misses nothing.[^cam2][^cam1]

The first playable build had a problem. The camera saw the same presses, so the playback screen reacted under the game
and sometimes drew over it. Every button and dial event in the camera passes through one function that posts it to the
running app. Doom adds a small filter at the start of that function. While Doom plays, the filter drops the presses of
Doom's own keys and the dial steps. MENU, Play, the power switch, the card door, cables and lenses always pass through.
When Doom quits, the filter lets everything through again.[^cam1][^emu1]

The stock E-M5 III firmware has the same post function. Its first instructions can take the same kind of filter, as
described on [Screen pictures and colour](../firmware/screen-pictures-and-colour.md).[^fw1]

## Files, saves and sound

Doom's game data is a **WAD** file. The port looks in a folder on the card and picks the WAD by name. We test with
[Freedoom](https://freedoom.github.io/), a free replacement for the original game data. Owners of the original game
can use their own WAD. Nothing from the original game is shipped.

The card calls work like C's, with one surprise. The camera's seek call numbers its modes differently from C, so the kit
translates them. A file's size on the card is also written only when the file closes, so a log that must survive a
hang is closed after every line.[^code1][^emu1]

Doom saves to the card. The camera has no letter keys, so an empty save slot is named `SLOT n` for you. The card calls
have no rename, so the kit copies the file instead.[^emu1]

<a href="../images/doom-emu-save-menu.webp"><img src="../images/doom-emu-save-menu.webp" alt="Doom's Save Game menu in om-emu" width="320"></a>

*Doom's save menu in om-emu.[^emu1]*

Sound effects are mixed by Doom's own task into a one-second loop that the camera's speaker path plays. Doom's music is
MIDI, which would need a synthesiser. Instead, Freedoom's soundtrack is rendered on a PC once, packed to about a quarter
of its size and streamed from the card under the effects. Both play in om-emu. The camera run is still to come.[^emu1]

## Speed

Doom starts in about 5.6 seconds and then runs at about 16-20 frames a second, 50-63 ms a frame. Doom's own limit is 35
frames a second. The first camera build took 16 seconds to start, because the engine read every wall and sprite in
full, about 13 MB, only to use their headers. Reading the headers alone fixed that.[^cam1]

A profile in om-emu showed where the rest of the time went. Nearly two thirds of it was in one function, the palette
copy that turns each frame into the plane's 32-bit pixels. It worked channel by channel. A 256-entry colour table,
built only when the palette changes, halved the total work. The next build also keeps the drawing loops' pointers in
registers. It has not yet run on the camera.[^emu1]

An om-emu frame takes about a third of the camera's time, because om-emu does not model memory timing. Its frame times
are useful for comparing builds, not for predicting the camera.[^cam1][^emu1]

## What it taught us

The most useful result was a bug that had nothing to do with Doom. The first C builds reset the camera before they
printed a single line. The emulator ran the same image without a fault.

The cause was the loader's clear loop for the program's zero-filled data. It counted down by adding −4 and repeated
while the result was "higher". On this processor, adding −4 sets the carry flag, so "higher" was false after one word.
The rest of the data kept whatever the borrowed buffer held before, mostly `0xff`. The C library read its heap pointer
from that junk, and the first `malloc` wrote to a wild address.[^cam1][^code1]

The emulator missed it because its memory starts at zero, which is exactly what the clear loop should have left. Two
changes came out of it. The C kit's start code now clears its own data, so it no longer trusts any loader. Our
emulator setup can fill borrowed memory with junk and report any read of memory that was never written. **Test mods
with junk-filled memory** is now a standing rule.[^code1][^emu1]

The picture bug taught a second, smaller lesson. A plane has more settings than its address, size and format, and the
camera's own code sets them together. When a mod borrows hardware, it should copy everything the native code writes,
not only the settings that look relevant.

## Credits

- Doom by id Software, released as free software under the GNU GPL version 2. The port uses
  [doomgeneric](https://github.com/ozkl/doomgeneric) by ozkl, which is based on Chocolate Doom.
- Game data and music from the [Freedoom](https://freedoom.github.io/) project. The music was rendered with FluidSynth
  and the FluidR3 GM soundfont.
- Doom on other cameras came first: a Canon EOS 550D and a Nikon Z6 II.

## Further reading

- [C programs on the camera](c-kit.md): the kit Doom is built with.
- [Card mods](card-mods.md): how a mod is loaded from the card and stays resident.
- [Screen pictures and colour](../firmware/screen-pictures-and-colour.md): the button post function and its filter.
- [Drawing your own](../guides/drawing-your-own.md): the screen planes from a mod's point of view.
- [Frame pools and memory](../guides/frame-pools-and-memory.md): the picture buffers Doom borrows.

## Address reference

Stock E-M5 III 1.7 addresses for the firmware calls the port relies on. Doom itself ran with test firmware, and its
own addresses are not listed.

| what | stock 1.7 address |
|---|---|
| key state query | `0x60120227` |
| free-running tick counter read | `0x60022e5c` |
| card fopen, fread, fseek, ftell, fclose | `0x60631f63`, `0x606320f2`, `0x606321ea`, `0x60632180`, `0x60631f6c` |
| app-event post function | `0x60046008` |

*Stock firmware calls used by the port.*

## Sources and dates

The small numbers in the text point here. Each note says how a fact is known and when.

[^fw1]: Read in the E-M5 III 1.7 firmware, 2026-12-03 to 2026-12-06. See [Buttons](../guides/button-press.md) and [Card mods](card-mods.md).
[^code1]: Read in our Doom port, loader and C kit source, 2026-12-04 and 2026-12-05.
[^emu1]: Seen in om-emu, 2026-12-04 and 2026-12-05.
[^emu2]: Screens from om-emu, 2026-12-06, with the program from 2026-12-05 and the free Freedoom game data.
[^cam1]: Seen on our E-M5 III using test firmware, 2026-12-04. Our test firmware is based on the OM-5 II software.
[^cam2]: Measured on our E-M5 III using test firmware with a probe mod, 2026-12-03. Our test firmware is based on the OM-5 II software.

## History

- The first picture showed horizontal dashes. An early guess blamed the plane's read mode. The line read length was
  the real cause, found on 2026-12-04.

