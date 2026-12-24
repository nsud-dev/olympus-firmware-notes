# Image engine

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-23.*

The image engine can average sixteen full-size raw frames into one in about 143 ms.[^cam5] It is the
part of the camera's [main chip](soc-overview.md) that runs small programs, called jobs, for heavy pixel work such as
merging frames. The control CPUs beside it run the camera's main program.[^fw5]

We measured the 143 ms on our E-M5 III using test firmware based on the stock 1.7 software. The job doing the
averaging was the OM-5's [Live ND](../features/live-nd.md) merge, known to the firmware as job 11.[^cam5]

In [focus stacking](#the-focus-stack-pipeline) the E-M5 III develops each frame and then uses its own jobs to align
the pictures and blend the sharp parts of each.[^fix3][^fw10][^inf7] Other jobs most likely serve autofocus, Live
Composite and tripod High Res Shot.[^inf3][^fix3] The E-M5 III develops an ordinary photograph
without the image engine. The [fixed image pipe](../firmware/still-develop.md#two-engines) does that work.[^fix3]

To run a job, a CPU makes sure its program is loaded and fills in a record, a block of memory that holds the image
dimensions and the locations of the input and output buffers. A [worker](#how-the-worker-drives-the-engine), the CPU task that drives the
engine, starts the job and waits for the engine to signal that it's finished.[^fw5] We see this division of work across
the Olympus and OM System bodies we've studied from the [E-M5 II onwards](#older-and-newer-bodies).[^fw2][^fw3][^fw9]

## Summary

The [E-M5 III's own jobs](#jobs) are numbered 0 to 10. Job 4 can already [align frames](#reuse), but we found no job
that averages them. The [E-M1 III, OM-5 and OM-5 II](#jobs-by-camera) have the same eleven and add jobs 11 and 12 for
Live ND, 14 to 17 for Handheld High Res Shot (HHHR) and job 18, used for single autofocus on the
OM-5 II 1.1.[^fw1][^fw4][^inf3][^fw7] The OM-1 and OM-1 II have a [new engine](#older-and-newer-bodies), and we can't
use their jobs on the E-M5 III.[^fw3][^fw-x]

The OM-5's job 11 ran unchanged on our E-M5 III, using test firmware, from a [record](#the-job-11-record-420-bytes) we
filled in ourselves. In small test images it averaged up to 32 inputs in the camera's packed 12-bit raw format. With
full-size frames we've gone up to 16.[^cam5] We ran over 1,700 [small-image tests](#job-11-on-the-camera), most of them
with altered instructions, without stalling the engine.[^cam1][^cam2]

Our port of the Live ND merge [checks each job 11 record](#safe-submission) before the engine starts. If the check
rejects a record, our code stops the worker for good. The camera then freezes the next time it needs the engine, until
the battery is pulled.[^cam7]

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III, E-M1X and E-M1 II. [All cameras](../bodies/cameras.md).*

## Jobs

On the E-M5 III 1.7 the job number selects a program. We can often tell what it does from the code
that calls it.

| job | what it does | how sure |
|---|---|---|
| 0 | image processing for autofocus | likely |
| 1 | unknown | two callers |
| 2 | combines 2 or 3 raw frames, used by Live Composite | likely |
| 3, 5, 6, 7 | steps of the [in-camera focus-stack merge](#the-focus-stack-pipeline)[^inf2][^fw10] | strong |
| 4 | aligns a frame to a reference using motion vectors | read in the code |
| 8 | fast memory copy | read in the code |
| 9 | combines 8 frames, most likely for tripod High Res Shot[^fix3] | strong inference |
| 10 | a fixed filter or resampler | read in the code |
| 11 to 17 | empty placeholders | read in the code |

*The E-M5 III's own jobs and how sure we are of each.*

Job 9 has just one caller. It measures black level and matches brightness for eight separate frames. The frame count,
shot kind 20 and pixel-shift names point to tripod High Res Shot.[^fix3]

[Program addresses, sizes and callers](#what-each-job-does) · [Instruction format](#program-format) · [Address reference](#address-reference)

## Where the programs live

The job programs are stored in the firmware file. At start-up the camera copies them into memory. Where they sit in
both places decides where a port can put jobs of its own.

In flash, the job programs sit in block 2 of the firmware file, in resource `0x8007`. We call it "bank 6". It has one
entry per job, indexed by job number.[^fw1]

- The table starts at flash `0x45b20020`, 32 bytes into the block 2 sub-block at `0x45b20000`. Each 16-byte entry is
  {flash address, size, 0, 0}. Job 0's program is at `0x45b20400`.[^fw1]

- After the E-M5 III's own programs, bank 6 has room. Our Live ND staging used the first part of it, and 868 KB of
  zeros after that are free for HHHR jobs. The [address reference](#address-reference) lists the ranges.[^fw1]

At run time the programs are copied into RAM.

- Native programs occupy one RAM range, from job 0 to the end of job 10. The 296 KB after it has no code references.[^fw1]
- Jobs from another body (the "donor") can't use their own load addresses. The E-M1 III's job 11 and job 14 load over
  the E-M5 III's job 9, and loading them there would break High Res Shot. The OM-5's job 14 starts in the free
  range but runs past its end, into memory that another load uses. Load them elsewhere.[^fw12][^fix3]
- The program loader takes a destination, a flash address, a size and the constant 258.[^cam1]
- Jobs don't need their native address. Job 11 ran from spare RAM after section 4 and from a descriptor pool slot.[^cam1]

> [!WARNING]
> The loader's destination must be in the uncached view of RAM (`0xa0000000` to `0xbfffffff`). Any other destination
> resets the camera.

See also: [Frame pools and memory](../guides/frame-pools-and-memory.md).

## Jobs by camera

A job number can appear in a table even when the camera has no program to do the work.
The E-M5 III has [timeouts](#how-the-worker-drives-the-engine) for jobs 11 to 17, but each program is
a [stub](#the-common-frame) that returns without processing a picture.[^fw5]

The four cameras below use the same generation of image engine. Jobs 0 to 10 match byte for byte.
The data common to all jobs also matches on the E-M5 III, E-M1 III and OM-5. The OM-5 II's High Res
programs differ slightly from the OM-5's.[^fw1]

| job | E-M5 III 1.7 | E-M1 III 1.6 | OM-5 1.2 | OM-5 II 1.1 | use |
|---|---|---|---|---|---|
| 0-10 | yes | same | same | same | [E-M5 III jobs](#what-each-job-does) |
| 11 | empty (`0x600` placeholder) | `0x4400` | same | same | **Live ND photo merge** (average of N raw frames) |
| 12 | empty | `0xb600` | same | same | **Live ND live-view accumulator** (start, add, roll) |
| 13 | empty | empty | empty | empty | stub in all four stock banks[^fw5] |
| 14 | empty | `0x48000` | `0x41800` | `0x42a00` (changed) | HHHR compose into 4 planes |
| 15 | empty | `0xe000` | `0xd600` | `0x9000` (changed) | HHHR hole fill |
| 16 | empty | `0x29c00` | same | same | HHHR RGB |
| 17 | empty | `0x7200` | `0x7600` | same | HHHR resize |
| 18 | absent | `0x4400` | same | same | OM-5 II 1.1 focus task, one-shot S-AF on slot 0[^fw7]. Exact calculation unknown. OM-5 setter `0x603292c0` |

*Stock programs and sizes in bytes. “Same” refers to the column immediately to the left.[^fw1]*

The E-M1X firmware points to two image engines. Jobs 0 to 10 on the first match those in the four
cameras above.
The second has a [separate bank](soc-overview.md#e-m1x-subject-detection-the-second-chips-job-bank-and-network)
including a job for [subject detection](../features/subject-detection.md#e-m1x).[^fw-em1x]
On our E-M5 III using XF2 test firmware, [that job ran alongside live view](../features/subject-detection-older-bodies.md#benchmark)
on a single chip.[^cam-em1x]

### Older and newer bodies

- **PEN-F 3.1 and E-M5 II 4.1** (TruePic VII) use the same program format, in block 2 bank 5. Their empty
  `0x600` stub and their memcpy job (their job 16, our job 8) are byte-identical to the E-M5 III's. Their other programs
  are their own. The E-M5 II has jobs 7-13 and 15-17, the PEN-F has jobs 7, 13, 15, 16 and 17, and those five are
  identical between the two. Both reference the job-program register `0x9d200010`. So this is an older engine
  generation with the same program format. Whether a TruePic VIII or IX job (OM-5 job 11) runs on it is untested.[^fw2]
- **The newly indexed bodies** (E-M10 II-IV, E-PL9, E-P7, TG-4/5/7) keep the same table format. E-M10 IV and E-P7
  carry only jobs 2 and 8 of ours. TG-7 carries jobs 2-8 byte for byte. **Jobs 0, 1 and 10 appear only in the bodies
  with on-sensor phase-detect AF**, so job 0 is very likely the phase-detect pixel step.[^inf6] Jobs 3-7 appear only in
  bodies with in-camera focus stacking. No new body has the Live ND or HHHR jobs.[^fw9]
- **E-M5 II jobs 8 to 12** match no program in any other body (best similarity 0.05). Its job 11 is about
  36% like the TruePic IX job 6. Over all 112 fields of our field map, these jobs use no lane or field value that the
  E-M5 III, E-M1 III, OM-5, OM-5 II and PEN-F programs don't already use. The one exception is a control-op variant
  (bits 313-319 = `0x0f`, 30 words, job 9 only). So they add no new operations. They are only more examples of the known
  vocabulary.[^fw6]
- **PEN-F** job 16 is byte-identical to our job 8 (hardware memcpy). Its job 7 is 88% the same as job 2 (Live
  Composite). Only words 1411-1589 differ. Its jobs 13, 15 and 17 match nothing in the newer bodies. So the PEN-F (2016)
  to the OM-5 II share one microcode generation.[^fw3]
- **E-M5 (Mark I) 2.3** has no programs of this format in any block and no `0x9d200010` reference.[^fw3] See
  [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).
- **OM-1 and OM-1 II** have a new engine. None of their programs match the earlier jobs by SHA-256
  per entry.[^fw3] The instruction format also differs. These jobs use all 64 bytes of a code line,
  where the E-M5 III uses the first 40. We can't use OM-1 jobs on the E-M5 III.[^fw-x]

See also: [Camera comparison](../bodies/comparison.md).

## The E-M5 III's own jobs 0 to 10

For a new multi-frame mode, it matters which steps the camera can [reuse](#reuse). Job 4 takes
motion vectors from the motion detector and aligns one frame with another. The way the camera
combines the aligned frames depends on the mode.[^fw4][^fw10]

### How the firmware runs them

- A wrapper function per job reloads the job's program if bit `1<<job` of the reload mask is set (jobs 2-7 and 9).
  It then calls the submit function with (job, 0, record, flags), which copies 17 record words. Records start with {callback,
  context, ...}.[^fw4]
- A table of setter functions writes each job's parameters. The setters for jobs 3-6 and 9 choose a
  window slot from record byte `+0x3f`. The window is `0x9d000000 + (slot << 24)`, so `0x9e000000` is slot 1. Job 0
  always uses it.[^fw4] Each slot has its own run registers, interrupt, job queue and event flag. The two slots run at
  the same time. Our network ran on both at once with both outputs exact and nearly twice the throughput.[^cam6]
- Jobs 2, 3, 5, 7, 9 and 10 read default values from the end of their own program. Job 14 does the same.

### What each job does

| job | RAM program | size | purpose |
|---|---|---|---|
| 0 | `0xa411f540` | `0x51400` | AF image processing (FCS_IP cluster, caller `0x606aff4c`)[^inf3] |
| 1 | after job 0 | `0x5b200` | unknown (frame + rectangle, callers `0x602aaa89`, `0x6056281e`) |
| 2 | `0xa41cc140` | `0x19000` | full-sensor raw combine of 2-3 frames, used by **Live Composite** (`0x602a7745` → `0x602bf7b4` → `0x603720a9`).[^inf3] One 0/1 option (record word 10). Natively only 0 runs. The blend mode is inside the microcode. 0 is likely lighten.[^inf3] 1 is unknown, and proving it needs a camera run.[^fw4] |
| 3 | `0xa41e5540` | `0x14400` | focus-stack weight maps. It writes one 8-bit plane per pyramid level, 4480 × 3360 down to 140 × 105, saying how much of the new frame to keep[^fw10][^inf7] |
| 4 | `0xa41f9d40` | `0x11400` | **motion-compensated warp**. It aligns a 4736 × 3616 YC frame into 4480 × 3360 planar, using a 22 × 16 motion-vector field (buffer `0x36016` from `MDET_CALC_FLAME_VECTOR` `0x605de1f5`, caller `0x60381776`).[^fw4] It is the alignment step of in-camera focus stacking (shot kind 19). Its output is three 8-bit planes (format `0x307`).[^fw10] |
| 5 | `0xa420b540` | `0xb600` | focus-stack pyramid step. Each run gives the detail of one level and a half-size copy for the next, five runs per frame, six levels. Its only caller (`0x6038084c`) is in the focus-stack steps, so it is not the still resize[^fw10][^inf7][^fix3] |
| 6 | `0xa4217540` | `0x4800` | focus-stack blend of one pyramid level, a + (b − a) · c / 128 per pixel with c from the weight map[^fw10] |
| 7 | `0xa421c540` | `0xe800` | focus-stack pyramid rebuild, coarsest level first. The final pass writes the result into the reference frame's buffer[^fw10][^inf7] |
| 8 | `0xa422b540` | `0x1600` | **hardware memcpy** (`CAvpiPcomMemToMemHwcpy`, `0x603f43b8`). 128 KB chunks, waits on flag `0x60041200`. Window `0x00` source, `0x04` destination, `0x08` length[^fw4] |
| 9 | `0xa422d140` | `0x38000` | **Eight-frame merge**, most likely tripod High Res Shot. Its only caller (`0x6038799e`, step `0x60386ee9`, multi-frame type 6) loops over 8 frames, averages each frame's black level and matches their brightness. The [image pipe](../firmware/still-develop.md#two-engines) develops a normal photo without an image-engine job.[^fix3] |
| 10 | `0xa4265540` | `0x11c00` | fixed-coefficient filter or resampler, **not a gain map**. Record: input `0x10`, output `0x14`, mode class `0x18` (from caller record +40). The setter `0x60319cfd` copies static tables from `0x604e22dc`.. by mode: 3-tap weights summing to 1024 (614/205/205, 410/614/...), a monotonic index ramp (0,1,3,4,6,8,...), and 102 phase weights in steps of 71 = 853/12. It has no per-pixel or per-row gain input, so it can't give a smooth GND.[^fw4][^inf3] On the E-M5 III its input is a separate buffer that the firmware names for white balance, not the main picture buffer. In movie mode the code normally skips it. Task TAKE_MOV `0x6056175a`, caller `0x60561eb2`[^fw13] |

*Jobs 0 to 10 on the E-M5 III. RAM program is the load address. Size is in bytes.*

### The focus-stack pipeline

The first check in the E-M5 III 1.7 [focus-stack merge](../features/focus-stacking.md#the-merge) (shot kind
19) accepts a count of 3 to 15. One of those frames serves as the reference. For an eight-frame stack its
index can be 0 to 7.[^fw10] The [stock E-M5 III takes
eight](../features/focus-stacking.md#shot-count).[^stack]

The camera develops the frames into 8-bit YCbCr colour images. The motion detector (MDET) estimates movement
against the reference, first roughly and then more precisely. Job 4 uses those motion vectors to align each
incoming frame.[^fw10]

The buffer sizes and the order of the calls suggest that job 5 separates detail into six levels (a Laplacian
pyramid) and job 3 gives each pixel at each level a weight. That weight tells job 6 how much of the new frame
to blend into the picture so far.[^inf7][^fw10] We tested job 6’s blend in our emulator.[^fw10] Job 7 appears
to rebuild the picture from the coarsest level up.[^inf7] The result is a developed colour image, which is
[why the camera saves the stack as a JPEG](../features/focus-stacking.md#why-the-result-is-a-jpeg).[^fw10][^inf7]

In the firmware's table of shot kinds, 11 is HDR1/HDR2 and 14 is Hand-held Starlight. Both also use `MDET_CALC_FLAME_VECTOR`, but they
merge through the IPCR command path.[^fw4]

### Reuse

- Job 8 gives fast frame copies.
- Job 2 gives lighten-style raw stacking. Its mode is not yet proven.
- Job 4 with the motion vectors gives native frame alignment. That is the missing piece for handheld multi-frame noise
  reduction or handheld Live ND, but it works on developed colour frames, not raw ones.
- No native average, minimum or subtract job was found, so Live ND still needs the OM-5's job 11.[^inf3]

## Program format

The E-M5 III uses the same 320-bit instruction format as the E-M10 II. Working on the E-M10 II,
atx decoded most of the instruction set in [fenykl](https://github.com/atx/fenykl) (branch `feat-dsp`).
The [write-up](https://m.atx.name/dsp.html) explains how to read the fields. That model lets us read
every job we examined in this format, including the OM-5's Live ND merge. It explains all five rounds of
[camera tests](#job-11-on-the-camera). [History](#history) records the corrections.[^fix1]

A single instruction controls several parts of the engine in parallel. This is called horizontal microcode.

Each instruction drives a small scalar processor and four vector units at once. Each vector unit works on 32 pixels of
16 bits in one step. One adds and compares, one shifts, one multiplies and one moves data between pixels. An
instruction does not say where its result goes. A separate field, often in a later instruction, picks the register
that takes it.[^fix1]


We first worked out the format by comparing the job programs of the E-M5 III, OM-5 1.2, OM-5 II 1.1,
E-M1 III 1.6 and PEN-F 3.1 byte for byte. Readings that atx's decoded model corrected carry a note.

### Lines and words

- **A program is an array of 64-byte lines.** In a code line only the first 40 bytes are used. They hold one
  **320-bit** instruction word, little-endian. The last 24 bytes are zero.[^fw5]
- Lines whose last 24 bytes aren't zero are data. They hold the defaults that jobs 1, 2, 3, 5, 7, 9 and 14 read from the
  end of their own program, 2 to 22 lines.[^fw5]
- Identical instructions encode identically at every position, because the placeholder program repeats lines. So the
  words aren't scrambled or encrypted.[^fw5]
- The words are dense. The OM-5's 19 programs hold 31,148 code words, and 27,993 of them are different. Every bit
  position varies except bits 133-140 and 233-239, which are always 1. So this is horizontal (VLIW-style) microcode
  with many fields per word, not a compact opcode stream.[^fw5]

### The common frame

- Programs in this format start with the same 10-11 words. The `0x600` "empty" program
  (E-M5 III jobs 11-17 and job 13 in all four [stock banks](#jobs-by-camera))
  is that start sequence plus an end. It is a stub that does nothing.[^fw5]
- **Every E-M5 III and OM-5 program has the same frame**[^fix1]. Word 0 calls the job routine at word
  10. The routine's last real word is a return. The halt is word 5, where the call returns. Our own lister checked this
  on all 19 OM-5 programs and on E-M5 III jobs 0-10, which have one halt each, at word 5.[^fw5]

### Control ops[^fix1]

The op field is bits 313-319 (7 bits).[^fw5]

| op | meaning |
|---|---|
| 0 | `loop`, a counted loop end. It branches back while ra > 0 and writes ra - 1 back |
| 1 | `brf`, branch if ra == 0 |
| 2 | `br`, branch if ra != 0 |
| 3 | jump. It is a call when its delay slots store the return word |
| 4 | return, a jump to the word a G register holds |
| 7 | halt |
| 8-73 | data ops |
| 127 | idle |

*Control ops in the op field.*

- Every control op has four delay slots.[^fw5]
- The branch condition is the register named by ra (bits 123-127).[^fw5]
- Bits 224-228 name the G register that a write port (enable bits 272-273) writes.[^fw5]

### Branch targets

- **Branch targets are absolute word indexes**, 13 bits. The low 8 bits are in bits 15-22 and the high 5 bits in bits
  128-132. Every changed branch fits this reading.[^inf4]
- The evidence is version diffs. Where one version of a program inserts or removes words, exactly this field moves by
  the size of the change, in every word that points past it. Examples are OM-5 vs OM-5 II job 14 (+35, +37 and +68 in
  about 75 words), OM-5 vs E-M1 III job 17 (-19), OM-5 vs OM-5 II job 15 (-117) and PEN-F job 7 vs job 2 (-2 and +4).
  Word 2845 of OM-5 job 14 targets 2844, a loop.
- In OM-5's programs, 1,013 words have bits 315-319 = 0 and bit 229 = 0, and 1,012 of them have a target inside their
  own program. 159 of the 231 branches confirmed by diffs have this form. Most of the rest have bits 315-319 = 2.[^inf4]

### Immediates

- Apart from branch targets, the commonest change between versions of the same job is in bits 0-14 alone. Examples are
  3584 → 4096 and 3072 → 3584 (OM-5 vs OM-5 II job 14, words 1792-1793), and 8 → 16 (job 15, with bits 105-108 going
  from 1 to 2 in the same words). Bits 0-14 are the X0 and X1 immediates. In some formats they hold flag bits instead
  (128 is common).[^fw5][^fix1]
- **Parameter offsets appear as immediates.** They are op-slot immediates of local-memory loads, counted in words
  (96, 99, 100 and 102 × 4 = 384, 396, 400 and 408). In OM-5 job 11, the 11-bit field from bit 109 holds the job's window
  byte offsets far more often than in any other job. It holds 396 (pitch) 30 times, 400 (Hw) 28, 384 (output) 18, and
  398, 392 and 390. It also holds 12, the stride of the input table, 27 times.[^fw5][^fix1]

### Job 11 and job 8 skeletons

- **Job 11** (OM-5, 272 words).[^fix1] Word 0 calls word 10. The routine runs from word 10 to its return
  at 264. Setup is words 10-69, and word 65 is a `brf` that skips to the return when there is nothing to do. The
  per-line loop is words 70-259 (`br` 259 → 70). The per-input accumulation loop is words 97-140 (`br` 140 → 97). The
  output stage is words 145-251. The short back-jumps (127 → 126, 169 → 168, 221 and 224 → 223) are counted `loop`
  ops.[^fw5]
- **Job 8** (memcpy, 88 words). The routine runs from word 10 to its return at 79.[^fw5]

## Job 11 on the camera

To see which instructions average the pixels, we ran the OM-5's job 11 on our E-M5 III with small
80 × 64 test images. In round 1 we used a gradient for input A (256 + 32x) and a constant for B (1280).
In rounds 2 to 4 we kept A and gave B a different slope (1024 + 16x). We could then compare each
output pixel we sampled with the expected average as we varied the program and its parameter record.
We made more than 1,600 runs in the first four rounds and over 1,700 in all five.[^cam2]

### Robustness

No change stalled or crashed the engine. All four rounds below finished cleanly. Each run at this size
took 10–11 ms, mostly fixed overhead.[^cam2]

- Round 1 had 382 passes. Passes 0 and 1 established the baseline. In each of the other 380 we made
  part of one main-loop instruction idle.[^cam2]
- Round 2 had 474 passes, two baselines and 472 single-bit changes.[^cam2]
- Round 3 tried every value of 84 fields in 746 passes.[^cam2]
- In round 4 we varied black levels (0–512 per input) and clip values (1000–4095) across 73 passes.
  We tested both the stock program and changes to individual instructions in words 198 and 211.[^cam2]

### The merge rule

- With two inputs the output is exactly (A + B) / 2, black level included.[^cam2]
- For N inputs with the same black level OB, this model fits every printed value in the 36 passes
  of round 5.[^cam3]
  `out = OB + round_half_even(Σ(in − OB) × ceil(2^19/N) / 2^19)`
- Job 11 merges **up to 32 inputs** unchanged. 3 and 15 inputs only fit rounding to nearest.[^cam2]
- The small test runs took about 10 ms whatever N, the rows or the width, so that time is fixed overhead.[^cam2] Full-size
  merges take longer as N grows. Two frames took 32.5 ms, eight about 87 ms and sixteen about 143 ms.[^cam5]
- Input order does not matter. Black inputs darken the result by exactly k/N.[^cam2]
- A record can cover a band of rows, at 1-row granularity. Width is written in 10-pixel groups (Hw 45 writes 50).[^cam2]
- So ND32 is a frame-count and memory question, not a microcode one. A stepped Live GND can be built from job 11 runs
  on row bands with black inputs.[^cam2]

See also: [Live ND](../features/live-nd.md).

### Black level and clip

- Each input's own black level is subtracted, and input 0's black level is added back to the output.[^cam2]
- Values below the black level go negative and still average correctly.[^cam2]
- WBClip clips **each input before the merge**, at black level + clip.[^cam2]
- The record sets black levels and clips but not brightness. Live ND does not need a gain, because the merge is an
  average. So ND32 needs more inputs.[^inf5]
- The record has room for 32 inputs (32 × 12 bytes before the output address at +384). Our guard and the native callers
  stopped at 16.[^cam4]

### What single words do

In the first three rounds we changed individual instruction words in the main loop. We called two
groups of bits “lane A” and “lane B”. These labels identify the changes we tried, separately from
the test pictures A and B. The [decoded instruction](#program-format) has four vector units working
across 32 lanes. Fields we called “destination”, “source” and “gain” select write registers or vector
operands.[^fix1][^cam3]

Of the 380 changes in round 1, 95 altered the output (49 labelled A and 46 labelled B) and 285 had
no visible effect. Most of the 95 affected only the start or only the end of a line. The corresponding words
repeat at fixed offsets (116–122 ↔ 129–135, 155–161 ↔ 172–178), suggesting a copy of the same block
for each line segment.[^cam3]

- Word groups:
    - input B fetch or add (w151, w155, w130, w172, w173, w213, w228). Changing them gives (A + 256) / 2.
    - black-level add-back (w194). Changing it removes 256.
    - weights (w129 gives A + B − 640, w171 gives A at full weight, w198 gives slope 20 instead of 16)
    - clip (w211 → 4095)
    - constants (w128 → 640, w199 → 256)
- Round 2 found 40 bits that change the output: w155 bits 45-52, w198 bits 77 and 79 (weight), w211 bits 41-44 and 79
  (79 saturates to 4095), w151 and w194 bits 147-150, w129 and w171 bits 155-158, w171 bits 179-181, and w199 bits
  163-164 and 167-170 (output becomes 256).
- Round 3 found 10 fields that matter.
    - w199 bits 167-170 (stock 1). Any other value leaves the output at the black level (256).
    - w151 and w194 bits 147-150 (stock 0). Any other value reads an empty register, so input B or the black-level
      add-back is lost.
    - Read through w211 bits 41-44 at the line start, the registers hold r0 = 256 (black level), r1 = the result,
      r2 = 4095 (clip level), r5 = a value that changes along the line, r14 = 3515 and r15 = 181. The rest hold 0.
    - w198 bits 76-79 scale around the black level, as (x - OB) * g + OB. Stock g is 1.0. Other values pick 1.25, about
      1.177 or about 1.013. These constants are not in job 11's data lines, and they do not follow the black level.
    - w211 bit 79 (values 8-15) forces 4095. w171 bits 179-181 (stock 1) set the middle segment to the black level for
      values 2-7.
    - In the middle bits of w151, bits 106-109 replace or break input A, bits 110-116 act like a read offset (middle and
      end segments), and bits 123-127 drop input B in the middle and end segments. Bits 88-105 and 117-122 have no
      effect.
- Words 230-251 changed nothing in rounds 1 and 2 at two inputs. They likely serve more inputs or a line segment the
  tests did not sample.[^cam3]
- Round 4 showed that r2 stays 4095 whatever the clip, r14 = 3514 and r15 = 181. r5 changes between runs and is likely
  not set.[^cam2]

### Harness lessons

- The first run of round 5 stopped at the first 3-input pass. Our harness bridge refuses Number > (its input-size
  words) / 12 with `0xa124`, and the harness had left those words at 2 inputs.[^cam4]
- 17 inputs were refused before the engine ran (`0xa224`), by a second 16-input check in our own Live ND code (the job-11
  completion gate). A build with both checks raised to 32 then ran all 36 passes.[^cam2]

## The parameter window at 0x9d000000

The CPU hands parameters to a job through the address range starting at `0x9d000000`. It is a **parameter window** into the
engine's local memory, not separate hardware. The job number indexes a table of setter functions.
For slot 0 the setter writes the job's parameter words and puts the program address at
`0x9d200010`.[^fw5]

- On the E-M5 III, job 8 uses `0x00`-08, job 10 uses `0x10`-18 and job 7 uses `0xac`-c0. The range `0x1c`-0x54 is unused.[^fw5]
- The OM-5's job 12 setter writes 15 words at `0x1c`-0x54. They include **65536/N and log2(N)** from field +36, where N
  is the number of frames. The job 18 setter writes `0x1c`-0x3c.[^fw5] Porting the Live ND
  live-view preview needs job 12's setter.[^inf5]
- The OM-5's job 11 setter writes window words through a computed base (`0x9d000000 + (slot << 24)`). A search for
  absolute `0x9d` addresses misses it for that reason. It copies the record into the window, with the layout in the next
  section.[^fw5]
- The OM-5's four HHHR setters don't call other functions. Job 14's setter writes 610 words.
  It reads defaults from the last `0x100` bytes of its own program (`prog + 0x41700`). If you move the program, move that
  pointer with it.[^fw5]

## The job 11 record (420 bytes)

Job 11 (the Live ND merge) takes everything from one record in memory.

| offset | field |
|---|---|
| 0 | 32 × 12-byte inputs: u32 address + 4 × u16 OB (black level) |
| 384 | output address |
| 396 / 400 / 404 / 408 | Number, MemHw (pitch), Hw (width), Vw (height) |
| 412 | 4 × u16 WBClip |

*Job 11 record layout. Offsets are in bytes.*

What we saw on the camera:[^cam1]

- OB (black level) read 1025, which the setter shifts down to 256. A full frame has Number N, 5240/5240/3912 and takes
  `0x1f47600` bytes.
- The output is the average of the inputs, in the same packed 12-bit format. We checked 80 of 80 sampled pixels.
- The same input address may appear more than once. That is how ND2 and ND4 work (input i = frame (i mod K)).
- Timing: 2 frames 32.5 ms, 8 frames about 87 ms, 16 frames 142.5 ms.
- The output can be written in place into one of the input frames, which then becomes the saved photo.

How the OM-5's job 11 setter hands the record to the microcode (`W = 0x9d000000 + (slot << 24)`). From offset 396 on, the
window's order is not the record's.[^fw1]

| window | value |
|---|---|
| W+12i, i < Number | input i address |
| W+12i+4 / +8 | input i OB pairs, each u16 >> 2 (mask `0x3ffc3ffc`, so OB 1025 becomes 256) |
| W+384 | output address |
| W+388 / +392 | output OB = max(OB0, OB3) >> 2, both halves (the setter also writes this back into record +388/+392) |
| W+396 | MemHw / 10 × 16, the line pitch in bytes, because the packed format stores **10 pixels per 16 bytes** (12-bit, padded) |
| W+400 / +404 / +408 | Hw, Vw, Number |
| W+412 / +416 | engine slot, constant 2 |
| W+420 / +424 | WBClip pairs |
| W+0x200010 | program address (OM-5 `0xa4297540`) |

*Window words written by the OM-5's job 11 setter. W is the window base of the slot.*

The black level and clip level in registers r0 and r2 most likely come from W+388 and W+420.[^inf1]

## How the worker drives the engine

Running a job is a short hand-over between the control CPU and the engine, and a port has to repeat it step by step.
The main processor fills in a record, a block of memory that says where the input frames are, where the output goes
and how big the frames are. A small setter function for that job copies the record into the engine's parameter window
and tells the engine where the job's program is. The main processor then starts the engine and waits. The engine raises
an interrupt when it is done. Each job has a time limit, from 4 ms for the quickest to 4 seconds for the High Res Shot
compose. A job that overruns is treated as failed.

```mermaid
flowchart LR
  subgraph CPU["Control CPU"]
    T["Calling task"]
    W["Engine worker"]
  end
  subgraph ENG["Image engine, slot s"]
    WIN[("Parameter window")]
    RUN["Job program"]
  end
  T -- "job packet" --> W
  W -- "parameters" --> WIN
  W -- "start" --> RUN
  WIN -- "parameters" --> RUN
  RUN -- "done" --> W
  W -- "result" --> T
```

*A job's path on the E-M5 III. Arrows show data flow. The table below says what moves on each arrow and who starts it.
s is the engine slot, 0 or 1, and E is that slot's window base.[^fw5]*

| from | to | what moves | path | started by | how often |
|---|---|---|---|---|---|
| calling task | engine worker | 76-byte packet with 17 record words, `submit(job, d1, record, flags)` | the slot's job queue. A submit on CPU1 adds the job directly. Other cores pass it to CPU1 first[^fw7][^fw14] | calling task | per job |
| engine worker | parameter window | record words and the program address at `E+0x200010` | the job's setter, after interrupt routing and IRQ 21+s enable[^fw5] | engine worker of slot s, one job at a time[^fw14] | per job |
| engine worker | job program | start | write `E+0x800004 = 1`[^fw5] | engine worker | per job |
| parameter window | job program | its parameters | engine local memory, base E[^fw5] | job program reads | per run |
| job program | engine worker | done | interrupt bit 21+s sets event flag 4132 + s[^fw5] | image engine | once per job |
| engine worker | calling task | done, or an error code such as `0xa111` at packet +72, passed to the caller's callback if it set one. A wait result of -50 is a time-out.[^fw5] | the job record | engine worker | per job |

*Interfaces on a job's path.*

Read in the E-M5 III's engine worker. Per engine slot s (0 or 1, the low nibble of packet byte +71),
`E = 0x9d000000 + (s << 24)`.[^fw5]

- **Submit.** The submit function (d0=job, d1, a0=record, a1=flags) allocates a 76-byte packet and copies 17 words. It stores
  the job at +68, the submitting core's number (`0x8050`) at +69, d1 at +70 and a1 at +71 (low nibble = slot, high
  nibble = split flag). The worker runs on CPU1. A submit on CPU1 calls the driver directly, and a submit on another
  core passes the packet to CPU1.[^fw7] The driver then puts it in the slot's queue.[^fw14]
- **Split jobs.** A job with the split flag runs twice in turn. The worker submits a copy on slot 1, sets up slot 0
  without starting it, waits for slot 1 to finish, then starts slot 0.[^fw7]
- **Queue.** Each slot has one worker task, a first-in, first-out data queue (4103 for slot 0, 4104 for slot 1) and an
  event flag (4132 and 4133 on the E-M5 III, 4136 and 4137 on the OM-5 II). One job runs and up to three wait. A job
  that arrives while another runs is queued. It doesn't overwrite anything. When the queue is full, the new job is
  refused with `0xa102`, which goes to its callback, while submit itself still returns 0.[^fw14] We haven't searched
  the whole firmware for another path that starts a slot.
- **Time limit.** The clock starts when the worker starts the job, not when it is submitted, so time in that slot's queue
  doesn't count. Split jobs differ: while slot 0 waits for the slot 1 copy, the clock is running, even if the copy is
  still queued.[^fw14]
- **Start**, in order:[^fw5]
    1. Interrupt routing. The interrupt-controller word for line 153 + s gets 16 (level 4 enabled) on the submitting core
       and 0 on the other two, so the completion interrupt returns to the core that submitted.[^fix2]
    2. Interrupt enable `0x98800148 = 1 << (21 + s)`.
    3. `E+0x800000 = 0`, `E+0x800040 = 1`, `E+0x603404 = 15`.
    4. Call the job's setter. It fills the window and sets `E+0x200010` to the program address.
    5. `E+0x200004 = 0`, `E+0x200000 |= 0x400 | 8 | 2`, `E+0x80000c = 1`.
    6. **`E+0x800004 = 1` starts the program.**
- **Status** is `E+0x200000` bit 5.[^fw5] The driver reads it with `mov (0x200000,a0),d2` then `btst 32,d2` at `0x6032dcf1` (OM-5 II 1.1), which was the native evidence for our slot-1 busy test.[^fw8] Reading it from our own code is unsafe. A raw read of `0x9e200000` raised an address error (ADDEC) at half-press and at the EVF / rear-screen switch, when the window is not decoded. The driver reads it only inside its worker. Our runner now learns completion from its own callback only.[^cam-addec]
- **Stop:** `E+0x800040 = 0`, `E+0x800000 = 1`, interrupt clear `0x988001c4 = 1 << (21 + s)`.[^fw5]
- **Reset:** `E+0x800004 = 0`, `E+0x800000 = 2`, then wait for `E+0x800008` bit 2.[^fw5]
- **Completion.** The worker waits on the slot's event flag, which the slot's interrupt (bit 21+s) sets. A wait result
  of -50 is a timeout. The per-job timeouts in ms are below.[^fw5]

| job | 0 | 1 | 2-4 | 5-7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 | 15 | 16 | 17 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| timeout (ms) | 20 | 13 | 2,000 | 1,000 | 100 | 4,000 | 4 | 600 | 18 | 100 | 2,000 | 500 | 3,500 | 500 |

*Time limit per job in the E-M5 III's timeout table.*

- The E-M5 III already has entries for jobs 11-17, so the framework was never cut down for the missing programs.[^fw5]
- The OM-5 II 1.1 table is the same except job 8 (8 ms) and a new job 18 (30 ms). Job 18 runs one-shot S-AF steps from
  the focus task on slot 0. Job 0 is AF pixel processing on slot 1. No native engine job was found making
  the live-view picture.[^fw7] Besides the AF jobs, the task that handles live-view frames can run jobs 1 and 10 on
  both cameras, and the OM-5 II's Live ND preview runs job 12. All three use slot 0.[^fw13]
- Besides the setter table, each job has four more hook tables in RAM, called around the run and indexed by job.[^fw5]

## Safe submission

This section is about our own Live ND port and what it taught us on the camera. Before job 11 runs, a check function in
our port looks at its record. We call it the bridge, and it isn't part of the stock firmware. So every change to a
record has to be checked against the bridge's rules first. Program addresses also have to be in the right memory range,
or the camera resets.

- For job 11 our port calls the submit function with d0=11, d1=1, a0=header and a1=16, which means slot 0 with the split
  flag set.[^fw11]
- The header is the 17 words that submit copies, not the 420-byte record. Its second word (+4) is the address of the
  status block, C, and its third (+8) is the record's address.[^fw11]
- Our port keeps a status block, C, for each job, and sets C+4 to 1 before it submits. Its worker code sets C+4 to 2
  when the job is done, or 3 when it failed.[^fw11]
- The bridge checks every job 11 record against a small context block, BC. BC+12 and BC+16 hold the sizes in bytes of
  the input table and of the table for the engine. The smaller one divided by 12 is the capacity, and Number must be
  from 1 to that.[^fw11] Our port also limits Number to 16 in two more places, the setter guard and the worker code.
  Both must be raised to go higher.[^fw11][^cam2]
- Our worker code also stops for good after any failure in job 11 or 12, including a time-out.[^fw11]

> [!WARNING]
> If the bridge refuses a record, our code stops the worker. The camera then hangs the next time anything uses the
> image engine, until the battery is pulled. Both table sizes must be at least 12 × Number bytes and no more
> than 384. Above 16 inputs, raise our two 16-input limits too.

- An early run of job 12 without its setter finished, but we didn't check its output.[^cam1] With the setter, its reset,
  add, slide and average steps [gave correct results](../features/live-nd.md#what-we-built).

## Origin of the engine

No vendor or core name appears anywhere in the firmware, so the engine's origin has to be pieced together from the
chip family and public documents. It matters because it decides whether a published instruction set could exist.

- No vendor or core name appears in any E-M5 III block. We searched for Milbeaut, Socionext, Fujitsu, CEVA,
  Tensilica/Xtensa, Synopsys, VLIW, microcode and Venus. The only vendor strings are Panasonic device-tree names
  (`panasonic,dc13`, `panasonic,irqcon`, ...).[^fw5]
- The SoC is Panasonic's (later Nuvoton Japan's) "dc13" family, the same lineage as the Lumix Venus Engine. The control
  CPU is Panasonic's own MN103. The 320-bit horizontal microcode with a per-job parameter window looks like an in-house
  Panasonic image engine, not licensed DSP IP. So a published instruction set is unlikely.[^inf5]
- Public Panasonic sources give no instruction set for this engine. The closest description is
  Matsushita patent US6671708 (1998). It describes a program-controlled image processor with a sequencer, **two
  address generators, two data memories and two pipeline units**, plus fixed-function pipelines. Panasonic's UniPhier
  media SoCs (Panasonic Technical Journal 58-1, 2012) pair an "Instruction Parallel Processor" (IPP) with a "Data
  Parallel Processor" (DPP2, 128-bit SIMD, some 256-bit). Other hits were unrelated (MPEG decoders, ARM NEON, a Ricoh
  SIMD patent). Treat these as hints only, because none names this chip.[^inf5]
- Lumix bodies of the same era probably run the same engine, but **we don't use Lumix firmware**. Panasonic's download
  licence forbids reverse engineering, and our Olympus bodies are enough to compare.[^pol1]

## Further reading

- [Live ND](../features/live-nd.md) uses job 11.
- [Handheld High Res Shot](../features/hhhr.md) needs jobs 14 to 17.
- [Taking a photo](../guides/taking-a-photo.md) shows where development fits in a still shot.
- [Still develop](../firmware/still-develop.md) shows that a normal photo is developed by a separate fixed-function
  image pipe, not by this engine.
- [Frame pools and memory](../guides/frame-pools-and-memory.md) covers the buffers the jobs read and write.
- The instruction set decode is mostly the work of atx, in the fenykl project (https://github.com/atx/fenykl,
  branch `feat-dsp`, and https://m.atx.name/dsp.html). Our part was the first field passes and the camera tests on job 11.

## Address reference

E-M5 III 1.7 addresses unless a body is named. Functions are block0 addresses (base `0x60021020`).

### Memory

| item | address |
|---|---|
| job programs in flash, bank 6 (block 2 resource `0x8007`) | end of native programs `0x45c77400` |
| our Live ND staging | flash `0x45c77400`-0x45c86e00 |
| free for HHHR jobs (868 KB of zeros) | flash `0x45c86e00`-0x45d60000 |
| native programs in RAM | `0xa411f540` (job 0) to `0xa4277140` (end of job 10) |
| unreferenced RAM after them (296 KB) | `0xa4277140`-0xa42bf540 |
| OM-5 job 14 native load address | `0xa42a7d40`, `0x41800` bytes, so it ends past the free range above |
| E-M1 III 1.4 job 11 and job 14 native load addresses | `0xa4243540` and `0xa4253d40` (job 11 lies inside E-M5 III job 9 at `0xa422d140`-0xa4265140, and job 14 starts inside it) |
| OM-5 job 11 program address | `0xa4297540` |
| reload mask (bit per job) | `0x8ff001b8` |

*Memory ranges.*

### Functions and tables

| item | E-M5 III | OM-5 |
|---|---|---|
| program loader (a0=dst, a1=flash, d0=size, d1=258) | `0x6005a177` | |
| job wrappers | `0x60318301`..`0x603185c3` | |
| submit function | `0x603185eb` | |
| engine worker | `0x603185eb`-0x60319646 | |
| start function | `0x60319559` | |
| status check | `0x60319485` | |
| setter table | `0x60257b88` | `0x6025f8e8` |
| job 11 setter | | `0x6032a626` |
| job 12 setter | | `0x6032a739` |
| job 18 setter | | `0x603292c0` |
| HHHR setters (jobs 14-17) | | `0x6032a094`, `0x6032a26f`, `0x6032a2d6`, `0x6032a419` |
| queue table (per slot and job) | `0x604e1f08` | OM-5 II 1.1: `0x6051dcf4` |
| event flag table (per slot) | `0x604e1efc` | OM-5 II 1.1: `0x6051dce8` |
| timeout table (per job) | `0x604e1f98` | |
| hook tables (per job) | `0x61e92ff0`, `0x61e93038`, `0x61e93080`, `0x61e930c8`, `0x61e93110` | |
| IPCR command path (HDR, Hand-held Starlight) | `0x603741e0` | |

*Functions and tables. Block0 addresses, base 0x60021020.*

### Registers

| register | address |
|---|---|
| parameter window, slot 0 / slot 1 | `0x9d000000` / `0x9e000000` (`0x9d000000 + (slot << 24)`) |
| job program address | window + `0x200010` (`0x9d200010` for slot 0) |
| completion interrupt words for lines 153 / 154, per core | `0x99200264`, `0x99300264`, `0x99b00264` (+4 per slot) |
| engine interrupt enable | `0x98800148` (bit 21 + slot) |
| engine interrupt clear | `0x988001c4` (bit 21 + slot) |

*Engine registers.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware.
[^fw-x]: Read in the OM-1 1.9 and OM-1 II 1.3 job banks, 2026-11-24.
[^fw-em1x]: Read in the E-M1X 2.4 firmware, 2026-11-24. See [Chip overview](soc-overview.md#e-m1-ii-and-e-m1x-the-same-chip-one-or-two-of-them).
[^cam-em1x]: Measured on our E-M5 III using XF2 test firmware, 2026-11-24.
[^cam1]: Seen on our E-M5 III.
[^inf1]: Inferred, not tested directly.
[^fw2]: Hashes read in the firmware. The generation is inferred, 2026-11-21.
[^fw3]: Read in the firmware, 2026-11-21.
[^fw4]: Read in the firmware, 2026-11-06.
[^inf2]: Focus-stack job order inferred from strong evidence, 2026-11-06.
[^inf3]: Inferred, not tested directly, 2026-11-06.
[^fw5]: Read in the firmware, 2026-11-19.
[^fw6]: Read in the firmware, 2026-11-21. Bank 5 at base 0x43160000 in the E-M5 II file, field histogram over all words.
[^fw9]: Read in the firmware, 2026-12-05.
[^stack]: [E-M5 Mark III manual, p. 134](https://download.omsystem.com/pages/inst/em5m3/manual_em5m3_ENU.pdf#page=134).
[^fw10]: Read in the firmware, 2026-12-11, in the decompile of the focus-stack request handlers. Job 6's formula was run in our emulator on 2026-12-05.
[^inf7]: Inferred from buffer sizes and call order, not from the job programs, 2026-12-11.
[^inf6]: Inferred from the job pattern across bodies, 2026-12-05.
[^inf4]: Inferred from strong evidence, 2026-11-19.
[^cam2]: Seen on our E-M5 III, 2026-11-19.
[^cam3]: Seen on our E-M5 III. The meaning is inferred, 2026-11-19.
[^cam5]: Seen on our E-M5 III using test firmware, 2026-11-12 (Live ND camera runs). Source [Live ND](../features/live-nd.md). Reconciled with the small-run timing on 2026-12-06. Our test firmware is based on the stock 1.7 software.
[^cam-addec]: Seen on our E-M5 III using XF2 test firmware, 2026-12-09, from a crash log read over the Wi-Fi shell.
[^cam6]: Seen on our E-M5 III using XF2 test firmware, 2026-12-04. Slot 0 alone 13.90 ms, slot 1 alone 13.91 ms, both at once 14.54 and 14.45 ms. Source compute budget. Corrects the earlier open question (see [History](#history)).
[^cam7]: Seen on our E-M5 III using test firmware based on the stock 1.7 software, October 2026. The check and the code that stops the worker are our own, not Olympus's.
[^fw11]: Read in our own port's code and in stock 1.7, 2026-12-23. The stock 1.7 image is blank where this code sits.
[^fw12]: Worked out 2026-12-23 from load addresses and program sizes read in the E-M5 III 1.7, E-M1 III 1.4 and OM-5
    firmware.
[^fw13]: Read in the firmware, 2026-12-23, E-M5 III 1.7 and OM-5 II 1.1: the callers of jobs 1, 10 and 12, their slots,
    and the conditions in TAKE_MOV. The movie-mode skip was followed on the E-M5 III only and is inferred. What job
    10's input buffer is for comes from its name.
[^fw14]: Read in the firmware, 2026-12-23, E-M5 III 1.7 and OM-5 II 1.1: the submit driver, the queue and event flag
    tables, the queue's size, the refusal path, the worker, and where the time limit starts, including for split jobs.
[^inf5]: Inferred, not tested directly, 2026-11-19.
[^fw7]: Read in the firmware, E-M5 III and OM-5 II 1.1, 2026-11-30.
[^fw8]: Read in the OM-5 II 1.1 block0, 2026-12-04.
[^fix3]: Read in the firmware, 2026-11-30 (callers of every job wrapper). The name High Res Shot is inferred from 8 frames, shot kind 20 and pixel-shift strings. Corrects an earlier reading (see [History](#history)).
[^fix2]: Read in the firmware, 2026-11-30. Corrects an earlier reading (see [History](#history)).
[^cam4]: Seen on our E-M5 III and read in the firmware, 2026-11-19.
[^pol1]: Project policy, 2026-11-19.
[^fix1]: Corrected on 2026-11-24 under atx's decoded model of the instruction set. The older reading is in [History](#history).

## History

- 2026-12-23: we wrote that each slot is locked by a semaphore. It is a data queue with one worker, so a second job
  waits its turn.[^fw14]
- 2026-12-23: we called the task at `0x6056175a` the still task. The firmware names it TAKE_MOV, and it handles live-view
  and movie frames. We also wrote that AF jobs were the only native engine work in live view. That task can run jobs 1
  and 10 there.[^fw13]
- 2026-12-23: the Summary and [Safe submission](#safe-submission) described the record check as if every job had one.
  It belongs to our own port and checks job 11.[^cam7] The C+4 result and the stopped worker are ours as well.[^fw11]
- 2026-12-23: we wrote that the OM-5's job 14 load address overlaps the E-M5 III's job 9. That is true of the E-M1 III's
  job 14. The OM-5's lies above it.[^fw12]
- 2026-12-19: The reference is one of the input frames. We previously described it as an extra frame.

- 2026-12-16: we described all 382 passes in the first job 11 test as changes. Two were baseline passes,
  leaving 380 changes.[^cam2]
- 2026-12-11: the opening said the engine develops raw frames and resizes pictures. Normal photos are developed by
  the separate image pipe ([Still develop](../firmware/still-develop.md)), so the opening now names frame merging.
- 2026-11-30: we left open whether the engine's two slots can run at the same time. A camera run showed that they
  can. Corrected 2026-12-06.[^cam6]
- 2026-11-19: we wrote that job 11 takes about 10 ms whatever the number of inputs. That holds for the small test runs
  only. Full-size merges take longer as N grows. Corrected 2026-12-06.[^cam5]
- 2026-11-06: we read job 9 as raw development in 8 strips and job 5 as the still resize. Job 9's only caller is the
  8-frame High Res Shot step, and job 5's is a focus-stack step. A normal photo uses no image-engine job. Corrected
  2026-11-30 in [still develop](../firmware/still-develop.md).
- 2026-11-19: we read the words at `0x99200264`, `0x99300264` and `0x99b00264` as memory-port selects and packet +69
  as a global mode byte. They are interrupt-controller words for lines 153 and 154, and +69 is the submitting core.
  We also stated that `0x9e000000` is slot 1 of the same engine. That is open. Corrected 2026-11-30.
- 2026-11-27: we read FAST1's 13.91 ms against 14.38 ms as a 1.2 ms shortfall against the model. The 13.91 ms pass
  included RGB1 and the 14.38 ms one did not. Corrected 2026-11-28 by TIM2a (12.82 ms like for like).
- 2026-11-19: before the decoded model, the static analysis limit was the lane fields. Control flow, field boundaries,
  constants and the host side were readable from code. What the lane fields compute was not, so we used differential
  camera tests.
- 2026-11-19: we read bits 315-319 as the op field. They are the top five bits of the 7-bit op field 313-319, so our
  "op 0" lumped ops 0-3 together and our "op 1" lumped ops 4-7. Corrected 2026-11-24.
- 2026-11-19: we read the words job 8 word 79, job 11 word 264 and the stub's word 12 as "END". They are returns.
  Corrected 2026-11-24.
- 2026-11-19: we read bits 224-228 as a condition code and the short back-jumps in job 11 as wait loops. Bits 224-228
  name a G register, and the back-jumps are counted loops. Corrected 2026-11-24.
- 2026-11-19: we read the word as two identical lanes, lane B being lane A 106 bits later, with 4-bit register fields
  holding 0-14 and 15 for unused. The first fields lined up (41-68 ↔ 147-174) but the tail did not. Under the decoded
  model there are no two lanes. The word has four SIMD heads over 32 lanes. Withdrawn 2026-11-24.
- 2026-11-19: a field-boundary sketch from bits that change together between words. Bits 0-14 small fields, 15-22
  branch low, 23-30 one 8-bit field, 33-104 and 141-208 mostly 4-bit fields (taken as lanes A and B), 109-119 window
  address, 120-127 condition, 128-132 branch high, 133-140 constant, 1-2-bit control bits up to 291, wider fields
  292-312. Fields held their value over runs of 10-60 words in job 11 and changed where the camera tests had effects
  (words 116-135, 154-178, 198-212, 222-229). Job 11 used register values 0-5 only. Superseded 2026-11-24 by the
  decoded model.
- 2026-11-19: an early control-flow read of job 11 had a skip 92 → 145, short waits 85/87 → 86, a loop condition c07
  and END at 264. The skeleton above replaces it.
- 2026-11-19: a byte-level sketch of the word from per-byte idle rates (two datapath lanes, address bytes 12-16).
  Superseded 2026-11-24.
- 2026-11-19: the window was first thought to be separate hardware. It is the engine's local memory. Corrected
  2026-11-24.
- 2026-11-19: a guess that the w198 gain is 1 + black level / 1024 was wrong. Round 4 showed the gains do not follow
  the black level.
- 2026-11-19: the job 11 setter was first thought not to write the window, because a search for absolute `0x9d`
  addresses missed its computed base. Corrected the same day.
- 2026-11-19: job 10 was a candidate gain map for Live GND. It is a fixed-coefficient filter or resampler.

