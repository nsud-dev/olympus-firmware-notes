# Printing

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

The E-M5 III can save a print order on the card, a list of pictures and copies for a print shop to use later. It uses the
Digital Print Order Format (DPOF).[^ext1] The firmware also has code for printing straight to a printer over USB with
PictBridge. The manual doesn't mention that, and Print isn't among the USB choices it shows, so we don't know whether an
owner can use it.[^ext2]

This page maps the printing code in the E-M5 III 1.7 firmware and compares it with the OM-5 1.2 and OM-5 II 1.1. We
worked from module names and text strings, without following the code of any function or testing it on a camera.[^fw1]
Names like these show that code exists. They don't show that it can be reached or that it works.

Addresses are E-M5 III 1.7 block0 addresses unless the OM-5 II is named. They are collected in
[Address reference](#address-reference).

## Summary

- Print orders are a stock feature. You choose the pictures and the number of copies in playback, and a shop that supports
  DPOF can print from the card. RAW files and movies can't be included.[^ext1] The order is saved as
  `MISC/AUTPRINT.MRK`.[^fw1]
- Direct printing is unconfirmed. In the PictBridge standard the printer acts as the computer, the USB host, and the
  camera as a Picture Transfer Protocol (PTP) device. The two sides swap XML "scripts" as files with fixed names, and the
  camera's code for reading them is the open-source Expat 1.95.5 XML parser.[^fw1][^fw2]
- The code has an Easy print, which uses the printer's defaults, and a Custom print with five modes. One of them prints
  from a saved print order.[^fw1]
- The printing code runs from the menus down to USB in about 1,670 functions across 75 modules.[^fw1]
- The OM-5 1.2 has the same printing code and screens as the E-M5 III. The OM-5 II 1.1 keeps the PictBridge engine and
  print orders but has no PictBridge screens.[^fw1]

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P5 and 17 other cameras. Older form on the E-M10. [All cameras](../bodies/cameras.md).*

## Layers at a glance

PictBridge is the CIPA standard DC-001. The printer is a USB host and the camera is a Picture Transfer Protocol (PTP)
device. The two sides exchange XML "scripts" as PTP file objects with fixed names.[^fw1]

The printing code sits in layers, from the menus at the top down to USB.[^fw1]

| layer | files and names | functions | what |
|---|---|---|---|
| GUI | `SS_PICTBRIDGE` state set, 26 `ID_ST_DPS_*` states, `userGuiDps::*` log | (in GUI) | connect wait, picture select, print mode, paper setup, trimming, printing, printer errors |
| app API | `OlyApiEasyPrint.cpp`, `OlyApiCustomPrint.cpp`, `OlyApiReservePrint.cpp` | 3 | `EasyPrint::*`, `CustomPrint::*`, `ReservePrint::*` |
| operation layer | `OlyHfwOpeEasyPrint*.cpp`, `OlyHfwOpeCustomPrint*.cpp`, `OlyHfwOpeRsvPrt*`, `OlyHfwOpePrintRequestEvFw.cpp` | ~120 | print jobs from playback, trimming, print-order edits |
| components | `Cmp_PictBridgeComponent.cpp`, `CmpRPri_ReservePrintComponent.cpp`, 31 `CmpPictBridge_Notify*` observers | 710 + 328 + 31 | PictBridge session state, page and capability changes, print-order edit |
| capability | `CapPbr_PictBridgeCommunicate.cpp`, 17 `CapPbr_Notify*` observers | 402 + 17 | talks DPS: `getCapability`, `startJob`, printer status, DPOF id request |
| device | `DevPic_PictBridgeDpst.cpp` | 8 | wraps the DPS transport for the capability layer |
| DPS engine | task `DPS_MAIN`, events `DPS_APP_EXEC` / `DPS_DPS_EXEC` / `DPS_GET_DPOF_INF` / `DPS_SAICAS_EXEC`, `api_dpst.c` (15 functions) | | builds and parses the XML scripts |
| XML parser | Expat 1.95.5, matched by source[^fw2] | | parses printer scripts |
| transport | DPST queues `QDPSTAPP` / `QDPSTDPS`, `[TPC DPST]` errors | | between the DPS engine and the PTP layer |
| PTP object store | `SAICAS_*` session, read, write, delete handlers | | serves the script files as PTP objects |
| USB | TPC class "print" (`usb tpc` value 1), USB Mode value 2, absent from the manual's connection choices[^ext2] | | see [USB](../hardware/usb.md) |

*Printing layers on the E-M5 III, top to bottom. Function counts are module-attributed functions.[^fw1]*

Module-attributed functions across these files add up to about 1,670 in 75 modules.[^fw1]

## PictBridge session

In a PictBridge session the printer acts as the computer and the camera acts as a device on its cable. The two sides
swap short text files that ask and answer questions. From the names in the firmware, a print is meant to go like
this.[^inf1] We haven't seen one, and the first step needs a Print option that the E-M5 III manual doesn't list.[^ext2]

1. The camera goes into its Print USB mode.
2. The camera and the printer find each other by reading each other's "discovery" files.
3. The camera asks what the printer can do, for example which paper sizes it takes.
4. The user picks images and settings on the camera.
5. The camera sends a print job. The printer reads each image from the camera and prints it.
6. The printer reports when it is done. It also reports paper, ink and jam problems.

The details of each step, as the firmware names them, follow.

- **Discovery and scripts.** The script file names are `DDISCVRY.DPS`, `HDISCVRY.DPS`, `HREQUEST.DPS`,
  `HRSPONSE.DPS`, `DREQUEST.DPS` and `DRSPONSE.DPS`. The root name is `pictbridge:/`. These are the standard DC-001
  names.[^fw1]
- **Script tags.** `configurePrintService`, `getCapability`, `startJob`, `dpsVersions`, `printServiceAvailable`,
  `paperSizes`, `layouts`, `datePrints`, `fileNamePrints`, `imagesPrinted`, `dpsPrintServiceStatus`, `printInfo`.
  This is the standard DPS 1.0 job vocabulary.[^fw1]
- **Flow seen in the capability log strings.** First `getCapability`. Then `startJob` with `_paperSize`,
  `_datePrint`, `_fileNamePrint` and `_pDpofInfo` per image. Then `PrintCompleted`, or `PrinterError` with
  `ERROR_STATUS_WARNING` (continue possible) or `ERROR_STATUS_FATAL`.[^fw1]
- **Printer errors the app sees.** `API_ERROR_PRINT_PAPER`, `_PRINT_INK`, `_PRINT_JAMMING`, `_PRINTER`,
  `_CONNECT_PRINTER`, `_NO_DPOF`, `_CANNOT_PRINT`.[^fw1]
- **Progress reports.** The code has names for three kinds of job (easy, custom and print order), and for reporting that
  a print is ready, started, finished or in trouble. The [address reference](#address-reference) lists them.[^fw1]
- **Enable parameter.** `PRM_MODE_DPS_ENABLE` has id `0x0da1`, is stored in flash and defaults to 1.[^fw1] Its effect
  is untraced.[^inf1]

## Print modes and settings

The code has two kinds of direct printing. Easy print takes the printer's own settings, and custom print has settings for
the user to choose. We don't know whether either can be reached on the camera.

- **Easy print.** For the current playback image, with the printer's defaults. Its methods are
  `startEasyPrintService`, `select`, `print`, `abortPrint`, `continuePrint` and `endEasyPrintService`.[^fw1]
- **Custom print.** It has five modes.[^fw1]
    - `PRINT_MODE_NORMAL` 0, selected frames
    - `PRINT_MODE_ALL` 1
    - `PRINT_MODE_MULTI` 2, several images on one sheet
    - `PRINT_MODE_ALL_INDEX` 3, an index sheet
    - `PRINT_MODE_DPOF` 4, print the card's print order
- **Per-job settings.** Paper size and borders (`changePaperSize`, `changeBorderSetting`,
  `TraPrintPaperInfoContainer`), multi count, print count per image, date print, file name print and trimming. Trimming
  sets size and position and has its own preview, `makePreview`. The paper sizes offered come from the printer's
  capability reply.[^fw1]
- **Date stamp values.** `PRINT_NOTHING` 0, `PRINT_DATE` 1, `PRINT_TIME` 2.[^fw1]

## DPOF print orders

A print order is a list of images and copies saved on the card. You mark the images and copy counts in playback, and a
print shop that supports DPOF can print from the card. RAW files and movies can't go in an order. The camera can't edit an
order made on another device, and making a new one deletes it. You can also remove single pictures or reset the whole
order.[^ext1]

- **Edit layer.** `CmpRPri_ReservePrintComponent` and `OlyHfwOpeRsvPrt` provide `start`, `singleMode`, `reservePrint`,
  `changePrintCount`, `changeDatePrint`, `hasReservation`, `eraseReservation` and `canReserve`. Playback flags each
  image with `reservePrint` (`PlaySingleFrame::isReservePrint`).[^fw1]
- **Card file.** The DCF layer writes `MISC/AUTPRINT.MRK`. The `[dpofnode]` and `[dpoftmpnode]` error strings sit right
  after the writer strings.[^fw1] See also: [still image back end](../firmware/still-backend.md).
- **Print from the order.** `PRINT_MODE_DPOF` asks the DPS engine for DPOF info (`DPS_GET_DPOF_INF`). The capability
  layer requests DPOF ids (`CapPbr_NotifyReqDpofID*`).[^fw1]
- **Share order.** The Wi-Fi share order (`olis` shell, `IMGSHARE`) is a separate list, not DPOF.[^fw1] See also:
  [user shell commands](shell-commands.md).

## OM-5 and OM-5 II

The OM-5 has the same printing code as the E-M5 III. The OM-5 II uses a newer menu system without the PictBridge
screens.[^fw1] That doesn't show a lost feature, because we haven't confirmed that the E-M5 III offers direct printing
either. The table shows which parts each program has.

| item | E-M5 III 1.7 | OM-5 1.2 | OM-5 II 1.1 |
|---|---|---|---|
| PictBridge cap / component / DPS / Expat strings | yes | yes (same set) | yes (100 of the 103 PictBridge names) |
| `SS_PICTBRIDGE` and `ID_ST_DPS_*` GUI states | yes | yes | **no** |
| PictBridge key-assign handlers (`customKeyAssignment_*_dps*`) | yes | yes | **no** |
| `usb tpc ... print` and USB "print select" handler name | yes | yes | yes |
| DPOF edit layer and `AUTPRINT.MRK` writer | yes | yes | yes |
| a function named `MediaCtrl::erasePrintReservation` | no | no | yes |

*Printing parts in the three programs, from string-set diffs of the three block0 images.[^fw1]*

The OM-5 II moved to the newer menu system and did not carry the PictBridge screens over. The PictBridge engine below
it is still in the image, along with a newly named function for clearing print orders.[^fw1] Clearing them isn't new in
itself, because the E-M5 III's menu can already do it.[^ext1]

Language resources in OM-5 II block1 still hold "Print Order", "Reset Print Orders", "PC/Custom Print" and "Print Mode
Select".[^fw1] Whether the OM-5 II USB menu still offers Print is unchecked. So is whether its print-order screen is
reachable. A menu walk in the om-emu emulator would settle both.[^inf1]

## Open questions

- Whether direct printing can be reached on a stock E-M5 III, and whether it works.
- Which CPU runs `DPS_MAIN`, and the DPS task's message ids.
- What `PRM_MODE_DPS_ENABLE` gates.
- Whether the OM-5 II USB menu and playback menu have Print and Print Order entries (om-emu).

## Further reading

- [USB](../hardware/usb.md) covers the USB modes, including Print.

## Address reference

E-M5 III 1.7 block0 addresses (base `0x60021020`) unless the OM-5 II is named. An address followed by "from" is the
start of a run of names.

| layer | item | address |
|---|---|---|
| GUI | `ID_ST_DPS_*` state names | from `0x610fafbf` |
| GUI | `userGuiDps::*` log | `0x61104943` |
| app API | method names | from `0x60ab088f` |
| operation layer | `OlyHfwOpeEasyPrint*.cpp` | `0x607fd8a1` |
| operation layer | `OlyHfwOpeCustomPrint*.cpp` | `0x607f8529` |
| components | `Cmp_PictBridgeComponent.cpp` | `0x60a22ad6` to `0x60a341d2` |
| components | `CmpRPri_ReservePrintComponent.cpp` | `0x60a61b08` to `0x60a6571c` |
| capability | `CapPbr_PictBridgeCommunicate.cpp` | `0x608ff79b` to `0x60905cb1` |
| device | `DevPic_PictBridgeDpst.cpp` | `0x60a93873` |
| DPS engine | task name `DPS_MAIN` | `0x601fc610` |
| DPS engine | `DPS_*` event names | from `0x614412e2` |
| DPS engine | `api_dpst.c` | `0x602e2611` |
| XML parser | Expat 1.95.5 | from `0x60c3ff92` |
| transport | DPST queues `QDPSTAPP` / `QDPSTDPS` | `0x613ab8a0` |
| transport | `[TPC DPST]` errors | `0x613ac195` |
| PTP object store | `SAICAS_*` handler strings | from `0x60e54fbd` |

*Printing layers.*

| item | address |
|---|---|
| discovery and script file names | `0x60e54f6c`, and from `0x60e64570` |
| root name `pictbridge:/` | `0x60e64715` |
| script tags | from `0x60e64d57` |
| capability log strings | from `0x60b45183` |
| `API_ERROR_*` printer errors | from `0x60aa45d1` |
| job callbacks `CBC_EASY_PRINT`, `CBC_CUSTOM_PRINT`, `CBC_RESERVE_PRINT`, and status codes `CBS_READY_PRINT`, `CBS_START_PRINT`, `CBS_END_PRINT`, `CBS_PRINTER_ERROR`, `CBS_RECOVER_PRINTER_ERROR`, `CBS_CHANGE_PRINTER_SETTING`, `CBS_GET_PRINT_COUNT` | from `0x60aa5309` |
| `PRM_MODE_DPS_ENABLE` | `0x613a96a1` |
| `PRINT_MODE_*` names | from `0x60af31c1` |
| date stamp values | from `0x60aeb9f8` |
| `AUTPRINT.MRK` writer strings | `0x607402e8` |
| `MediaCtrl::erasePrintReservation` (OM-5 II 1.1) | `0x60b55442` |

*PictBridge session, print modes and print orders.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware, 2026-11-25. Module names from the symbol table and string sets from block0 of the
    E-M5 III 1.7, OM-5 1.2 and OM-5 II 1.1 programs. No function was disassembled.
[^fw2]: Read in the firmware. Expat was matched by its source code.
[^inf1]: Inferred. Not traced to the end.
[^ext1]: [E-M5 Mark III manual](https://download.omsystem.com/pages/inst/em5m3/manual_em5m3_ENU.pdf#page=120),
    pp. 120–121. DPOF is also among the standards on p. 244. Checked 2026-12-29.
[^ext2]: [The same manual](https://download.omsystem.com/pages/inst/em5m3/manual_em5m3_ENU.pdf#page=208), searched for
    PictBridge and direct printing without a match. The USB choices are on p. 208. Checked 2026-12-29.

## History

- 2026-12-29: we said the camera can print straight to a printer over USB. We had only found names for that code. The
  E-M5 III's manual describes print orders and doesn't mention PictBridge.
- 2026-12-29: we gave Print as USB Mode option 6. Its value is 2. We also called resetting all print orders new in the
  OM-5 II, but the E-M5 III has it.

