# Card mods

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

A card mod is a small piece of our own code that lives as a file on the SD card. The camera loads it at start-up, and
a row in the camera's own menu turns it on or off. It changed how we test features on our own camera. Every change used
to mean flashing the whole firmware again, but now the camera is flashed once with a loader, a small addition to the firmware that reads mods from the card and
starts them, and each test feature after that is just a file on the card. The notes here are research, not a download.

Mods are written against our E-M5 III 1.7 card mod loader. The guide
[Writing a card mod](../guides/writing-a-card-mod.md) explains how a mod is put together, and the method behind the loader is technique 21 in [Modifying the firmware](../firmware/patching-techniques.md#21-load-feature-code-from-the-card).

> [!WARNING]
> We are not OM Digital Solutions or Olympus, and this project has no connection with them. We test carefully but not
> exhaustively, and we haven't tried every camera. Things can go wrong, including a camera that won't start. You use the
> loader and any mod at your own risk.

This page describes the fixed-slot loader built on the E-M5 III 1.7, version L5 with API version 4. It is flashed once
as part of a test firmware, and later test loaders differ in places. Addresses are E-M5 III 1.7 block0 addresses (base
`0x60021020`).

## Summary

- The camera is flashed once with a loader. After that each test feature is a file on the card.[^cam1]
- The loader hooks a late start-up callback in the firmware and creates one low-priority task. The task waits for every
  firmware section, reads the card, checks each mod and runs it.[^fw1][^cam1]
- In this loader, each mod is linked at its own fixed address, its slot, inside a RAM window the camera never uses, so
  nothing needs moving at load time. The loader refuses overlaps and anything outside the window.[^fw1]
- A mod is known by a 4-letter tag in its header, not by its file name. Its on/off choice is kept in the unused tail of
  the camera's saved settings, so it survives a normal power-off.[^fw1][^cam1] An Off choice can still
  [be lost](#onoff-table).
- Mods change firmware code only through the loader's patch helper. It checks the stock bytes, writes through the
  uncached view of memory (an address range that bypasses the processor's cache, since writing code through the cache
  resets the camera), writes the first byte last and reads back.[^fw1]
- In this L5 loader, holding OK at power-on with no update file on the card makes the loader skip the card, so no card
  mod loads.[^fw1] We saw this work on an earlier version of the loader. Starting without the mod card also leaves them
  unloaded.[^cam1] Read
  [what a safe start leaves out](#safe-start) first, because OK is also the camera's update key.

## Overview

The flashed firmware carries only the loader, and everything else comes from the card. The loader was installed as part
of a firmware update on our test camera. After that, we could change individual mods on the card without rewriting the
firmware. A mod can still disrupt camera operation. The checks catch a damaged file or one built for other firmware, but
they can't tell whether a valid mod's code is sound. A mod that behaves badly can be switched off from the menu if the
camera still runs, or removed by deleting its file on a computer. The loader itself is still flashed, so it goes through
the same pre-flash checks as any other build.

```mermaid
flowchart TD
  CB["late start-up callback<br/>(flashed hook)"] -- "create once" --> ML["MODLOAD task"]
  CARD[("SD card<br/>MODS folder")] -- "MOD00 to MOD15" --> ML
  ML -- "on/off per tag" --> TAB[("on/off table<br/>settings tail")]
  ML -- "copy, check, call entry" --> MOD["mod in its slot"]
  MOD -- "patch request" --> PH["patch helper"]
  MOD -- "tick record" --> TK["MODTICK task"]
  classDef focus stroke-width:3px
  class ML,PH,TK focus
```

*How a mod gets from the card into the running camera. The loader's parts have bold outlines.[^fw1]*

| from | to | what moves | path | started by | how often |
|---|---|---|---|---|---|
| start-up callback | MODLOAD task | task creation | firmware task create | flashed hook | once per power-on[^fw1] |
| card | MODLOAD task | mod files | firmware file calls | MODLOAD | once per power-on[^fw1] |
| MODLOAD task | mod | API table in `a0`, slot in `d0` | `calls` to the entry | MODLOAD | once per mod[^fw1] |
| mod | patch helper | a patch record | API word 14 | mod | per patch[^fw1] |
| MODTICK task | mod | row state, change flag | callback | MODTICK | every 50 ms or slower[^fw1] |

*Interfaces of the loader.*

## Start-up

The loader starts late in the boot, after live view is up. It hooks one place in the camera's start-up, and that hook
does nothing but create a low-priority task. The task then does the work, in this order. Because of its checks, a
truncated or wrong-version file is ignored.

1. The flashed hook sits on a late start-up callback. It only creates the MODLOAD task, once per power-on.[^fw1]
2. The task waits until all 10 firmware sections report ready, then waits 1 s more.[^fw1]
3. With no update file on the card and OK held, the loader stops before it opens any files. See [Safe start](#safe-start).[^fw1]
4. It opens `C:\MODS\MODS.LOG`, retrying 10 times a second apart for a card that mounts late. Without a `MODS` folder it loads no card mods.[^fw1]
5. It probes `MOD00.BIN` to `MOD15.BIN`, checks each header and updates the on/off table.[^fw1]
6. The [K2 menu page](#menu-page) decides which mods may load. K1 switches them on or off. A mod that needs a
   restart must also be On in K1. A mod you can switch while the camera runs loads even with K1 Off, provided K2
   allows it. The loader reads each valid mod that fits its slot through the uncached view, checks the sum and calls the entry.[^fw4]
7. It writes the log and sleeps, serving menu rescans.[^fw1]

The loader's own flag word lives in program memory and is reloaded from flash at every boot. A short sleep keeps memory
and so keeps the mods. A real power-off reloads them.[^fw1][^inf1]

### Safe start

A safe start leaves the card mods out for one power-on. It does no more than that, and the key depends on the loader.

- **OK is the updater's key first.** On the E-M5 III, holding OK can start the camera's own
  [card updater](../firmware/recovery.md#stage-2) before the main program runs, and with an update file in `DCOLYMP` it
  can write to flash. The updater knows [eleven kinds of file](../firmware/update-files.md#card-file-kinds), not only the
  usual one. The L5 skip comes much later, once the main program is up. L5 checks only the key and doesn't look for
  update files itself.[^fw1][^fw3]
- **The keys aren't the same in every loader.** L5 on the E-M5 III 1.7 uses OK. A later loader, for our XF2 test
  firmware on the E-M5 III, also has a safe start with INFO held. The evidence on this page for INFO is emulator screens
  ([Menu page](#menu-page)).[^emu3] Don't assume that either key works on another loader, body or project.
- **L5 can also skip the mods by itself.** As read in its source, it does so on the next start after two recorded
  unfinished starts in a row.[^fw1] That only helps if the camera gets far enough to run the loader's task and read the
  card.
- **It needs a real power-on.** By the code, switching off and on again quickly can keep the loaded mods running ([Limits](#limits)).
- **Only card mods are skipped.** The loader and any other change flashed into the firmware are still there. A camera
  that fails before the loader's task runs needs [Recovery](../firmware/recovery.md), not a safe start. We have no
  record of a safe start bringing back a camera that wouldn't start.

## Card layout

The loader looks for a fixed set of file names in one folder on the card, and writes a log there at every boot.

| file | what |
|---|---|
| `C:\MODS\MOD00.BIN` to `MOD15.BIN` | up to 16 mods, any order, gaps allowed |
| `C:\MODS\MODS.LOG` | written at every boot. The first line names the loader, base, API version and flags. Then one line per mod with tag, version and entry status. |

*Files the loader reads and writes.[^fw1]*

The slot names are fixed because no firmware directory-listing routine was found for the loader to use.[^fw1]

## Module file

A module is a 64-byte header and the image, little-endian.[^fw1]

| offset | size | field |
|---:|---:|---|
| 0 | 4 | magic `EMOD` |
| 4 | 1 | header version 1 |
| 5 | 1 | lowest API version the mod needs |
| 6 | 2 | header size, 64 |
| 8 | 4 | tag, 4 ASCII bytes, not 0 |
| 12 | 2 | mod version |
| 14 | 1 | flags. Bit 0 `F_ON` is On when first seen, bit 1 `F_LIVE` is loaded even if its K1 row is Off, and follows that row, bit 2 `F_LOW` patches below `0x60298000` |
| 15 | 1 | 0 |
| 16 | 4 | firmware id `0x13701700` (E-M5 III 1.7). Anything else is refused. |
| 20 | 4 | load address, 4-aligned, inside `0x61500000` to `0x61a00000` |
| 24 | 4 | image size, a multiple of 4 |
| 28 | 4 | entry address, inside the image |
| 32 | 4 | sum of the image's 32-bit words |
| 36 | 24 | name shown in the menu, ASCII, NUL-padded, 23 characters at most |
| 60 | 4 | header check, chosen so that the 16 header words sum to 0 |

*The module header.[^fw1]*

- Mods are linked at a fixed address. Each has its own slot in the window, and the loader refuses an overlap.[^fw1]
- A mod without `F_LIVE` is a restart mod. Turning it Off means it is not loaded at the next power-on, and its row
  shows a restart mark.[^fw1]
- `F_LOW` mods are listed last with a "!" mark, because they reach into code below the usual address range.[^fw1]

## Entry contract

Once a mod is loaded, the loader calls its entry. These are the rules a mod's entry has to follow so that the camera
keeps running as stock around it.

- The entry is called with `calls` on the MODLOAD task, on CPU0 in task context. `a0` holds the API table and `d0` the
  slot.[^fw1]
- Keep `d2`, `d3`, `a2` and `a3`. Return a status in `d0`, which the log records as `rc`. Return quickly, and start
  a task or use the shared tick for anything slow.[^fw1]
- Call firmware functions directly at their native address with the native register list and frame. On the MN103 a
  `call` carries the callee's frame, so a call through a pointer table cannot be right for every function.[^fw1]
- Every firmware address in a mod needs evidence from stock code. Our check tool compares each call's register list
  and frame with the stock callers of that function.[^fw1]
- A loaded mod is never unloaded during a power-on. Data shared with interrupts or other CPUs goes through the
  uncached view.[^fw1]

## API table

The table is handed over in `a0`. It only grows at the end. A mod checks the version at `+4` and the size at `+8`
before it uses a word.[^fw1]

| word | offset | content | since API |
|---:|---:|---|---:|
| 0 | `+0` | `EMAP` | 1 |
| 1 | `+4` | API version (L1 1, L2 3, L5 4) | 1 |
| 2 | `+8` | table size in bytes | 1 |
| 3 | `+12` | loader base version | 1 |
| 4 | `+16` | address of the on/off table | 1 |
| 5 | `+20` | address of the word that holds the runtime block pointer | 1 |
| 6 to 13 | `+24` | firmware addresses for file open, read, write and close, sleep, task create, key query and memory allocation, for reference only | 1 |
| 14 | `+56` | patch helper `mb_patch` | 2 |
| 15 | `+60` | `mb_patch_low`, for `F_LOW` mods only | 3 |
| 16 | `+64` | shared tick `mb_tick` | 4 |

*The loader's API table.[^fw1]*

## Patch helper

A mod calls `mb_patch` with `calls` and `a0` pointing at a record `{u32 address, u32 n, u8 stock[n], u8 new[n]}`.
It returns a status in `d0`.[^fw1]

- The allowed range is `0x60298000` to `0x61478000`, which is sections 2 to 10. `mb_patch_low` also allows code from
  `0x60022000`, but never the loader's own region or the boot copy's section table. `n` is 1 to 64.[^fw1]
- The current bytes must equal `stock`. If they already equal `new`, it returns 0 and writes nothing.[^fw1]
- It runs in a critical section, writes through the uncached view with byte 0 last, reads back, and then writes back
  and invalidates this core's cache. On a read-back mismatch it puts the stock bytes back.[^fw1]
- Status 0 means done, −1 a stock mismatch, −2 a failed read-back, −3 not allowed and −4 a protected region.[^fw1]
- Other cores' caches are not invalidated. Patch only code they cannot be running.[^fw1][^inf1]

> [!WARNING]
> Writing firmware code through the cached view resets the camera. Every code write must go through the uncached view,
> which the patch helper does for you.

### Hook sites

A hook is a 5-byte `jmp` to the mod's code. The site must follow three rules, which come from OMKit.[^ext1]

- The 5 bytes sit inside one 16-byte cache line.
- The displaced instructions don't depend on their own address. No branch, call, return, loop instruction or pc-relative
  load.
- No native code branches into the middle of the displaced bytes.

### Patch-list mods

A mod that only changes bytes needs no code. A builder wraps a ready-made body around a JSON list of sites. The body
checks every site first, and writes nothing if one differs. Row On applies all sites, and row Off puts them back.[^fw1]

## On/off table

The table lives in the tail of the camera's saved settings image, 136 bytes that the camera saves with its own settings
at power-off.[^fw1][^cam1]

- `+0` holds the marker `MDS\x01`. Without the marker the 136 bytes are cleared and the marker written.
- `+8` holds 16 entries of 8 bytes, `{u32 tag, u8 on, u8 flags, u16 version}`. Flag bit 0 means missing at the last
  scan. Flag bit 1 means its K2 row is Off, so it isn't loaded.[^fw4] Tag 0 is a free entry.
- At each scan a known tag keeps its choice and updates its version. A new tag takes a free entry, or the first missing
  one, with its header default. A tag with no file on the card is marked missing and keeps its choice.
- A live mod finds its own entry by tag and reads bit 0 of `on`.

*Layout and rules of the on/off table.[^fw1]*

An Off choice lasts only as long as this table. If the camera's saved settings are lost, the marker can go with them. The
loader then starts an empty table, and each mod gets the default in its header, which may be On. This follows from the
rules above, not from a camera test.[^fw1] Our camera has come back from one rescue with
[its settings reset](../firmware/recovery.md).

## Menu page

The menu page is how an owner sees and switches the mods. The loader adds a letter "K. Mods" to the Custom Menu, with two pages. K1 (Mods) has one Off and On row per mod it found, plus a row for the
camera's own Wi-Fi debug shell. K2 (Load mods) decides which mods the loader may load at the next power-on.[^fw4]

<p class="shots">
<a href="../images/mods-page-switches.webp"><img src="../images/mods-page-switches.webp" alt="The K1 Mods menu page" width="360"></a>
<a href="../images/mods-page-load.webp"><img src="../images/mods-page-load.webp" alt="The K2 Load mods menu page" width="360"></a>
</p>

*Left, the Mods page in the Custom Menu, where each row switches one mod on or off. Right, the second page, which picks the mods that load at the next power-on. Emulator screenshots of the loader on the stock 1.7 firmware, November 2026.*

Some mods switch on and off live from their row. Others patch something the camera reads once at start-up, so their
row is marked as needing a restart.

On our XF2 test firmware a later loader puts its page in the setup menu, as "6. Mods". The first row shows how many mods
loaded, and opens a list of which mods load at power-on. A mod can also bring its own setting rows, which sit under the
mod rows and work like any camera setting.[^cam2]

<p class="shots">
<a href="../images/mods-gear-page.webp"><img src="../images/mods-gear-page.webp" alt="The Mods page in the setup menu, with one On/Off row per mod" width="360"></a>
<a href="../images/mods-setting-rows.webp"><img src="../images/mods-setting-rows.webp" alt="A mod's own setting rows under the mod rows" width="360"></a>
<a href="../images/mods-loading-list.webp"><img src="../images/mods-loading-list.webp" alt="The Mod loading list, which picks the mods that load at power-on" width="360"></a>
</p>

*Left to right: the Mods page, a test mod's own setting rows, and the list of mods that load at power-on. Emulator
screenshots of our test firmware.[^emu3]*

While the mods load, a small badge at the top left counts them and then disappears. A box in the middle of the screen
appears only when something needs attention: a safe start with INFO held, which this later loader also has, or a mod that
failed to load. The pictures below show the start-up display in the emulator.[^emu3]

<p class="shots">
<a href="../images/mods-loading-badge.webp"><img src="../images/mods-loading-badge.webp" alt="The Mods 8/8 loading badge at the top left" width="360"></a>
<a href="../images/mods-safe-start.webp"><img src="../images/mods-safe-start.webp" alt="The safe start box" width="360"></a>
<a href="../images/mods-failed-box.webp"><img src="../images/mods-failed-box.webp" alt="The box after one mod failed to load" width="360"></a>
</p>

*The loading badge, the safe start box and the box after one mod failed to load. om-emu doesn't draw the plane these
use, so each was read from its buffer and laid over the emulator's live view screen.[^emu3]*

## Shared tick

API 4 adds one poll that all mods can share, so that each live mod no longer needs its own polling task. A mod calls
`mb_tick` from its entry with `a0` pointing at a 20-byte record in its own memory. It returns 0, or −1 if the tag has no
table entry.[^fw1]

| offset | size | field |
|---:|---:|---|
| 0 | 4 | next (set by the loader) |
| 4 | 4 | callback |
| 8 | 4 | tag |
| 12 | 2 | period while On, ms, 0 for changes only |
| 14 | 2 | period while Off, ms, 0 for changes only |
| 16 | 2 | time left (loader) |
| 18 | 1 | last state (loader) |
| 19 | 1 | table entry (loader) |

*The tick record.[^fw1]*

The task `MODTICK` (priority 55, 4 KB stack) wakes every 50 ms. It calls each callback with `calls`, `a0` = record,
`d0` = row state and `d1` = 1 on a change (also once at the first tick). Periods round up to 50 ms. Callbacks run one
after another on one task, so they return quickly and keep `d2`, `d3`, `a2` and `a3`. A mod may change its own periods
in the record.[^fw1][^emu1]

## Mods in C

Mods can also be written in C with our C kit. The output has the same header, fixed slot and entry contract as an
assembly mod. A C hook goes through the patch helper. A generated trampoline saves every register, calls the C function
with a pointer to the saved registers, and returns through the displaced instructions. C mods have run on our E-M5 III
with the stock 1.7 firmware plus a later version of the mod loader, including a file counter with two hooks. Doom ran on test firmware. See
[C mod kit](c-kit.md).[^fw2][^cam3]

## Examples

The loader runs on our E-M5 III using test firmware. Mods already working this way are focus stacking with any lens,
the 3 to 8 shot count, a red night view, an RGB clipping view and a few small fixes. The table lists the examples that
show each part of the interface.

| tag | kind | shows |
|---|---|---|
| HELO | restart, test | task creation, a card file write and a memory probe |
| REC2 | live, patch list | one reversible number change |
| LAMP | live, own code | a firmware call with its native frame, a card config file, the shared tick |
| FSTK, ALNS | live, patch list | focus stacking with 3 to 8 shots, and with any lens |

*Example mods. FSTK and ALNS are verified on E-M5 III.[^cam1]*

The full list, with what each mod does and its state, is on [Mod catalogue](mods-catalogue.md).

## Limits

A few limits follow from how the loader works. They decide what has to stay in the flashed firmware and when mods
reload.

- **Nothing loaded from the card runs during the boot.** Anything that has to act before the main program is ready
  stays in the flashed firmware. That includes boot guards and changes to what the boot copies.
- **Memory must be written through the right address.** The processor sees the same memory twice, once cached and once
  not. Writing code through the cached view resets the camera, so mods write through the uncached one.
- **By the code, a quick power off and on keeps mods loaded,** because that is not a real boot. If the switch is back on
  before the power-off finishes, the camera cancels it. We haven't tried this. A full power-off reloads them.
- **A short sleep keeps mods, a long one reloads them.** Sleep keeps memory for 5 minutes and then becomes a real
  power-off. On our camera the heat log mod kept its log through a 1-minute sleep and started a new one after a 6-minute
  sleep ([sleep and power-off](../firmware/sleep-and-power-off.md#camera-checks)).[^cam4]
- **L5 marks mods that patch below `0x60298000`.** Those rows are listed last with a "!" so it is clear they reach
  deeper into the firmware than the rest.

## Credits

The card-loader pattern comes from OMKit by necrostaz, which has run this way on the OM-5 II since October 2026. Some
of the safety ideas come from fenykl by atx. Keeping mod settings in the tail of the camera's own settings image
follows the Caduceus E-P7 and OM-3 projects.

## Further reading

- [Writing a card mod](../guides/writing-a-card-mod.md) shows how to make one.
- [Mod catalogue](mods-catalogue.md) lists every mod so far and how far each has got.
- [Doom](doom.md) is the largest program the loader has run.
- [Modifying the firmware](../firmware/patching-techniques.md#21-load-feature-code-from-the-card), section 21, has the loader's method and its pitfalls.
- [Saved settings and menu rows](saved-settings-and-menu-rows.md) explains the menu letter and how the rows are added.
- [Memory map](../hardware/memory-map.md) shows where the loader and the mods live.

## Address reference

| what | address |
|---|---|
| late start-up callback (hook site) | `0x6019c68c` |
| loader base (flashed, section-1 slack) | `0x6022d800` to `0x6022e800` |
| mod RAM window | `0x61500000` to `0x61a00000` |
| on/off table (settings tail +`0x39e00`) | `0x6240ae00` |
| patch helper range | `0x60298000` to `0x61478000` |
| firmware file open, read, close | `0x60631f63`, `0x606320f2`, `0x60631f6c` |
| sleep, task create, key query | `0x60051a24`, `0x60051d55`, `0x60120227` |
| critical section enter, leave | `0x60069e11`, `0x60069e5a` |
| cache write-back and invalidate | `0x600644ae` |

*Addresses used by the loader, E-M5 III 1.7.[^fw1]*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in our loader's source and checked against the E-M5 III 1.7 firmware, 2026-11-21 to 2026-11-22.
[^fw2]: Read in our C kit's source, 2026-12-05.
[^fw3]: Read from a flash backup of one E-M5 III, 2026-11-23 and 2026-11-30.
[^fw4]: Read in the L5 loader's source, 2026-12-29.
[^cam1]: Verified on E-M5 III, loader running on our camera since 2026-11-22.
[^emu1]: Seen in om-emu, 2026-11-22, with a tick test module.
[^ext1]: OMKit by necrostaz, the card-loader pattern on the OM-5 II. Credited on [Card mods](#credits).
[^inf1]: Inferred, 2026-11-22.
[^cam2]: Seen on our E-M5 III using XF2 test firmware, 2026-11-24 to 2026-12-06.
[^emu3]: Screens from om-emu, 2026-12-06, with the loader on our test firmware.
[^cam3]: Seen on our E-M5 III with the stock 1.7 firmware and a later version of the card mod loader, 2026-12-06 ([C mod kit](c-kit.md)).
[^cam4]: Seen on our E-M5 III with the stock 1.7 firmware and a later version of the card mod loader, 2026-12-06, from the heat log files.

## History

- 2026-12-29: the page gave OK as the safe-start key in one place and INFO in another without saying that INFO belongs
  to a later loader. It also said a broken mod file is caught by the checks, which only holds for damaged or mismatched
  files, and it said a saved on or off choice survives power-off without saying that lost settings can clear it.
- 2026-12-29: we said a "!" means that a mod needs a restart. It marks a mod that changes code below the usual address
  range. We also left out the second menu choice, which decides whether a mod is loaded, and gave the safe start as seen
  on L5. The camera check was on an earlier loader.
- The first loader (L0) had no patch helper. Mods wrote code themselves. The helper came with API 2.

