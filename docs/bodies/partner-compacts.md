# Partner-built compacts

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-06.*

The XZ-2 of 2012 followed the XZ-1 as Olympus's premium compact. From the outside it looks like a successor, with art
filters and Olympus branding. Inside, it is a different camera. It runs a partner's camera platform on an ARM
processor, shared with the XZ-10 and the SZ and SP zoom compacts, and none of them shares code with Olympus's own
cameras.

This page compares the XZ-2 firmware (version 1.3) with the other partner-built compacts and with Olympus's own MN103
cameras. It covers the container, the processor, the platform's own parts, the bytes shared with Olympus bodies and our
reading of why the XZ-2 is not an MN103 camera. It complements [Firmware history](firmware-history.md).

All of it is a desk reading of firmware files from the manufacturer's update server. Nothing was run on a camera.

## Summary

- **ARM, not MN103.** The XZ-2 main program is ARMv5TE code with ARM926-style cache and idle operations and no
  floating-point code. Olympus's own bodies, including the XZ-1, are MN103.[^fw1]
- **A partner platform.** The XZ-2 shares its container, header, real-time system and libraries with the SZ, SP and
  XZ-10 compacts filed under the server's second maker code. 75% of its 32-byte chunks are identical to the XZ-10.[^fw1]
- **No Olympus code.** No source or class names from Olympus's framework, no µITRON and no Olympus image pipeline names
  appear.[^fw1]
- **Shared data, not shared code.** A 2,359,264-byte table is byte-identical in the XZ-2, XZ-1, Stylus 1, E-M5 and
  E-M5 III.[^fw1] The menu and help text in all languages is Olympus's own. About 10,000 of the XZ-2's 18,800 UI
  strings are word for word the same as in the E-M5, stored in a different table layout.[^fw2]
- **A choice, not a limit.** The XZ-1 before it and the Stylus 1 beside it run Olympus's own firmware, so Olympus could
  build compacts on its own processors in the same years.[^fw1][^inf1]

## Container

Olympus's update server files every camera under a maker code. Cameras with Olympus's own firmware use one code. A
second code covers compacts built with a partner: the SP zooms from 2007, the µ-7000, the SZ travel zooms, the XZ-10,
the XZ-2 and the TG-Tracker. The partner files use their own container.

The partner files are not Olympus `OE` block files. A byte-level transform turns them into a plain image that starts
with a text header, for the XZ-2 `LENGTH=… SG655 VER=v655-79 … ND1 ND2 NPI`.[^fw1] Each body has an internal model code.

| body | model code | header generation |
|---|---|---|
| µ-7000 | SG357 | `NDATA NDAT2 NLIPI` |
| SP-600UZ | SG474 | `NDATA NDAT2 NLIPI` |
| SZ-20 | SG555PP | `NPROG NDATA NDAT2 NLIPI` |
| SZ-14 | SG573 | `NPROG NDATA NDAT2 NLIPI` |
| SZ-12 | SG576 | `NPROG NDATA NDAT2 NLIPI` |
| XZ-2 | SG655 | `ND1 ND2 NPI` |
| XZ-10 | SG754 | `ND1 ND2 NPI IPL` |
| TG-Tracker | C5952 | `ND1 IPL PTBL` |

*Partner firmware headers. Read in each body's last firmware.*

The XZ-2 image carries a section table with `.vector`, `.text`, `.rodata`, `.syscall`, `.intercall`, `.kernel`,
`.rokernel`, `.rtosmem`, `.ipl`, `.camdef`, `.camadj` and one stack per ARM processor mode. Code and tables fill the
first 20 MB. The rest is about 300 embedded JPEG pictures, which is why that part looks random.[^fw1]

## Processor

The instruction mix tells which ARM generation the XZ-2 uses. Newer ARM instructions are absent, and the cache and
idle operations are those of an older ARM9-class core.

| check | XZ-2 | reading |
|---|---:|---|
| ARMv5TE ops (`blx`, `smulbb`, `ldrd`, `strd`) | 749, 622, 168, 192 | used throughout |
| ARMv6 and v7 ops (`ldrex`, `dmb`, `wfi`) | 0 to 1 each | not used |
| floating-point and NEON | scattered hits only | data read as code |
| CP15 wait for interrupt, drain write buffer, clean D line | present | ARMv5 / ARM926 idiom |

*Instruction profile of 1.73 million ARM words in the XZ-2 code area.*

The SZ-14 has the same profile.[^fw1] The 2016 TG-Tracker names its cores `ARM926_1` and `ARM926_2`. It shares only 1%
of its bytes with the XZ-2.[^fw1] No processor or chip vendor is named in the XZ-2 file.[^fw1] We read the core as
ARM926EJ-S or a close relative.[^inf1]

## Platform parts

Almost all of the XZ-2's program belongs to the partner platform. Olympus's part shows in the identity, the
feature list, the UI text and one data table. The pictures say "OLYMPUS IMAGING CORP." and "OLYMPUS DIGITAL CAMERA", as in every
Olympus camera.

- **Real-time system.** In-house, from the section names (`.kernel`, `.syscall`, `.intercall`, `.rtosmem`). No strings
  of a commercial system.[^fw1]
- **Image pipeline.** 1,686 tuning-table names such as `sigPSF_MOV1080_SENSUP4` and `sigBAYER_NR_CID_RGGB_ACT2`,
  with stages `SIGPRO_RawToYuv` and `SIGPRO_RawToRawBayerNR`. None appear in any Olympus MN103 body.[^fw1]
- **Licensed code.** FotoNation face detection and a C++ standard library, the same set as in the SZ compacts.[^fw1]
- **Olympus features.** Art filters under the compact name Magic Filter (`MagicFilter_SigProc_Face`), Eye-Fi support
  and Olympus EXIF identity.[^fw1]

## Shared bytes

Comparing the XZ-2's bytes with other firmware shows where it belongs. It shares most with the XZ-10, a few per cent
with the older partner compacts and only data with Olympus's own bodies.

| body | maker | processor | identical chunks of the XZ-2 |
|---|---|---|---:|
| XZ-10 | partner | ARM | 75.3% |
| SZ-20, SZ-14, SZ-12 | partner | ARM | 3.3 to 3.4% |
| SP-600UZ | partner | ARM | 2.8% |
| TG-Tracker | partner | ARM926 × 2 | 1.3% |
| µ-7000 | partner | ARM | 1.0% |
| Stylus 1 | Olympus | MN103 | 7.2% |
| E-M5 | Olympus | MN103 | 6.0% |
| E-M5 III | Olympus | MN103 | 5.7% |
| XZ-1 | Olympus | MN103 | 5.7% |
| TG-2 | Olympus | MN103 | 0.1% |

*Share of the XZ-2's 32-byte chunks (12 or more distinct byte values) found anywhere in the other body's firmware.*

The overlap with Olympus bodies is data, not code.[^fw1]

- **The 2 MB table.** 2,359,264 bytes of values from 0 to 63, with no correlation between neighbours at any distance
  tested. In Olympus bodies it opens the resource block. A noise or film-grain texture fits.[^fw1][^inf1]
- **A 41 KB table** in the E-M5 III main program area, not yet identified.[^fw1]
- **Colour profiles.** The standard sRGB profile inside embedded JPEG pictures.[^fw1]

- **UI text.** About 10,000 of the XZ-2's 18,800 UTF-16 strings, the menu items and help texts in every language, are
  identical to the E-M5's. Examples are "Abilita connessione scheda Eye-Fi." and "A right side eye will be selected.".
  The two tables are laid out differently. The XZ-2 pads each string to four bytes and the E-M5 packs them, which is
  why the chunk comparison above misses them.[^fw2]
- **Module messages.** A few hundred plain-text messages also match, from the PictBridge printing module (`dpsVersions`,
  `notifyJobStatus`) and the Eye-Fi module (`Failed to get EYEFI_CARD_TOKEN_MAC_ADDRESS...`).[^fw2]

Function-level comparison is not possible. ARM and MN103 code cannot match byte for byte, and the XZ-2 keeps no source
or function names to pair.

The likely answer to how an ARM camera got the Olympus interface is shared design and shared text, not shared binaries.
Olympus supplied the UI text database with its translations, and probably the screen designs and some C modules such as
PictBridge and Eye-Fi. The partner built them into its own firmware. A translation layer for code is unlikely, because
there is no MN103 code or interpreter in the XZ-2.[^inf2]

## Reasons for the partner platform

The firmware shows the facts in the first list. The second list is our reading of them.

Facts:

- The XZ-1 (2011), Stylus 1 (2013) and TG-2 (2013) are MN103 bodies. Olympus built compacts on its own processors
  before, during and after the XZ-2.[^fw1]
- The XZ-2 and XZ-10 are a new generation of the partner platform (`ND1 ND2 NPI`), which already ran the SZ zooms. The
  platform brought its own pipeline with 720p and 1080p movie tables.[^fw1]

Reading:

- A finished partner platform needs tuning, branding and a feature list. A new MN103 compact needs the image processor,
  lens and sensor drivers and the firmware team's time. For a mid-volume compact the partner route is shorter.[^inf1]
- In 2011 and 2012 Olympus's MN103 firmware team was carrying the E-M5, E-P5 and E-M1, including the large framework
  growth of the E-M1.[^inf1]
- The partner was most likely Sanyo's camera business, renamed Xacti in May 2013. The maker code and the shared
  platform point there. No file names Sanyo.[^inf1][^ext1] The partner line ends with the XZ-10 and XZ-2.

## Open questions

- Which code reads the 2 MB table in the E-M5 III, and whether it is the grain texture.
- What the 41 KB table is.
- Which chip the partner platform uses. Its register map could tell.
- The files under the third maker code (the FE compacts) are still unread.

## Credits

Knix compiled the index of Olympus firmware model and maker codes. It let us fetch
every file read for this page from the manufacturer's update server.

## Further reading

- [Firmware history](firmware-history.md)
- [Firmware source lineage](lineage.md)

## Address reference

| what | address |
|---|---|
| 2 MB table, XZ-2 image offset | `0x00e4a420` |
| 2 MB table, E-M5 III load address | `0x43f607e4` |
| 41 KB table, E-M5 III | `0x605b4ae4` |

*Addresses used on this page.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the last firmware of the XZ-2 (1.3), XZ-10, SZ-12, SZ-14, SZ-20, SP-600UZ, µ-7000 and TG-Tracker, and of the XZ-1, Stylus 1, E-M5, E-M5 III and TG-2, from the manufacturer's update server, 2026-12-06.
[^ext1]: Xacti company history (rename in May 2013), read 2026-12-06.
[^inf1]: Inferred, 2026-12-06.
[^fw2]: Read in the XZ-2 1.3 and E-M5 2.3 firmware, 2026-12-07.
[^inf2]: Inferred from the shared text and messages and from the absence of MN103 code, 2026-12-07.

## History

- Our notes of 2026-12-04 called the partner files unreadable. They use a different container and read normally once
  converted.
- 2026-12-07: an earlier version said the XZ-2 shares no text with Olympus bodies. That check looked at plain-text
  strings only. The UI text is stored as UTF-16 and is shared.

