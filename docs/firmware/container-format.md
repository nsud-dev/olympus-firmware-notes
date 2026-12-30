# Firmware file format

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-12.*

An Olympus or OM System firmware update is one `.BIN` file per camera model. Inside it is a short run of blocks,
each with a plain header, a payload whose bytes are inverted and shuffled, and a plain trailer. The inversion and
shuffle stop the contents being read at a glance, but there is no key, so it isn't encryption. Patching anything starts
with unpacking this file. The guide [Firmware files and updates](../guides/firmware-file.md) is a gentler introduction.

Our tool `olyfw.py` lists the blocks, checks the checksums and unpacks the decoded payloads. The public copy only
reads. Tools that repack are listed by other projects on the OM Firmware Atlas.


## Summary

- A firmware file is a series of blocks, each with a plain header, an obfuscated payload and a plain trailer. The
  E-M5 III 1.7 file has five.[^fw1]
- Every payload byte is inverted and the bytes in each 16-byte group are shuffled in a fixed pattern. There is no
  key, so this is obfuscation, not encryption.[^fw1]
- The checksum is a plain sum. The header, decoded payload and trailer add up to 0. One sub-block of block 2 has its
  own checksum, which also has to be fixed after a change.[^fw1]
- The first bytes of each block name the camera model, so a tool can tell the bodies apart.[^fw1]
- Our E-M5 III accepted the repacked images in this test, including ones with the same version number as the
  installed firmware.[^cam1]

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III and E-M1X. [All cameras](../bodies/cameras.md).*

## Blocks

The file is a series of blocks placed back to back. Each block has this layout.[^fw1]

`0x20-byte plain header | obfuscated payload | 0x20-byte plain trailer`

- **Header.** Eight little-endian 32-bit words: magic, 0, address, payload size, version, type, id, and checksum (0 in
  the header). The trailer repeats the header with the checksum filled into its last word.[^fw1]
- **Checksum.** The trailer's last word is chosen so that the 32-bit little-endian sum of header, **decoded** payload
  and trailer is 0 (mod 2^32).[^fw1]
- **Obfuscation, not encryption.** Every byte is inverted, then the bytes in each 16-byte group are shuffled in a fixed
  pattern. There is no key.[^fw1] In code, with `P = {0:[2,0,3,1], 4:[1,3,0,2], 8:[3,2,1,0], 12:[2,0,1,3]}`, the rule
  is `enc[base+j] = ~plain[base+P[base][j]]`.
- **Nested sub-blocks.** Block 2 contains nested sub-blocks with the same header format, but they aren't obfuscated a
  second time. Only one E-M5 III sub-block has its own checksum, which has to be fixed too after a change.[^fw1] Its
  address is in the [address reference](#address-reference).
- **Repacked images.** Our E-M5 III accepted the repacked images in this test, including ones with the same version
  number as the installed firmware.[^cam1]

## Which camera a file is for

The first bytes of each block, the "magic", name the camera model.

| body | file | magic | blocks |
|---|---|---|---|
| E-M5 III 1.7 | OLY_E_137_1700 | `OE 13 70` | 5 |
| E-M1 III 1.4 / 1.6 | OLY_E_139_1400/1600 | `OE 13 90` | 6 (block 5 at `0x08000000`) |
| OM-5 1.2 | OLY_E_144_1200 | `OE 14 40` | 5 |
| OM-5 II 1.1 | OLY_E_148_1100 | `OE 14 80` | 5 |
| PEN-F 3.1 | OLY_E_122_3101 | `OE 12 20` | 4 |
| E-M5 II 4.1 | OLY_E_118_4100 | `OE 11 80` | 4 (block0 at `0x40300000`, base `0x60021020`)[^fw2] |
| E-M5 (Mark I) 2.3 | OLY_E_097_2300 | `OE 09 70` | 5 (block0 at `0x902c0000`, analysis base **`0x7e421020`**. A 64 KB MN103 block, type `0x107`, at `0x40060000`.)[^fw2] |
| OM-1 1.9 | OLY_E_143_1900 | `OE 14 30` | 6 (block 5 = sub-CPU firmware) |
| OM-1 II 1.3 | OLY_E_146_1300 | `OE 14 60` (the last block carries the OM-1 magic) | 6 |
| E-M1 II 3.7 | OLY_E_125_3700 | `OE 12 50` | 5 (block0 at `0x40560000`)[^fw3] |
| E-M1X 2.4 | OLY_E_134_2400 | `OE 13 40` | 8 (block5 type `0x10f`, 10 MB at `0x523e0000`. Block7 type `0x111` = second-chip program at `0x90000000`.)[^fw3] |
| E-P5 1.8 | OLY_E_108_1800 | `OE 10 80` | 4 (block 3 type `0x104`)[^fw4] |
| E-M1 (Mark I) 4.6 | OLY_E_109_4600 | `OE 10 90` | 4 (block 3 type `0x102`)[^fw4] |
| E-M10 1.4, E-PL7 1.4, E-PL8 1.1, E-M10 II 1.4 | OLY_E_113 / 115 / 126 / 120 | `OE 11 30`, `OE 11 50`, `OE 12 60`, `OE 12 00` | 3[^fw4] |
| TG-4 2.0 | OLY_E_121_2000 | `OE 12 10` | 3, then a 64 KB block with magic `OM 12 10` at address 0. It holds a Renesas H8S program (big-endian vectors, reset at `0x5e8`).[^fw4] |
| TG-5 1.101 | OLY_E_129_1101 | `OE 12 90` | 3[^fw4] |
| E-M10 III 1.2, E-PL9 1.101 | OLY_E_130_1200 / 133_1101 | `OE 13 00`, `OE 13 30` | 4 and 5 (stabiliser type `0x10e` at `0x40002800`, E-PL9 adds `0x102`)[^fw4] |
| E-M10 IV 1.1, E-P7 1.1 | OLY_E_140_1100 / 142_1100 | `OE 14 00`, `OE 14 20` | 5 (`0x10e` at 0, `0x102`)[^fw4] |
| TG-7 1.103 | OLY_E_145_1103 | `OE 14 50` | 5 (block 3 type **`0x103`** at `0x471a0000` = a sound bank of 4 WAV files, then `0x102`)[^fw4] |

*Firmware files by body, with the magic and the block count. Read from each body's file.[^fw1]*

Our tools read the magic in three ways.[^fw1] We publish `olyfw.py` with these notes. The other two scripts
aren't published.

- `olyfw.py` checks for the E-M5 III magic.
- `olyfw_any.py` reads it from the file.
- `olyfw_multi.py` takes it per block, which the OM-1 II needs.


## What is in each block (E-M5 III 1.7)

The five blocks of the E-M5 III file hold the main program, the GUI resources, a block of sub-blocks, the stabiliser
program and a block of high-entropy data.

| # | file offset | header addr | payload | type | contents |
|---:|---|---|---|---|---|
| 0 | `0x0000000` | `0x40780000` | `0x17dffc0` | `0x100` | **the main MN103 program** (code, strings, menus) |
| 1 | `0x17e0000` | `0x42160000` | `0x1dfffc0` | `0x101` | GUI resources. Entries 1-34 are languages (8 = English). About 6.7 MB of zeros at the end. |
| 2 | `0x35e0000` | `0x43f60000` | `0x31fffc0` | `0x106` | 13 sub-blocks: image-engine resources (bank 6 = `0x8007` jobs), the `MODE_*` key table `0x45e20000`, the ARM image `0x45ef4000`, and at `0x45b20000` the bank 6 job programs (table at `0x45b20020`, see [image engine](../hardware/image-engine.md)) |
| 3 | `0x67e0000` | `0x00000000` | `0x3ffc0` | `0x10e` | very likely "LUKE", the stabiliser sub-CPU program, which is body-specific[^fix1] |
| 4 | `0x6820000` | `0x47180000` | `0x8fffc0` | `0x102` | high-entropy data (JPEG sample images in other bodies) |

*The five blocks of the E-M5 III 1.7 file.[^fw1]*

See also: [Stabiliser](../hardware/stabiliser.md).

## Compressed sections (`olycompress`, LZ4)

Some newer bodies compress parts of their main program. The E-M1 III, OM-5 and OM-5 II block0 each hold two
`olycompress` sections. The E-M5 III, PEN-F and OM-1 have none.[^fw1]

Each section has this layout: a 16-byte tag, a u32 compressed size, a u32 decompressed size, 8 zero bytes, then LZ4
**block** data. Each one expands **in place at the same address**, driven by a load table.[^fw1]

| body | sections | expanded size |
|---|---|---|
| OM-5 1.2 | `0x60847000`, `0x60cbe800` | `0x477800`, `0x685000` bytes |
| E-M1 III | `0x60803000`, `0x60c6c000` | |

*Compressed sections and their expanded sizes.[^fw1]*

**Always analyse a donor body on the expanded image.** Our early "50% match" numbers came from unexpanded
images.[^fw1]

## Further reading

- [Firmware files and updates](../guides/firmware-file.md) is the gentler guide.
- [Stabiliser](../hardware/stabiliser.md) covers the sub-CPU that block 3 is for.

## Address reference

E-M5 III 1.7 addresses unless a body is named.

| item | address |
|---|---|
| block 2 sub-block with its own checksum | `0x452e0000` |
| `olycompress` load table (E-M1 III, OM-5, OM-5 II) | `0x60028000` |

*Addresses named on this page. Block addresses are in the tables above.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware.
[^fw2]: Read in the firmware, 2026-11-21.
[^fw3]: Read in the firmware, 2026-11-24.
[^fw4]: Read in the firmware, 2026-12-04. Our unpackers stop at the TG-4 `OM` block, so walk the blocks by header.
[^cam1]: Seen on our E-M5 III.
[^fix1]: Corrected 2026-11-06. The older reading is in [History](#history).

## History

- 2026-11-06: block 3 was first read as a loader or debug monitor. It is very likely "LUKE", the stabiliser sub-CPU
  program.

