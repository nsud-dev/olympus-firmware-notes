# MN103 primer

<!-- house style -->

*New to these guides? Read [Before you start](before-you-start.md) first.*

When the E-M5 III 1.7 starts, a small loop copies 6 KB of helper code (memcpy, memset and the watchdog kick) into a
small local memory. The loop is a handful of one- and two-byte instructions, repeated by the CPU's hardware loop. Later,
when code calls a function, the call instruction itself can set up that function's stack frame.

## Key points

- The E-M5 III main program uses four data registers and four address registers for ordinary work.
- A direct call can build the callee's frame. The matching return uses the same register list and frame size.
- Most multiplies in the main program go through the UDF helper, which also handles the single-precision
  operations in the firmware's float library.
- Argument registers and call-site frames point to Panasonic's C++-capable cc103 toolchain family. The exact release
  remains unknown.

## 1. Origins

The MN10300 is a 32-bit CPU family that Matsushita (Panasonic) designed in the 1990s for its own consumer electronics.
The **AM33** is a later member with extra registers and instructions. GNU binutils calls the variant in this camera
`am33-2`. GNU tools still support the family, and Linux once had a port for it.

Olympus's system-on-chip (TruePic) was designed with Panasonic, which is how the MN103 ended up as its control CPU. The
image processing doesn't run on it. That is done by the image engine and other dedicated blocks. The MN103 runs the
camera's logic. That covers menus, the shooting sequence, file writing, and talking to the lens and the stabiliser.

The main programs examined on the E-M5 III, E-M1 III, OM-5, OM-5 II, PEN-F, OM-1 and OM-1 II share an instruction
set and load base. Each body still has its own code and hardware interfaces.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| CPU identified | `cpu_rec`, then clean disassembly with `objdump -m am33-2` | [code] |
| same instruction set and load base 0x60021020 on the listed bodies | [MN103 CPU](../hardware/mn103-cpu.md#what-the-cpu-is) | [code] |
| family history (Matsushita, 1990s, Linux port) | general knowledge, not from the firmware | [inferred] |

*How the CPU was identified, and where the shared load base is recorded.*

Sources: [MN103 CPU](../hardware/mn103-cpu.md), [Chip overview](../hardware/soc-overview.md).
</details>

## 2. Registers

The register set is small and split by purpose, a little like the Motorola 68000:

- **Four data registers, d0 to d3**, for arithmetic.
- **Four address registers, a0 to a3**, for pointers, including addresses used by loads and stores.
- **sp**, the stack pointer.
- **mdr**, the multiply/divide register. It holds the upper half of a multiply result, and it also holds the return
  address after a call.
- **psw**, the status word, which holds the condition flags and the interrupt mask.
- **lir and lar**, the loop registers used by the hardware loop.

The AM33 adds eight more general registers (r0 to r7) and some three-operand instructions. A scan of
4.1 million stock instructions found none of those extended encodings. Whether the real core executes them remains
open.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| no AM33-only encodings in stock code | scan of block0 | [code] |
| register roles | Panasonic cc103S manual (Pub.No.13220-010), binutils opcode table | [code: vendor doc] |

*Sources for the register roles and the absence of AM33 instructions.*

Sources: [MN103 CPU](../hardware/mn103-cpu.md#am33-only-instructions-dont-use-them).
</details>

## 3. Small instructions

MN103 instructions are anything from one to seven bytes long. The common ones are short. Copying one register to
another, clearing a register, adding 4 to a pointer and shifting left by two are all single bytes. Across the 102,113
surveyed functions, more than a quarter of the instructions are one byte and over two thirds are one or two. The average
is 2.55 bytes.

With four registers of each kind, a register operand can fit in two bits. That helps keep common instructions
short. Moves account for 46% of the instructions in the scan.

| instruction form | bytes | effect |
|---|---|---|
| `mov dS,dD` | 1 | copy one data register to another |
| `clr dD` | 1 | clear a data register |
| `inc4 aD` | 1 | add four to an address register |
| `mov (address16),dD` | 3 | load a word from an address encoded in 16 bits |
| `call target16,[regs],N` | 5 | call with a 16-bit relative displacement and frame operands |
| `mov immediate32,aD` | 6 | load a 32-bit constant into an address register |

*Illustrative operand notation. S and D stand for source and destination.*

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| length and instruction counts | 102,113 functions, 4.80 million instructions | [code] |
| lengths of the example forms | block 0 instruction survey and task-start code | [code] |

*Sources for the instruction counts and lengths.*

Sources: [MN103 CPU: by the numbers](../hardware/mn103-cpu.md#what-block0s-code-looks-like-by-the-numbers).
</details>

## 4. Caller-built frames

When code calls a routine directly, `call target,[regs],N` saves the registers in the list, reserves a frame
of N bytes and transfers control. The callee's `ret [regs],N` uses the same operands to restore the registers and
release the frame. The layout belongs to the callee. In Panasonic's toolchain the linker uses the callee's function
record to fill those operands at the direct call sites.

An indirect `calls`, such as a call through a virtual table, has no frame operands. Panasonic's convention gives
such calls an entry that saves registers and allocates the frame itself. If a function's address is never taken,
the linker can remove that entry.

Both call forms write the return address to the multiply/divide register, mdr. A `retf` returns through that
register. A function with no intervening call can use it without reloading a return address from the stack.
About one return in six is a `retf`.

The camera's own code normally puts the first two integers in d0 and d1 and the first two pointers in a0 and a1.
Further arguments typically go on the stack, starting above the return-address slot. Integer results come back in
d0 and pointers in a0. Panasonic's manual allows extra arguments to use spare registers of the other kind. The
bundled XML library uses that rule for extra pointers, so a call into library code can look different.

The instruction survey counted 418,741 direct calls and 38,195 indirect calls.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| call/ret frame rule | every direct call | [code] |
| `_0name` / `_name` entry points, linker-filled FUNCINFO | Panasonic cc103S manual §5.4 | [code: vendor doc] |
| `call` writes the return address to mdr | [gotchas](../reference/gotchas.md) | [code] |
| arguments by type and library cross-spill | camera code and bundled Expat, Panasonic cc103S manual §5.4 | [code] |

*Evidence for the calling rules.*

Sources: [MN103 CPU: how functions are called](../hardware/mn103-cpu.md#how-functions-are-called).
</details>

## 5. Hardware loops

The MN103 has a small loop buffer. `setlb` saves the loop entry in the loop registers. At the bottom, a conditional
loop instruction such as `lcs` uses that saved entry if its condition holds. The instruction survey counted about
15,000 uses of `setlb`. The buffer size and timing on this camera are open.

The boot stub has a clear example. It copies 1,536 words, one at a time. `setlb` marks the top of the loop. The body
reads a word, writes it, moves both pointers on by four bytes and adds one to a counter. A compare against 1,536 and
`lcs` (loop if carry set) send it back to the top until the counter reaches 1,536.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| example loop | 0x60021278, boot stub copy 0xa1483000 → 0x47000800 | [code] |
| `setlb` count | 15,070 | [code] |
| how many bytes the buffer holds, and its timing | not measured | [inferred] |

*The example loop and the loop count.*

Sources: [MN103 CPU: by the numbers](../hardware/mn103-cpu.md#what-block0s-code-looks-like-by-the-numbers),
[boot and sections](../firmware/boot-and-sections.md#boot-stub).
</details>

## 6. Maths

The core has multiply and divide instructions, but the firmware mostly multiplies through a helper unit Panasonic calls
the **UDF** ("user-defined function") unit, using instructions named `udf00`, `udfu01` and so on. There are about
19,000 UDF multiplies against a few hundred native ones. Divides use the core's own `div` and `divu`.

The single-precision library calls UDF operations for arithmetic, compare tests and conversions. The E-M5 III and OM-5 II
main programs show no use of the AM33-2 floating-point instruction set. Some UDF encodings look like floating-point
instructions when decoded as AM33-2. The float operations are decoded from the om-emu emulator and the firmware's
helpers.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| `udf00` / `udfu01` as 32-bit multiply | 11,114 / 7,529 uses | [inferred], corroborated by om-emu |
| `div` / `divu` | 9,898 / 3,466 | [code] |
| float UDF operations (udf02-udf06, udf14, udf15) | om-emu's description | [code, third-party] |
| float helpers on the stabiliser path | u2f 0x600e2350, fmul 0x600e225f, f2u 0x600e21de | [code] |

*Multiply, divide and float operations, with use counts from the main program.*

Sources: [MN103 CPU: UDF operations](../hardware/mn103-cpu.md#udf-operations-the-maths-helper-unit).
</details>

## 7. The address space

The CPU has a 32-bit address space and stores the low byte of a multi-byte value first.

**The program runs from RAM.** Flash sits in a range of its own. The boot stub copies what's needed into RAM and the
rest loads in the background ([boot](boot.md)).

**Two views of the same RAM.** The same memory appears in two ranges, one cached and one uncached. CPU-local structures
can use the cached view. The uncached view gives access to the same RAM without going through
the CPU data cache. Each E-M5 III core has an 8 KB write-back data cache with two ways, 256 sets and 16-byte lines.

**A small memory of its own.** The boot stack starts in it, and the boot stub copies 6 KB of code into it, which
includes memcpy, memset and the watchdog kick. What kind of memory it is hasn't been confirmed.

**Low addresses are control registers.** For example, one of them holds the number of the core that reads it. A short
run of them is set at boot to what look like the interrupt handler addresses.

**Image buffers live high** in the address space.

**Alignment.** A 32-bit read from an address that isn't a multiple of 4 (or 16-bit from an odd
address) is reported to trap on the real chip. This was seen on a PEN-F and is not yet tested on the E-M5 III.
Simulators built on the GNU simulator don't check alignment, so a misaligned access can pass simulation.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| program in RAM / flash | 0x6xxxxxxx / 0x4xxxxxxx | — |
| data-cache geometry | per core, CHCTR and whole-cache routine | [code] |
| cached / uncached alias | 0x6xxxxxxx / 0xaxxxxxxx, e.g. 0x61a92e40 = 0xa1a92e40 | [camera] |
| small memory | 0x47000000: sp 0x470007fc; copy to 0x47000800; memcpy 0x47001024, memset 0x47001130, watchdog kick 0x4700101b | [code]; memory type [inferred] |
| core number | (0x8050) | [code] |
| interrupt handler addresses set at boot | 0x8000 to 0x801c | — |
| image buffers | 0xb0000000 and above | — |
| misaligned access traps | PEN-F patch lesson from oly_fw_analysis | [inferred] for the E-M5 III |

*The address ranges named in this section.*

Sources: [memory map](../hardware/memory-map.md), [MN103 CPU: address aliases](../hardware/mn103-cpu.md#address-aliases-cached-and-uncached),
[caches](../hardware/caches.md), [gotchas](../reference/gotchas.md).
</details>

## 8. The compiler

The main program points to Panasonic's C++-capable cc103 family. The two clues are visible at a call site. Pointer
arguments go in a0 and a1, while stock GCC for MN10300 uses d0 and d1 for the first two argument words regardless
of type. The frame operands at direct call sites need Panasonic's linker, which fills them from each function's record.

The simple virtual tables and the absence of run-time type information and exception strings fit Embedded C++.
An older Panasonic C++ release produces the same general call structure, but its library code does not match
block 0. The exact compiler release remains unknown.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| not GCC | argument passing by type, call-site frames | [code] + [inferred] |
| 820 `.cpp` and 257 `.c` file names | strings | [code] |
| comparison compiler | MN103S EC++ v4.0R1 / linker v4.1R2 | [code] 2026-11-28 |
| exact compiler release | no version string in block 0 | [code] 2026-11-08 |

*Evidence for the compiler.*

Sources: [MN103 CPU: which compiler](../hardware/mn103-cpu.md#which-compiler-built-the-firmware).
</details>

## Patching notes

A call target alone does not describe a direct call. Its register list and frame size determine what the matching
return restores. A mismatch can leave the stack pointer or saved registers wrong. The return-address slot at
`(0,sp)` is also live across a call, so a local value there can be overwritten. When a path returns through
`retf`, a nested call can replace the address it would have used in mdr.

Two limits apply. Our scan of stock code found only plain MN10300 instructions, and whether the chip runs the extended
AM33 ones is open. Misaligned reads, reported to trap on a PEN-F, are not caught by GNU-based simulators.

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7 and 11 other cameras. [All cameras](../bodies/cameras.md).*

| step | E-M5 III 1.7 | OM-5 1.2 | E-M1 III 1.6 | OM-5 II 1.1 | OM-1 | PEN-F |
|---|---|---|---|---|---|---|
| MN103 / AM33-2 instruction set | yes | **confirmed** | **confirmed** | **confirmed** | **confirmed** (OM-1 and OM-1 II) | **confirmed** |
| main program at 0x60021020 | yes | **confirmed** | **confirmed** | **confirmed** | **confirmed** | **confirmed** |
| no AM33-only instructions in stock sample | 4.1 million surveyed | not checked | not checked | not checked | not checked | not checked |
| pointer arguments in a0/a1 (Panasonic convention) | yes | not checked | not checked | not checked | not checked | not checked |
| 6 KB helper block copied to 0x47000800 | yes | not checked | not checked | not checked | not checked | not checked |
| misaligned access traps | not tested | not checked | not checked | not checked | not checked | reported |

*Desk checks of MN103 firmware by camera, with the reported PEN-F alignment result.*

Sources: [MN103 CPU](../hardware/mn103-cpu.md), oly_fw_analysis notes.

## Further reading

- [MN103 control CPU](../hardware/mn103-cpu.md), the technical notes on the CPU, the calling convention and the
  compiler.
- [Patching techniques](../firmware/patching-techniques.md), the technical reference for call frames and code changes.
- [Memory map](../hardware/memory-map.md), the address space in detail.
- [Boot, a walk-through](boot.md), the guide to what runs from power-on.
