# Firmware history

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-07.*

*Other camera pages: which features each body has in [Camera comparison](comparison.md), whether these notes hold on your camera in [Cameras](cameras.md), which bodies share code in [Firmware source lineage](lineage.md), the hardware our three bodies share in [E-M5 III family hardware](om5-family-hardware.md) and our two bodies side by side in [E-M5 III and OM-5 II compared](em5iii-and-om5ii.md).*

This page tells the history of the cameras' firmware from the inside. We read the last firmware of 64 Olympus and OM
System cameras, from the 2007 E-System bodies to the OM-5 II, and compared how their code is built. Three older bodies
from 2004 to 2006 come from archived copies of their updates. The E-M5 III turns
out to carry code from more than a decade of cameras, and knowing where a part came from often explains why it looks
the way it does.

The page covers the instruction set of each main program, the build dates, where the E-M5 III's code comes from, the
source framework eras, the first appearance of feature names, toolchain hints and third-party code. It extends
[Firmware source lineage](lineage.md), whose 25-body function families it reuses. All of it
is a desk reading of firmware files. Nothing was run on a camera.

## Summary

- **One instruction set since 2004.** Every interchangeable-lens body from the E-300 (2004) on runs its main program on
  MN103 (AM33-class) code. The E-1 of 2003 is the only earlier one, and its firmware has not survived.[^fw2] The 2010 to 2011 waterproof compacts µTOUGH-6020, µTOUGH-8010 and TG-310 are MIPS with ThreadX,
  and the TG-1 adds an Xtensa ThreadX part to its MN103 program.[^fw1]
- **The C++ framework began in a compact.** The component framework that the E-M5 III runs (`Cap*`, `Cmp*`, `OlyHfw*`
  source files) first appears in the XZ-1 (January 2011), then the E-P3 (June 2011). The E-M1 (2013) took the source
  count from about 380 to about 940, and the E-M1 II (2016) added the AV framework `CAvfw*`.[^fw1]
- **Two thirds identical.** 66% of E-M5 III functions are byte-identical, after address masking, to a function in an
  older body. About 30% belong to families that go back to the E-M5 (Mark I) and 29% to families that start with the
  E-M1 II.[^fw1]
- **Last firmware, not launch firmware.** The firmware server holds only each body's last firmware, and most 2012 to
  2016 bodies got a last build in 2018. Every "first seen" below means "in that body's last firmware".[^fw1]
- **Feature names mostly fit the launch history.** Live Bulb names appear with the E-M5 (2012), 4K video with the
  E-M1 II (2016) and OM-Log with the OM-1 (2022). A few names, such as Live ND in the E-M1 II, are dormant code from the
  shared tree.[^fw1][^inf1]

## Code age

Each E-M5 III function was traced back to the oldest camera that has related code. The table below rounds the result
by camera group. The full table, with identical shares, is under [Code origin of the E-M5 III](#code-origin-of-the-e-m5-iii).

| oldest camera with related code | share of E-M5 III functions |
|---|---:|
| E-M5 (Mark I), 2012 | 30% |
| E-P5 and E-M1 (Mark I), 2013 | 25% |
| E-M10, E-PL7, TG-4 and other 2014 to 2016 bodies | 1% |
| E-M5 II and PEN-F, 2015 to 2016 | 3% |
| E-M1 II, 2016 | 29% |
| E-M1X and other 2017 to 2019 bodies | 5% |
| none, new in the E-M5 III | 6% |

*Where E-M5 III code comes from. Related code means the same function family, not identical bytes.[^fw1]*

## Confidence

Not every finding on this page is equally firm. Structures we parse are solid, while names in string tables and
launch dates are weaker evidence.

- Build stamps, block types, instruction-set signatures, source-file names, function families and identical shares come
  from structures and code we parse. They are firm.[^fw1]
- Feature names are leads. A name in a string table can be dormant code from the shared tree.[^inf1]
- Launch dates are public announcement months. Only the XZ-1 and E-PL2 (2011-01-06) and the µTOUGH-6020 and 8010
  (2010-02-02) were checked against announcements.[^ext1]

## Processors

The chips around the cores changed many times, but the instruction set of the main program stayed the same. The
exceptions are a few waterproof compacts of 2010 and 2011. This table gives the evidence per body.

| bodies | main program | evidence |
|---|---|---|
| E-300, E-500, E-330 | MN103 | block 0 starts with an MN103 `jmp`, clean MN103 frame and call chain[^fw2] |
| E-410, E-510, E-3, E-520, E-30, E-5 | MN103 | block 0 starts with an MN103 `jmp`, MN103 return density |
| E-P1, E-P2, E-PL1, E-PL1s, E-PL2 | MN103 | same, µITRON strings from the E-P2 on |
| XZ-1, E-P3, E-PL3, E-PM1 and every PEN, OM-D and OM System body after | MN103 | function lineage and base scan |
| µ760 to µ1030SW | MN103-like signature, few strings | not checked further |
| µ1050SW, µ TOUGH-6000 | ARM, with ArcSoft and a third-party USB stack | lead only |
| µTOUGH-6020, µTOUGH-8010, TG-310 | MIPS LX4180, GCC, ThreadX G4.0.4.0 and FileX G3.1a | version strings, Itanium C++ names with RTTI |
| TG-1 | MN103 main program plus an Xtensa ThreadX G5.0.5.0 part | version string |

*Main-program instruction set per body.[^fw1]*

- The old E-System block 0s look dense but are not packed. Their entropy is 6.3 to 6.9 bits per byte, like any dense
  MN103 code, and the E-P1 entry decodes as MN103 that fills a vector table at `0x00008000`. They hold very few debug
  strings (7 to 10 source names, against 1,172 in the E-M5 III), which is why string-based base finding fails on
  them.[^fw1]
- No MN103 body uses the AM33 FPU or the paired ("VLIW") instructions in real code. Inside found functions they occur at
  most 0.16 times per 1,000 instructions in each of the 25 bodies, which is decode noise. The `udf` maths extension ops
  occur 4.3 to 4.7 times per 1,000 in every body from the E-M5 (Mark I) to the OM-5 II.[^fw1]

## Build stamps

`FW Create <date>` in block 0 gives the build date of the last firmware.[^fw1]

| build date | bodies |
|---|---|
| 2014-10-09 | Stylus 1 |
| 2015-05-15 | TG-2, TG-2 Limited, TG-630 |
| 2016-02-18 | TG-4 |
| 2017-12-12 | TG-5 |
| 2018-04-11 to 18 | E-PL7, E-PL8, E-PL9 |
| 2018-10-23 to 24 | E-M5 (Mark I), E-PL5, E-PM2, E-PL6, E-P5, E-M10, Air A01 |
| 2018-12-13 to 14 | E-M5 II, E-M10 II, E-M10 III |
| 2019-02-05 | E-M1 (Mark I) |
| 2019-08-09 | TG-5 (second variant) |
| 2020-01-06 | PEN-F |
| 2022-02-14 | E-M10 IV, E-P7 |
| 2022-12-12 to 19 | E-M1 II, E-M5 III, E-M1X, E-M1 III |
| 2024-03-13 | OM-5 |
| 2025-06-12 | OM-1 II, OM-3 |
| 2025-09-09 | TG-7 |
| 2025-10-28 | OM-1 |
| 2026-09-29 | OM-5 II |

*Build stamps of the last firmware per body.[^fw1]*

- The October 2018 wave rebuilt seven 2012 to 2015 bodies within two days. Shared code in their last firmware is
  therefore 2018 code, which explains dormant newer names such as `PRO_CAPTURE` in the E-PL5.[^fw1]
- Bodies before the E-M5 (Mark I), and the TG-1, carry no stamp.[^fw1]

## Code origin of the E-M5 III

Each E-M5 III function of 4 or more instructions that falls in a family of the 25-body run was traced to the earliest
body, in launch order, that has a family member, and to the earliest body with a byte-identical member.[^fw1]

| earliest body | launch | family share (functions / instructions) | identical share (functions / instructions) |
|---|---|---:|---:|
| E-M5 (Mark I) | 2012 | 30.0% / 26.1% | 13.0% / 5.3% |
| E-P5 | 2013 | 11.8% / 10.4% | 7.4% / 3.2% |
| E-M1 (Mark I) | 2013 | 13.5% / 14.2% | 15.2% / 10.1% |
| E-M10, E-PL7, TG-4, E-M10 II, E-PL8 | 2014 to 2016 | 0.7% / 0.8% | 0.7% / 0.4% |
| E-M5 II | 2015 | 2.1% / 2.2% | 1.7% / 1.1% |
| PEN-F | 2016 | 1.3% / 1.1% | 1.2% / 0.8% |
| E-M1 II | 2016 | 29.4% / 32.3% | 33.0% / 33.8% |
| TG-5, E-M10 III, E-PL9 | 2017 to 2018 | 2.1% / 2.1% | 3.3% / 3.1% |
| E-M1X | 2019 | 3.2% / 2.6% | 6.4% / 7.5% |
| none (new in the E-M5 III or unmatched) | | 5.8% / 8.2% | 18.0% / 34.7% |

*Origin of 79,605 E-M5 III functions.[^fw1]*

- Read the identical column with the build-stamp caveat. "E-M5 (Mark I)" means identical to its October 2018
  build.[^fw1]
- By module, 661 modules start in the E-M5 (Mark I) line, 247 in the E-P5 and E-M1, 87 in the E-M1 II and 18
  later.[^fw1]
- The big playback and sequence modules (`CmpSqp_SequencePartsBase.cpp`, `CapImg_ImagePlayer.cpp`,
  `CmpPli_PlayIndexComponent.cpp`) are 2012 code changed in every generation. The AV codec wrappers (`CAvpiVenH264*`,
  `CAvpiVdeVideoDecode.cpp`) are byte-identical to the E-M1 II. The `api_*.c` layer (record, play, display, picture
  file, movie, screen) is mostly changed code with no identical ancestor (78% to 98%).[^fw1]

## Source framework eras

Developers leave source file names in error messages, so each firmware shows which source files it was built from.
These names show how the code base grew. The table counts source-file names (`*.c`, `*.cpp`, `*.h` in assert
strings) per body, and gives the body where each E-M5 III name first appears.[^fw1]

| era | bodies | source names | what appears |
|---|---|---|---|
| 2007 to 2010 C | E-410 to E-PL1s | 4 to 10 | `ui_key.c`, `disp_histogram.c` |
| 2010 to 2011 C | E-5, E-PL2 | 175 to 181 | `api_eventque.c`, `api_exec.c`, `cam_ev.c`, card file code. 25 E-M5 III names first appear in the E-5. |
| 2011 C++ framework | XZ-1, E-P3, E-PL3, E-PM1, TG-1 | 273 to 345 | `Cap*`, `Cmp*` (XZ-1, 87 E-M5 III names), `CAvpi*`, `OlyHfw*` (E-P3) |
| 2012 to 2013 | E-M5, E-PL5, E-PM2, E-PL6, TG-2, TG-630, E-P5 | 240 to 380 | `CapThr_ThroughImage.cpp`, `CapTak_Take.cpp` (E-M5), sequence parts (E-PL5) |
| 2013 E-M1 | E-M1, then E-PL7, E-M5 II, PEN-F | 944 to 1,070 | `Cab_CameraBase`, `Ctg*`, `AnCmp*`, AF-light observers. 282 E-M5 III names first appear in the E-M1. |
| 2016 | E-M1 II and later | 1,160 to 1,280 | `CAvfw*` AV framework, `AF_Target_Actuator.cpp` |

*Source names per era.[^fw1]*

- The E-PL7 shows 440 "first" names only because the E-P5 and E-M10 builds keep fewer assert names. Function families
  place the E-M10 and E-PL7 code with the E-M1.[^fw1]
- Only 7 E-M5 III source names are new to it, the `amovp_*` audio-playback files and `per_acc.c`.[^fw1]
- The 2011 framework came from a compact. The E-PL2 of the same week still ran the older C code.[^fw1]

## Feature names first seen

The earliest body, in launch order, whose last firmware carries two or more distinct names for a feature.[^fw1]

| feature | first body | names | fits launch history |
|---|---|---|---|
| Live Bulb | E-M5 (2012) | `LIVE_BULB_APERTURE_CLOSE`, `CBK_UPDATE_LIVEBULB` | yes |
| Interval shooting | E-PL5 (2012) | `CAM_INTERVAL_SHOOTING_BOOT` | 2018 build |
| Wi-Fi (FlashAir) | E-PL5 (2012) | `OlyShell_FlashAir__setWifiSSID` | FlashAir support |
| Pro Capture names | E-PL5 (2012) | `PRO_CAPTURE` | no, dormant 2018 code |
| High-speed movie | TG-630 (2013) | `HighSpeedMovie` | yes |
| Peaking | E-P5 (2013) | `PEAKING_COLOR` | yes |
| Color Creator | E-M1 (2013) | `COLORTONE_COLOR_CREATOR` | the E-P5 had it under other names |
| Focus bracketing, focus stacking | E-M1 | `FOCUS_BKT`, `FOCUS_STACKING` | added by E-M1 firmware updates |
| High Res Shot | E-M1 | `PixShiftSrEnd` | dormant, the feature shipped on the E-M5 II |
| Microscope mode | TG-4 (2015) | `MODE_EXPOSE_SUPER_MACRO_MICROSCOPE` | yes |
| 4K and C4K video | E-M1 II (2016) | `4096x2160` | yes |
| Fisheye compensation | E-M1 II | `FISHEYE_CORRECTION` | added by update |
| Live ND names | E-M1 II | `DIGITAL_ND`, `digitalNDStopValue` | no, dormant in its 2022 build. Live ND shipped on the E-M1X. |
| Keystone | E-PL9 (2018) | `CHECK_IS_NOT_EXPOSE_KEYSTONE_COMPENSATION` | earlier bodies use other names |
| USB power delivery | E-M1X (2019) | `PWR_USB_PD_SUPPLY_STATE` | yes |
| Star autofocus | E-M1 III (2020) | `ASTRO_AF`, `AstroAFAddress` | yes |
| OM-Log | OM-1 (2022) | `OM_LOG` | yes |

*Feature names per body. Leads, not proof.[^fw1][^inf1]*

Some names failed as markers. `MDET` is a 2008 compact debug enum, `HHHR` matches random bytes in old bodies, and the
Live Time and Live Composite scene names only appear late although the feature is older.[^inf1]

## Toolchain

The compiler leaves its own traces in the code, even with no version string. This section lists what those traces
say about the compilers behind each generation.

- No MN103 body carries C++ mangled names, RTTI or exception tables, from the XZ-1 to the OM-5 II, though the source is
  C++ since 2011. That fits a C++ front end built without RTTI and with names stripped.[^fw1]
- The MIPS compacts are the only Olympus files with GCC C++ (Itanium) names, RTTI and the `__cxa_*` runtime. They are a
  separate codebase.[^fw1]
- Loop instructions (`setlb` and `Lcc`) rise from about 7 per 1,000 instructions in the E-M5 (Mark I) line to 9 to 10.6
  in the E-M1 II and later bodies. Frame-saving `calls` drop from about 9 to 7 per 1,000 over the same step. Both point
  to a compiler or option change with the 2016 generation.[^inf1]
- IBM Rational Rhapsody's framework arrives with the XZ-1 (2011) and, among interchangeable-lens bodies, the E-P3
  generation of 2011. μITRON arrived two years earlier, with the E-P2 (2009). The MIPS compacts used Rhapsody's `OMReactive` already in 2010.[^fw1] The 2004 to
  2006 E-System bodies have neither μITRON nor Rhapsody. They use a smaller kernel with processes, queues and events.[^fw1]

## Third-party code

The cameras share some well-known components, from the real-time kernel to compression and Wi-Fi libraries. Their
version and copyright strings date them.

| code | bodies | version or note |
|---|---|---|
| µITRON kernel | every MN103 body from the E-P2 (2009) | `itron` names |
| zlib | E-P3, E-PL3, E-PM1, E-M5, E-PL5, E-PM2, E-PL6, E-P5 | 1.2.3 |
| zlib | TG-1, TG-2, TG-2 Limited | 1.2.5 |
| libpng | the zlib 1.2.3 bodies and the TG-1 | 1.2.37 |
| Broadcom Wi-Fi driver on the main CPU | E-P5, E-M1, Stylus 1, E-M10 and every body to the E-PL9 | 2012.10.27 build, BCM43362 |
| DMP vector GPU and OpenVG | E-M1, E-M10, E-PL7, most later bodies, every body from the E-M1 II | `SMAPH` up to 2016, `dmpdevconf` from the E-M1 II |
| ArcSoft imaging | µ1050SW, µ TOUGH-6000, TG-1, TG-2, TG-630 | |
| ThreadX and FileX | µTOUGH-6020, µTOUGH-8010, TG-310 (MIPS), TG-1 (Xtensa) | G4.0.4.0 and G3.1a, Xtensa G5.0.5.0 |

*Third-party code per body, from version and copyright strings.[^fw1]*

Eye-Fi support code is in 42 bodies, and FlashAir support in 33, from the E-PL5 on.[^fw1]

## Open questions

- SoC generations from peripheral register use. The CPU1 and CPU2 interrupt controllers are referenced from the E-P3 on,
  which may mark the first multi-core image processor. This needs a memory map per body first.
- Function lineage for the 2009 to 2011 MN103 bodies (E-P1 to E-P3, XZ-1, E-5). It needs an analysis base for each, and
  the string-based finder fails on them.

## Credits

Knix compiled the index of Olympus firmware model and maker codes. It let us fetch the firmware of all 64 bodies from the
manufacturer's update server.

## Further reading

- [Firmware source lineage](lineage.md) compares 25 recent bodies function by function.
- [Comparison of bodies](comparison.md) lists the hardware.

## Address reference

| what | address |
|---|---|
| E-P1 entry vector table | `0x00008000` |
| CPU1, CPU2 interrupt controllers (E-M5 III naming) | `0x99300000`, `0x99b00000` |

*Addresses used on this page.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the last firmware of 64 Olympus and OM System bodies, from the manufacturer's update server, 2026-12-04 to 2026-12-06. Function families from the 25-body run of 2026-12-04.
[^fw2]: Read in web-archive copies of the E-300, E-500 and E-330 updates, 2026-12-07. No copy of the E-1's firmware was found.
[^ext1]: Public announcement dates, checked 2026-12-06.
[^inf1]: Inferred, 2026-12-06.

## History

- Old E-System block 0s were first thought to be packed. They are dense MN103 code with few strings.
- 2026-12-07: archived E-300, E-500 and E-330 firmware showed MN103 back to 2004. The title changed from "2007 to 2025".

