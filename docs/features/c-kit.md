# C mod kit

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

The camera's main processor runs firmware written mostly in C and C++. Until recently our own additions to it were
written in assembly, one instruction at a time, which is slow to write and hard to review. A small kit now lets us write
camera programs and card mods in ordinary C instead, with the standard C library, files on the card and a clock.

The kit uses a stock GNU compiler for the camera's MN10300-family processor, not the camera maker's tools. It was first
built to run Doom and was then split into a camera-independent core and a part for each target. The notes here are
research, not a download. The kit's camera-independent core may be published separately later.

> [!WARNING]
> We are not OM Digital Solutions or Olympus, and this project has no connection with them. We test carefully but not
> exhaustively, and we haven't tried every camera. Things can go wrong, including a camera that won't start. You use the
> loader and any mod at your own risk.

## Summary

- The kit uses a stock GNU toolchain: Binutils 2.42, GCC 14.2 (C only) and newlib 4.4 for `mn10300-elf`, plus the
  GDB 15.1 MN10300 simulator. No vendor compiler is needed.[^fw3]
- It compiles for the base MN10300 instruction set. The firmware never uses the AM33 extensions in real code, so we
  don't either. Floating point is done in software.[^fw3][^fw1]
- A program is linked once and packed with a list of the addresses to fix up, so a loader can place it in any memory
  block it borrows.[^fw3]
- C calls a firmware function through a small generated bridge (a shim), because GCC passes arguments differently from
  the firmware's own compiler. The shim copies the call frame the firmware's own callers use.[^fw3][^emu1]
- Resident mods can hook firmware code. The hook replaces a few instructions with a jump to a trampoline, a short piece
  of generated code that saves every register, calls C with a pointer to them, runs the replaced instructions and jumps
  back.[^fw3][^emu2]
- Doom runs on our E-M5 III using test firmware.[^cam1] The self-test passes 45 of 45 in the simulator and in the om-emu
  camera emulator.[^fw3][^emu1] C mods, including one with two hooks, run on our E-M5 III with the stock 1.7
  firmware plus our mod loader.[^cam2]

## Toolchain

Everything is built from the official GNU sources, so anyone can reproduce the kit without vendor tools. A program has
one entry function, and everything in standard C works, including `printf`, files, `malloc`, `setjmp` and `exit`.
Output goes to a log file on the card, which stays readable even if the camera hangs.

| piece | version | notes |
|---|---|---|
| binutils | 2.42 | `mn10300-elf`, with `ld` |
| GCC | 14.2.0 | C only, no threads, no shared libraries, newlib |
| newlib | 4.4.0.20231231 | no supplied system calls, small reentrancy, nano malloc, float and long long `printf` |
| GDB simulator | 15.1 | `mn10300-elf-run`, used as the PC test target |

*The kit's toolchain, built from source in 20 to 30 minutes on 8 cores.[^fw3]*

- newlib needs `--enable-newlib-io-float`. Without it `printf("%f")` skips its argument and a following `%s` crashes.
  The self-test found this.[^fw3]
- The calling convention of plain GCC for MN10300 differs from the firmware's. The firmware's compiler keeps integers
  and pointers in separate register classes (`d` and `a`). GCC passes the first two arguments in `d0` and `d1`
  whatever their type. The shims below bridge the two.[^fw3][^fw1]

## Core and targets

The kit runs two kinds of program. **Apps** run once, when you ask for them. The card mod loader borrows a large block
of the camera's memory, loads the app into it and runs it on its own task. Doom is an app. **Card mods** stay in memory
from power-on. They are small, live in a fixed slot and can hook into the running firmware, following the same rules as
the [card mods](card-mods.md) written in assembly. Both build from the same core.

The core has no camera addresses. A target supplies five things.[^fw3]

| target part | what it provides |
|---|---|
| `target.ld` | link base and firmware symbols |
| `target.h` | transfer buffer size and view, microsecond wrap mask, heap top |
| `plat_<name>.c` | file open, read, write, close, seek and tell, a microsecond clock, sleep |
| start-up `.s` | entry from the loader |
| shim `.s` | firmware calls |

*What a target adds to the core.[^fw3]*

- The core provides the newlib system calls, a log (stdout and stderr go to a card file that is opened, appended and
  closed on every flush), a millisecond clock and `exit` from any depth back to the loader.[^fw3]
- The heap runs from the image end to the end of the borrowed block, less 64 KB. In a 32 MB block that is about
  30 MB.[^fw3]
- File names map to `C:\MODS\<app folder>\<NAME>` in 8.3 form. No firmware delete call is known, so `remove` fails and
  `rename` copies.[^fw3]

## Image format

Version 1, little-endian.[^fw3]

| offset | size | field |
|---:|---:|---|
| 0 | 4 | magic `DMIM` |
| 4 | 4 | version, 1 |
| 8 | 4 | link base |
| 12 | 4 | file size |
| 16 | 4 | memory size, with bss |
| 20 | 4 | entry offset |
| 24 | 4 | relocation count |
| 28 | 4 | maximum size, memory plus heap floor (8 MB default) |

*The 32-byte image header. The image bytes and then one u32 per relocation follow it.[^fw3]*

Each relocation is the offset of a 32-bit word. The loader adds the move to it. With bit 31 set, the word is a
pc-relative word aimed at a fixed address, such as a firmware function, and the loader subtracts the move
instead.[^fw3]

A reference loader in Python links the self-test at two bases and checks that moving one gives the other byte for
byte.[^fw3]

## Calling the firmware

The camera's processor has an unusual calling convention, and it is the main thing that makes C on this camera hard.
The kit solves it with small generated bridges, one per firmware function a program uses. Only functions whose native
callers all agree are offered.

An MN103 `call` instruction names the callee's register save list and stack frame size. A caller that gets either
wrong corrupts the stack. So every call into the firmware must copy the frame the firmware's own callers use.[^fw1]

A shim does three things.[^fw3]

1. It takes the C arguments from GCC's registers and stack.
2. It moves them into the registers the firmware function reads, integers to `d0` and `d1` and pointers to `a0` and
   `a1`, in that order.
3. It calls the function with the native register list and frame, and returns the result in GCC's register.

The table of usable functions is generated from our analysis of the firmware. A function is offered only when four
things hold.[^fw3][^fw2]

- Every native caller uses the same frame.
- The function takes no stack arguments.
- Its input registers are known.
- Its body is unchanged from the firmware version our analysis is based on.

For the test firmware this gives about 42,500 functions. The build makes a shim only for the functions a program
actually calls. A checker then compares every call in the image with the stock code.[^fw2][^fw3]

The 13 hand-written shims used by Doom come out byte for byte the same from the generator. In om-emu, one card file read
through a hand shim and through a generated shim gave the same handle, count, position and bytes.[^fw3][^emu1]

> [!NOTE]
> Functions with stack arguments (about 1,000) and functions only reached through pointers are not covered yet. Hand
> shims can pass native stack arguments where needed, for example task creation.

## Resident mods and hooks

A card mod in C can hook a spot in the firmware. When the camera reaches it, a generated piece of code saves every
register and calls a C function with a pointer to them. The function can read or change the registers, and the camera
then carries on as before.

For the loader described on [card mods](card-mods.md), a resident mod is linked at its own fixed slot with the loader's
64-byte module header, the same contract as an assembly mod. Start code clears bss and calls `mod_entry(slot, api)`. The
kit adds a task macro, a shared-tick gate and hooks.[^fw3] The C mods in the test table ran on the camera with a later
version of that loader.[^cam2]

A hook site gets a 5-byte `jmp` to a trampoline. The trampoline does five things.[^fw3]

1. It saves `d2`, `d3`, `a2`, `a3` and the other registers with one `movm` (48 bytes), and saves `psw`.
2. It calls `void func(struct ckm_regs *r)`.
3. It restores every register, including any change the C function made through `r`.
4. It runs the displaced instructions.
5. It jumps back after the site.

*The hook trampoline.[^fw3]*

Two facts behind it were checked in the GDB simulator. The `movm` save layout is lar, lir, pad, mdr, a1, a0, d1, d0, a3,
a2, d3, d2 from the stack pointer up, and `add n,sp` leaves `psw` alone.[^emu3]

The builder refuses three kinds of site.[^fw3]

- A displaced instruction that is a branch, call, return or loop instruction, or that uses pc.
- A `jmp` that would cross a 16-byte line.
- A site where native code branches into the middle of the displaced bytes. One pass over the whole block0 finds these.

The hook is installed through the loader's patch helper, which checks the stock bytes and writes the first byte
last.[^fw3]

> [!WARNING]
> A hook function runs on whatever task, CPU or interrupt reaches the site. It must not do file I/O, wait or take locks.
> Keep it to counters and flags, and leave the work to the mod's own task.

## Tests

Each program runs first in the PC simulator, then in the om-emu camera emulator, and only then on a camera. The table
lists what has been checked at each stage.

| test | where | result |
|---|---|---|
| self-test, 45 checks (formatting, floats, files, heap, `setjmp`, `atexit`, constructors) | GDB simulator | pass[^fw3] |
| same self-test | om-emu | 45 of 45[^emu1] |
| packer, two link bases | PC | byte-identical move[^fw3] |
| generated against hand shims, one card file read | om-emu | identical[^emu1] |
| a heat-log mod ported from assembly to C | om-emu | 7 log files byte-identical except one timing word, 1,396 bytes against 964[^emu2] |
| hook on the card-file open | om-emu | exactly the 3 probe opens seen, path in `a0`, file intact[^emu2] |
| Doom | our E-M5 III using test firmware | playable[^cam1] |
| hello, settings and heat-log mods with the card mod loader | our E-M5 III, stock 1.7 | pass[^cam2] |
| a mod with two hooks (card read and card write counter) | our E-M5 III, stock 1.7 | pass, counts written, camera normal[^cam2] |

*Test results.*

## Contact

If you work on C programs or mods for another Olympus or OM System camera and want to compare notes, you are welcome to
get in touch. Use the corrections link at the bottom of this page.

## Credits

The kit is in the line of other C frameworks for these cameras. OMKit by necrostaz builds C modules for the OM-5 II and
gave us the card-loader pattern. fovea, a fenykl fork, builds C plugins with generated firmware bridges for the E-PL3
and E-M10 II. om-startrack builds C patches for the OM-1. Magic Lantern and CHDK did the same for other brands long
before. The kit uses GCC, binutils, newlib and the GDB simulator, each under its own licence.

Our kit targets the E-M5 III and includes a full C library, so it can run standard C programs such as Doom. Its bridges
cover tens of thousands of firmware functions.

## Further reading

- [Card mods](card-mods.md) explains the loader that runs the programs.
- [MN103 primer](../guides/mn103-primer.md) explains the processor and its calling convention.

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the E-M5 III 1.7 firmware. See the [MN103 primer](../guides/mn103-primer.md) and [CPU notes](../hardware/mn103-cpu.md).
[^fw2]: Generated from our function map of the firmware, 2026-12-05.
[^fw3]: Read in our C kit's source and build scripts, 2026-12-04 and 2026-12-05.
[^emu1]: Seen in om-emu, 2026-12-04 and 2026-12-05.
[^emu2]: Seen in om-emu, 2026-12-05. Later camera runs are listed separately.
[^emu3]: Checked in the GDB MN10300 simulator, 2026-12-05.
[^cam1]: Seen on our E-M5 III using XF2 test firmware, 2026-12-04.
[^cam2]: Seen on our E-M5 III with the stock 1.7 firmware and a later version of the card mod loader than the one on [Card mods](card-mods.md), 2026-12-06.

## History

- 2026-12-29: a note still said that C mods hadn't run on a camera. They ran on 2026-12-06.[^cam2]
- The first kit had only hand-written firmware shims. The generated bridges replaced them on 2026-12-05 with identical
  output.

