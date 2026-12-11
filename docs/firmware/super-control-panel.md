# Super Control Panel cells

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-11.*

Which setting a Super Control Panel cell edits is decided by a small table. On the E-M5 III, one 8-byte row per picture
mode tells the Sharpness cell which setting to edit, and the table has empty rows to spare.[^fw1] Changing a row, or
redirecting the settings the cell reads and writes, makes a cell edit something else. The detail is for the E-M5 III
1.7, with what is known of the OM-5 1.2 and the OM-5 II 1.1.

The Super Control Panel (SCP) is the screen of shooting settings that opens with OK in shooting mode.[^man] Each
setting on it is a cell, and the picture-mode cell is called a tile in the firmware. Settings are numbered, as on [Settings and menus](settings-and-menus.md).

## Summary

- **A plain cell's setting comes from a table.** For Sharpness, Contrast, Saturation and Gradation, one table each
  maps the picture mode to the setting the cell edits. Changing a row changes what the cell edits.[^fw1]
- **OK opens a direct-setting screen.** It needs a record for the cell's setting in a list of 195 records. A setting
  with no record resets the camera when OK is pressed.[^fw1][^cam1]
- **Values go through the settings object.** Cell values are read and written through one getter and one setter. Hooking
  those two moves a cell to another setting with no table change, and the panel follows.[^fw1][^cam1]
- **What a cell shows is text, plus a few icons.** Cell values are text widgets, not pictures.[^emu1]
- **Touch is not traced** on any body yet.

## Cells and their settings

The function that builds each cell's entry (the item builder, `0x60d70a0b`) maps the picture mode to a per-mode
setting through four tables, one per cell. Each row is 8 bytes: a 32-bit picture mode, a 16-bit setting number and 2
bytes of padding.[^fw1]

| cell | table | second table |
|---|---|---|
| Sharpness | `0x61071d1c` | at +0x48 |
| Contrast | `0x61071d94` | at +0x48 |
| Saturation | `0x61071e0c` | at +0x48 |
| Gradation | `0x61071e84` | at +0x48 |

*The four mode-to-setting tables on the E-M5 III 1.7.[^fw1]*

The stock Sharpness rows map picture modes 7, 0, 1, 2, 5 and 3 to settings 296, 118, 121, 124, 182 and 127, followed by
3 empty rows. Saturation has no row for mode 3.[^fw1] Filling an empty row gives a picture mode its own setting for
that cell. We did this for the Color and Monochrome Profiles on our camera, and the cells then edited the new
settings.[^cam1] More rows than the empty ones would need a moved table.[^inf1]

### Drawing

- Plain cells draw only for picture modes in a fixed chain, 7, 0, 1, 2, 5, 3 and 6. The functions that draw the name,
  Sharpness, Contrast and Saturation cells (the drawers) each check it.[^fw1]
- Art filter layouts come from a list of 16 entries, read by the function that draws the tile (the tile drawer) and by
  the layout loop. Both stop at 16.[^fw1]
- The picture-mode tile's text comes from a 70-row table through one lookup function.[^fw1]
- The stock icons are UI pictures `0x18cf` (saturation), `0x18d0` (F, filter) and `0x18d1` (T, tone).[^fw1]
- Cell values are drawn as text widgets.[^emu1]

### Picture-mode tile

Turning the dial on the picture-mode tile steps through the panel's own list of 41 entries of 20 bytes. Each entry
holds an art filter id, a mode, a sub-setting, its value and the setting shown.[^fw1][^emu1]

## The OK button

OK does different things on different cells, but every value change goes through the same settings object.

- **On a plain cell,** OK opens the direct-setting screen, the one with the slider along the bottom. The call is
  `0x60dc7b63` with 18 and the setting number. The screen needs the setting's record in the list at `0x610b277c`
  (195 records of 24 bytes, found through key 18 of the table at `0x610b4264`). A setting with no record resets the
  camera.[^fw1][^cam1]
- **On the Highlight & Shadow cell,** OK sends event 31, with setting 382, to the shooting state machine (state 45 of SS_REC).
  The screen that opens, the tone curve, is chosen from the setting number.[^fw1]
- **Values are written** through the settings object, setter `0x6084d9c5` and getter `0x6084cfdd`. Redirecting these
  two for chosen settings moved cells in the Color and Monochrome Profiles to other settings on our camera, and the
  panel's tile followed.[^cam1]
- **Keys inside a direct-setting screen** reach the plain control handler `0x60d540d9`. Up is `0x9004`, down
  `0x9006`, the rear dial `0x9031`, the front dial `0x9032`, and holding OK sends `0xf802` then `0x903e`.[^cam1]

## Changing a cell

There are three ways in, depending on what should change.[^inf1]

1. **The setting a cell edits.** Add or change a row in the cell's mode-to-setting table, and make sure the new setting
   has a direct-setting record, or OK resets the camera. Or redirect the getter and setter for that setting while the
   picture mode is active.
2. **What OK does.** The cell's record in the direct-setting list decides the screen. A hook at the call that opens it
   can send OK somewhere else, such as an editor screen.
3. **What is drawn.** The cell drawers check the picture-mode chain. Labels are text widgets and icons are UI pictures.

In Monotone, the two cells that only show for monochrome are most likely Color Filter and Monochrome Color, with the F
and T icons. Which table row or drawer picks them isn't traced yet.[^inf1]

## Other cameras

The OM-5 is close to the E-M5 III here, and the OM-5 II has changed the most.

- **OM-5 1.2.** The same panel code by lineage, at other addresses, with one row fewer in most tables. The step list
  builder is `0x60e62c11`, the direct-setting screen `0x60eccbf6`, the tile list `0x61257d14` and the tile text table
  `0x61256d34` (69 rows). The per-cell setting tables have not been located yet, and most likely have the same
  shape.[^fw2][^inf1]
- **OM-5 II 1.1.** Its picture-mode screen is new, a side bar with mode, sharpness, contrast, saturation and
  gradation, and none of its functions pair with the E-M5 III's. The direct-setting screen does pair. `0x60ec8bb2` is
  identical to the E-M5 III's `0x60dc7b63`, so OK most likely works the same way. The cell tables and drawers need a
  fresh trace.[^fw3][^inf1]

## Open questions

- What a tap on a cell does, on any body.
- Which rows or drawers pick the monochrome-only cells.
- Where the OM-5's per-cell tables are.
- The OM-5 II's cell tables and drawers.

## Further reading

- [Settings and menus](settings-and-menus.md)
- [Screen pictures and colour](screen-pictures-and-colour.md)

## Address reference

| item | E-M5 III 1.7 | OM-5 1.2 | OM-5 II 1.1 |
|---|---|---|---|
| item builder | `0x60d70a0b` | | |
| Sharpness, Contrast, Saturation, Gradation tables | `0x61071d1c`, `0x61071d94`, `0x61071e0c`, `0x61071e84` | not located | |
| drawers: name, Sharpness, Contrast, Saturation | `0x60d81ab7`, `0x60d81c12`, `0x60d81ccd`, `0x60d81d86` | | |
| art layout list, tile drawer, layout loop | `0x610872f4`, `0x60d81ae9`, `0x60d80ecf` | art-list loops `0x60e75da7`, `0x60e75298` | |
| tile text table, lookup | `0x610863b0`, `0x60d71cc3` | `0x61256d34`, u16 lookup `0x60e637e4` | lookup `0x60e416da` |
| panel tile list, step list builder | `0x61072290`, `0x60d71181` | `0x61257d14`, `0x60e62c11` | |
| direct-setting screen | `0x60dc7b63` | `0x60eccbf6` | `0x60ec8bb2` |
| direct-setting records, key table | `0x610b277c`, `0x610b4264` | | |
| Highlight & Shadow sender, caller | `0x60e1c822`, `0x60dd1b88` | | |
| settings setter, getter, vtable | `0x6084d9c5`, `0x6084cfdd`, `0x60afd604` | | |
| control handler | `0x60d540d9` | | |
| picture-mode descriptor | | `0x61262948` | |

*Addresses for this page. Block0 addresses, base `0x60021020`.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the E-M5 III 1.7 firmware, 2026-11-19 to 2026-12-10.
[^man]: E-M5 III instruction manual.
[^fw2]: Read in the OM-5 1.2 firmware, 2026-11-19 to 2026-12-09.
[^fw3]: Read in the OM-5 II 1.1 firmware and matched against the E-M5 III, 2026-11-19 to 2026-12-09.
[^cam1]: Seen on our E-M5 III using test firmware based on the stock 1.7 software, 2026-11-20.
[^emu1]: Seen in the om-emu emulator, 2026-11-20 to 2026-12-08.
[^inf1]: Inferred, not tested, 2026-12-10.

