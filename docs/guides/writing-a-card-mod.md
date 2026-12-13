# Writing a card mod

*New to these guides? Read [Before you start](before-you-start.md) and [MN103 primer](mn103-primer.md) first. The
dense reference is [Card mods](../features/card-mods.md).*

A card mod is a small file on the SD card that adds or changes something in the camera. Our test loader reads these
files at start-up and is strict about what it runs. It refuses a file built for another camera or firmware, a file whose
checksum fails and anything that would land outside its memory window, and it logs the reason to the card. Holding OK at
power-on skips every mod, as long as there is no update file on the card. A byte-change mod first checks that each place
it changes still holds the stock bytes, and writes nothing if one doesn't. This guide describes those checks and the
module interface. We don't share test builds.

> [!WARNING]
> We are not OM Digital Solutions or Olympus, and this project has no connection with them. We test carefully but not
> exhaustively, and we haven't tried every camera. Things can go wrong, including a camera that won't start. You use the
> loader and any mod at your own risk.

[Card mods](../features/card-mods.md) explains the idea for people who only want to use them.

## The loader in brief

The loader is a small piece of code in the flashed firmware. It starts late in the camera's start-up, after live view is
up, and does its work on a task of its own.

1. It waits until every part of the main program has loaded.
2. It skips all mods if OK is held and there is no update file on the card.
3. It opens the card's `MODS` folder and looks for `MOD00.BIN` to `MOD15.BIN`.
4. It checks each file's header and checksum, and refuses anything meant for another camera or firmware.
5. It copies each mod that is switched on into its own slot of memory, and calls its entry point.

The loader also keeps a small table of which mods are on or off. That table lives in an unused corner of the camera's
saved settings, so it survives power-off. Each mod gets a row on the "K. Mods" page of the Custom Menu, named from its
header. Nothing in the mod has to build that row.

A mod is identified by a four-letter **tag**, not by its file name. Renaming `MOD03.BIN` to `MOD07.BIN` keeps its on/off
choice.

## Two kinds of mod

A **restart mod** is loaded only if its row was On at power-on. Switching the row changes nothing until the next
start-up. The menu marks such rows with a restart hint. This is the easiest kind to write, because the mod only runs
once.

A **live mod** is always loaded. It watches its own row and turns its effect on and off while the camera runs. The movie
limit mod works this way. Its row puts the stock bytes back the moment it is switched off.

A third flag marks a mod that patches deep in the firmware, below the range the loader normally allows. Such rows are
listed last with a "!" after the name.

## Byte-change mods

Many useful changes are a few bytes in the firmware, and these need no code of their own. A byte-change mod lists each
place it changes, with the stock bytes and the new bytes, and it is careful about them.

- At load it checks every place still holds its stock bytes, or already holds the new ones. If any place differs, it
  writes nothing and logs which one failed.
- Each change goes through the loader's patch helper. That helper writes through the uncached view of memory, writes
  the first byte last and reads the result back.
- Row On applies every change. Row Off puts the stock bytes back.

Good places only run at a clear moment, such as the start of a recording. A row can only change in the menu, so a
switch never lands in the middle of a shot.

## A mod with its own code

Anything beyond byte changes needs code. Mods are written in MN103 assembly or in C. This guide uses assembly, and
[C mod kit](../features/c-kit.md) covers the C kit. The loader
calls the entry point with the `calls` instruction and passes two things.

- `a0` points at the loader's **API table**. That table has the API version, the address of the on/off table and the
  loader's helpers.
- `d0` is the slot number.

The entry must keep `d2`, `d3`, `a2` and `a3`, return a status in `d0` and return quickly. The loader writes that status
into `MODS\MODS.LOG`, which makes it the first thing to read when a mod misbehaves. Anything slow belongs on a task the
mod starts itself, or on the loader's shared tick (see below).

Here is a whole restart mod. It starts the front lamp blinking, which shows at a glance that the mod ran. It has not been
run on the camera. The tested version of the same idea is the LAMP mod.

```
pseudocode: blink the front lamp
entry:
    save the registers the stock callers save, and make the same 8-byte frame
    point a0 at a request {channel 4, 0, on 200 ms, off 300 ms}
    call the stock lamp routine 0x60122685 with the stock callers' register list and frame
    return status 0 (fine), restoring the registers
```


Two rules show up even in this tiny example.

**Call firmware at its own address, with its own frame.** On the MN103, the `call` instruction carries the register list
and stack frame of the function being called. Copy both from a stock caller of that function. The API table lists a few
firmware addresses for reference, but you call them directly, never through the table.

**Every firmware address needs evidence.** `modcheck.py` checks that each call in the mod uses a register list and frame
that the stock firmware also uses for that function. It also checks that every other firmware address the mod loads
appears in stock code. A mod is not handed over without a pass.

## Building it

There is no linker for this target, so a small script does the job. Mods are linked at a fixed address with no
relocation, which is why each mod has its own slot.


`mkmod.py` writes the 64-byte header. That header holds the magic word `EMOD`, the tag, the firmware the mod is for,
the load address, the size, the entry point, a checksum over the image and the name shown in the menu.

## Following the row

A live mod has to know when its row changes. There are two ways.

**Its own task.** The mod starts a task that wakes every few hundred milliseconds, finds its tag in the on/off table
and acts on a change. This works on every loader version, but each such task wakes the processor for nothing most of the
time.

**The shared tick.** Since API version 4, the loader runs one task that serves every mod. A mod hands it a 20-byte
record with a callback and two periods, one for when the row is On and one for when it is Off. The loader calls back
when the row changes and, if asked, at the chosen period. A period of 0 means "only on changes". The callback runs on
the loader's task, so it must return quickly.

A mod that should also run on an older loader checks the API version first and starts its own task when it is below 4.

## Hooks into running code

A mod that changes behaviour, rather than a constant, needs a hook. A hook is a jump written over a few instructions of
stock code, sending the camera into the mod and back.

The loader's patch helper writes hooks safely, but the site still has to be chosen with care.

- A hook is a 5-byte jump. It must sit inside one 16-byte cache line.
- The instructions it replaces must not depend on where they are, because they now run somewhere else.
- Write through the uncached view of memory. Writing code through the cached view resets the camera.
- The helper writes the first byte last, so the jump only becomes live once it is complete.
- Other processor cores do not see the change at once. Only hook code they cannot be running, which in practice means
  code that only runs once the feature is switched on.

Some places cannot be hooked from a card at all. Anything that has to act during start-up runs before the loader
exists, so it must stay in the flashed firmware. Hooks that break the rules above can be flashed as fixed trampolines
that call through a pointer the mod fills in.

## Testing

Run every mod in om-emu before it goes near a camera. `run_mods_emu.sh` builds an emulator-only image with the mods in
place, puts a card with the `MODS` folder into the emulator and starts the loader. Mods whose slot ends above the end of
the main program image cannot run there yet.

On the camera, read `MODS\MODS.LOG` after the first power-on. Its first line names the loader version. Each mod then
gets a line with its tag, version and the status its entry returned.

If a mod stops the camera from starting, hold OK while switching on, with no update file on the card. The loader then
loads no mods. Switch the mod off in K. Mods or delete its file.

## Further reading

- [Card mods](../features/card-mods.md) has the header layout, the API table, the on/off table
  and the tick record.
- [Modifying the firmware](../firmware/patching-techniques.md), section 21, has the loader method and its pitfalls.
- [Settings and menus, a walk-through](settings-and-menus.md) explains how the K. Mods rows are made.

