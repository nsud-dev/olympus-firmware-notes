# Writing a card mod

*New to these guides? Read [Before you start](before-you-start.md) and [MN103 primer](mn103-primer.md) first. The
dense reference is [Card mods](../features/card-mods.md).*

A card mod is a small file on the SD card that adds or changes something in the camera, without putting that change in
the firmware itself. It can be a few changed bytes, such as a longer movie limit, or a small program with its own row in
the menu. The file does nothing alone. A loader, already in the camera's firmware, has to find it at start-up, decide
whether it's fit to run and put it in memory.

This guide is about what that loader asks of a mod, and what the mod can ask of the loader. Read it to understand how a
card mod is put together, or to judge one. It isn't a build-along tutorial. Our loader and packaging scripts aren't
published, we don't share test builds, and there is no finished example to download.

The loader described here is L5, in our test firmware for the E-M5 III based on version 1.7. It refuses a file built for
another camera or firmware, a file whose checksum fails and anything that would land outside its memory window, and it
logs the reason to the card. A byte-change mod makes one more check. It looks at each place it is about to change, and
writes nothing if one of them doesn't hold the stock bytes.

**OK can start the updater first.** With an update file on the card it can write to flash before L5 runs. With no update
file, holding OK at power-on is meant to make L5 skip the mods. We've seen that with an earlier version of the loader, on
a camera that started. We don't know whether it would get a camera out of a failed start. Later loaders differ ([safe start](../features/card-mods.md#safe-start)).

> [!WARNING]
> We are not OM Digital Solutions or Olympus, and this project has no connection with them. We test carefully but not
> exhaustively, and we haven't tried every camera. Things can go wrong, including a camera that won't start. You use the
> loader and any mod at your own risk.

[Card mods](../features/card-mods.md) explains the idea for people who only want to know what they do.

## Key points

- L5's interface is called API version 4. Later loaders differ.
- Each mod has a fixed place in memory. The loader checks that the mod fits there before it runs the mod.
- The camera remembers two choices for each mod, on two Custom Menu pages. K1 (Mods) switches the feature on or off.
  K2 (Load mods) decides whether the loader may load the mod at the next power-on.
- A live mod can follow K1 while the camera runs. A restart mod takes its setting at power-on.

## Start-up

The **loader** is a small part of the test firmware already in the camera. Late in start-up, after live view is up,
the firmware starts a low-priority task called MODLOAD. This leaves the main start-up code free to carry on.

1. MODLOAD waits for all ten sections of the main program to report ready, then waits one more second.
2. With no update file on the card, holding OK at power-on stops MODLOAD before it opens the card log.
   Starting without the mod card also leaves the mods unloaded. The loader itself stays in the firmware.
3. On a normal start MODLOAD opens `MODS\MODS.LOG` on the card. If it cannot open the log after ten attempts,
   it skips the mods.
4. It looks for the 16 numbered files from `MOD00.BIN` to `MOD15.BIN` in the `MODS` folder. It checks each
   **header**, the part of the file that describes the mod, and uses the valid headers to update the saved
   choices and name the menu rows.
5. For each mod the settings allow, MODLOAD checks for overlap with mods already loaded. If the area is free,
   it copies the image (the mod's code and data) into its fixed area in RAM, called a **slot**. If the image
   checksum matches, it calls the **entry point**, the first part of the mod to run.

A row can therefore appear even if the image fails its check. The [header](../features/card-mods.md#module-file)
and the image have separate checksums. A checksum is a number calculated from the contents to detect damage.

After two recorded unfinished starts in a row, L5 skips loading the mods on the next start. It still makes
the menu rows.

## The two menu pages

The loader uses the name in the header for the menu row and a four-character **tag** to remember the choices.
Moving a mod from `MOD03.BIN` to `MOD07.BIN` keeps its choices because the tag stays the same. The camera
saves the table with its other settings at normal power-off.

For the numbered files, the loader checks K2 (Load mods) first. With K2 Off, it skips the mod even if K1 (Mods)
is On. With K2 On, the kind of mod determines what K1 does.

- A **restart mod** loads only if K1 is On at power-on. Its row carries a restart mark. The loader checks
  the setting at start-up, so the mod itself has no need to watch the row.
- A **live mod** loads even if K1 is Off. It watches K1 and changes the effect while the camera runs.
  For example, the movie limit mod restores the original setting when it sees a change to Off. Its code stays in RAM.

The [Custom Menu](../features/card-mods.md#menu-page) has room for 12 mods on each K page. The loader fills
the rows in file number order, taking ordinary mods first. It then uses any remaining rows for mods flagged
to change code below the usual address range. K1 marks those with a "!" after the name. The loader still
checks all 16 numbered files, so a mod without a visible row can load.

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

A mod can also call a camera function, such as the one that blinks a lamp. Mods can be written in MN103
assembly or in C. The [C mod kit](../features/c-kit.md) covers C.

MODLOAD calls the [entry point](../features/card-mods.md#entry-contract) with the MN103 `calls` instruction.
It passes two values in processor registers.

- `a0` points to the **API table**, which gives the interface version, the location of the on/off table and
  the loader's helper functions.
- `d0` gives the mod's slot, its file number, such as 3 for `MOD03.BIN`. The header gives the address in RAM.

The entry preserves `d2`, `d3`, `a2` and `a3` and returns a status in `d0`, which the loader writes to the card log.
MODLOAD waits for that return before it starts the next mod, so the entry should return quickly. A mod can give slow
work to a task of its own.

### The lamp example

A small restart mod could ask the camera to blink a lamp for 200 ms on and 300 ms off, then return status 0, which shows
at a glance that the mod ran. We think channel 4 controls the front lamp. We haven't run this example on the camera.

The [status lamp mod](../features/mods-catalogue.md#status-lamp), LAMP, is a separate live mod built on the same call.
It works in our emulator, which has no lamp. It was also on the card we used with XF2 test firmware, but we have no
record of what the lamp did, so the channel is still unconfirmed.


The lamp call illustrates why the calling convention matters. On the MN103, a `call` specifies which registers to save
and how much stack space the function uses (its **frame**). Those details vary by function. The mod calls the firmware
function directly with the register list and frame its stock callers use. The [API
table](../features/card-mods.md#api-table) lists a few firmware addresses for reference, but the mod calls each one
directly at its own address, never through the table.

## The mod file

There is no standard linker for this target, so a small script of ours links the assembly at the mod's fixed address.
The loader cannot move code as it loads it, which is why each mod has its own slot.


Our packaging script, which isn't published, adds the 64-byte header. It starts with the identifier `EMOD` and includes the
tag, target firmware, minimum API version, load address, image size, entry point, image checksum and menu name.

## Changes to a live row

A live mod can run its own task to check the [on/off table](../features/card-mods.md#onoff-table) every few
hundred milliseconds. Each check wakes the processor even when nothing has changed.

API version 4 lets mods share one task, MODTICK. Every 50 ms it checks the rows for the mods that registered
with it. Each mod supplies a 20-byte record with a **callback** (a function the task calls) and two intervals,
one for On and one for Off.

The [shared tick](../features/card-mods.md#shared-tick) calls the function once on the first tick so the mod knows its
initial state. It calls again when it sees a change. An interval of zero leaves out the extra timed calls for that
state. The callback has to return quickly because other mods wait their turn on the same task. A mod meant to run on
older loaders checks the API version and starts its own task below version 4, as the status lamp mod does.

## Hooks into running code

A **hook** diverts execution from the camera's own code into a mod and back. The mod takes over a few instructions and
runs them elsewhere. A card mod arrives too late to intercept code that has already run during start-up. In some cases a
small routine flashed into the firmware can call through a pointer that the mod fills in once it has loaded.

The [patch helper](../features/card-mods.md#patch-helper) checks and writes the change. It bypasses the processor's
cache because writing code through the cache resets the camera. Writing the first byte last means the jump only takes
effect once all of it is written. Other cores may still have older copies in their caches, so a mod only hooks code
those cores cannot be running, in practice code that runs only once the feature is switched on.

The [hook site](../features/card-mods.md#hook-sites) has other limits. The 5-byte jump must fit in one
16-byte cache line, the block the cache handles as a unit. The displaced instructions must work at their new
location, and no stock code may branch into the middle of them.

## Testing

We require a pass on the address checks and an emulator run before handing a mod over for a camera test.
The address checks compare the mod file with the stock firmware. For direct firmware calls,
our mod checker, which isn't published, looks for a stock call with the same target, register list and frame. Other absolute firmware
addresses it checks need a match in stock code or a documented exception. These checks cannot tell us
how the mod will behave.

Our om-emu test uses an emulator-only image and a simulated card with a `MODS` folder. The test script
starts the loader with the firmware sections marked ready. This test cannot run a mod whose image extends
past the end of the main program image.

On the camera, [the loader log](../features/card-mods.md#card-layout) identifies the loader and API version.
The state for each file number distinguishes a loaded mod from one skipped by the settings or rejected by
a check. For a valid header the log includes the tag and version. The return code has meaning only if the
entry ran. Even then, a successful return says nothing about work the mod does later.
A start with OK held and no update file skips the scan, so any log left on the card is from an earlier start.

If a card mod stops the camera from starting, start without the mod card and delete the mod's file on a computer. If the
camera still doesn't start with the mod card out, go to [Recovery](../firmware/recovery.md). That failure doesn't show
whether the mod was at fault. By the code, a quick off and on can [keep loaded mods in memory](../features/card-mods.md#limits), and a
bad saved setting can outlast both the card and a reflash.

L5 is also meant to skip card mods when OK is held with no update file on the card. We have seen that with
an earlier version of the loader, on a camera that started, not on one that wouldn't.

## Further reading

- [Card mods](../features/card-mods.md) has the header layout, the API table, the on/off table and the tick record.
- [Modifying the firmware](../firmware/patching-techniques.md#21-load-feature-code-from-the-card) covers the loader
  method and its pitfalls.
- [Settings and menus](settings-and-menus.md) explains how the camera saves a menu choice at power-off.

Sources include [L5 start-up](../features/card-mods.md#start-up), the [module format](../features/card-mods.md#module-file),
the [shared tick](../features/card-mods.md#shared-tick) and the [mod examples](../features/card-mods.md#examples).

## History

- 2026-12-29: we gave the safe start as seen on L5. The camera check was on an earlier version of the loader. We also gave
  the quick off and on as fact. It is read in the code and hasn't been tried.
