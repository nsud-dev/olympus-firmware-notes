# Settings and menus

<!-- house style -->

*New to these guides? Read [Before you start](before-you-start.md) and [Boot, a walk-through](boot.md) first.*

Turn High Res Shot on in Shooting Menu 2 on the E-M5 III running firmware 1.7. The menu uses the row's
setting id to change a value in RAM. Switch the camera off normally and the settings store saves the change
to flash, so the camera can load it the next time it starts.

## Key points

- The menu uses separate lookups for a row's text, picker choices and current value.
- High Res Shot's setting id leads to a property and sub-index, which the settings code uses to find its value in RAM.
- The normal power-off save includes the unused tail of the user-settings image, where the Live ND example keeps its
  values.
- The menu getter and setter can run during boot, so any code they call must already be ready.

## Overview

```mermaid
flowchart TD
  TAB["menu tab"] --> ROW["menu row (setting id 772)"]
  ROW --> TTL["title and help (string ids)"]
  TTL --> TXT["text in the current language"]
  ROW --> PCK["picker choices (option-value record for 772)"]
  ROW --> SET["getter and setter: setting table"]
  SET --> IMG[("property access: settings image in RAM")]
  IMG -- "settings save at power-off" --> FL[("flash")]
  classDef focus stroke-width:3px
  class ROW focus
```
*One menu row and the three lookups it fans out to. The row, the subject of this guide, has a bold outline. Arrows show which table leads to which.*

## 1. Value types

The menu uses a **setting id** to identify a row that edits a setting. The settings code looks up that id and
gets a **property number** and a **sub-index**. The property identifies the data and the sub-index selects a value
when a property holds several. A **string id** identifies text. The **value** itself is what changes when you select
a choice.

| field | what it identifies | High Res Shot |
|---|---|---|
| setting id | setting used by the menu and other callers | 772 |
| property number | property used by the settings code | 0xf1a1 |
| sub-index | value within the property | 0 |
| value | current choice | 0 for Off, 1 for On |
| string id | title or help text | 2438 / 2439 |

*The numbers carried by the High Res Shot row and the settings code.*

The E-M5 III has 1,650 ordinary setting ids (0 to 1649) and several special ranges. The property's low three
bits encode the value size. A size code of 4 means 32 bits, 2 means 16 bits, and the other codes use one byte.
For High Res Shot, `0xf1a1 & 7 = 1`, so its value takes one byte.

When comparing camera models, match the property number first. It maps to setting 772 here, 771 on the OM-5
and 770 on the E-M1 III. The High Res Shot meaning on the other bodies is inferred.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| setting → property table | 0x604de68c, 4-byte entries {u16 property, u16 index}, ids 0-1649 | [code] |
| extra id ranges | 3000-3019, 4000-4021, 4500-4521, 10000-10071, 15000-15267 (table 0x604e021c); lookup 0x602e6b2a | [code] |
| size code = property & 7 | 0xf1a1 & 7 = 1 (one byte), size switch 0x6005ce8d | [code] 2026-11-19 |
| High Res Shot | id 772 → {0xf1a1, 0}; default 1 (table 0x604b20ac) | [code] |
| same property, other ids | OM-5 771, E-M1 III 770, OM-5 II 771, OM-1 770, PEN-F 779 | [code]; meaning on other bodies [inferred] |

*Setting ids and properties in the firmware.*

Sources: [settings and menus: setting ids to properties](../firmware/settings-and-menus.md#from-setting-ids-to-properties).
</details>

## 2. Storage

High Res Shot is one of the properties in store 50, the user-settings store. The **store** holds a 256 KiB
image, the live byte block in RAM. Each saved copy in flash is called a **bank**. At boot the settings code loads
the saved data and builds a property lookup, so callers can ask for a property by number.

The **registry** is the store’s ordered list of properties. Values are packed in that order without ids alongside them.
Inserting a property in the middle would shift every later value, so saved settings would be read from the wrong places.
The stock values end before the image does, leaving a tail that still travels with the saved image.

Each saved copy carries the store id and a checksum. Store 50 has two banks in flash. The camera alternates between them
when it saves, and a counter picks the newer valid one at boot. Boot loads the whole bank when it is valid. If boot
cannot load a valid copy, the settings code rebuilds the defaults. Each value follows the last in
registry order, aligned to its own size.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| user settings store | store 50 (0x32); list 0x60098998-0x600bd004 (1,028 properties); RAM image 0x623d1000, 0x40000 bytes | [code] |
| High Res Shot in the list | 0x600bcc48 | [code] |
| property get / set | 0x6005ce6b(prop, index, 0) / 0x6005cf1c(prop, index, 0, value) | [code] |
| bank validity | header store id and 16-bit sum of zero, with a counter to choose among valid copies when there are two | [code] |
| load at boot | whole bank into the image via 0x6005aa15 → 0x6005ad45 | [code] 2026-11-18 |
| store 50 banks | 0x40240000 and 0x40280000 in flash, with a RAM cache at 0xa294e000 | [code] 2026-11-25 |

*The settings store in the firmware.*

Sources: [settings storage](../firmware/settings-and-menus.md#how-saved-settings-are-stored), [save trace](../firmware/settings-and-menus.md#when-saved-settings-are-written).
</details>

## 3. Saving

Changing High Res Shot updates its live value in RAM. During normal power-off, the shutdown path calls the
store's save routine. The routine compares the live settings data with the saved copy, including the unused tail.
If the data differs, it updates the counter and checksum and hands the image to the flash writer. Pulling the
battery can lose changes made since the last save.

Bytes placed in the unused tail go through that same save and load path. Live ND's menu values survived a normal power
cycle on the E-M5 III using test firmware based on stock 1.7. The effect of a settings reset or a stock settings restore
on those bytes is still open.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| save | 0x6005aaaf: compare from +8 for image size − 12 bytes, then counter, checksum and flash write via 0x6005a177 | [code] |
| power-off path | 0x60128eb1 saves store 50, then waits for the power to go | [code] |
| tail bytes survive a normal power cycle | Live ND rows using test firmware based on stock 1.7 | [camera] 2026-11-19 |

*Saving settings in the firmware.*

Sources: [settings save trace](../firmware/settings-and-menus.md#when-saved-settings-are-written), [Live ND values](../features/saved-settings-and-menu-rows.md#where-the-values-live).
</details>

## 4. Menu rows

When you open Shooting Menu 2, the menu code reads the tab's row list. High Res Shot is sixth in the stock
seven-row list. Each row id lets the renderer find a title and help entry. Those entries carry string ids, which
the string lookup resolves in the current language.

Press right on High Res Shot and the picker asks for the row's **option-value record**. The record gives the
number of choices and the value each choice passes to the setter. This picker offers Off and On through the
values 0 and 1. A row whose id has no option-value record gets an empty picker.

Some rows, such as Bracketing, open a page. A row action routes the key press to the controller, and the
screen, controller and page tables tell the menu which page to show and which rows belong on it. The full
mapping from stock row actions to pages or pickers is still open.

<p class="shots">
<a href="../images/menu-shooting-2-help.webp"><img src="../images/menu-shooting-2-help.webp" alt="Shooting Menu 2 with a help text" width="360"></a>
<a href="../images/menu-custom-a1.webp"><img src="../images/menu-custom-a1.webp" alt="The A1 page of the Custom Menu" width="360"></a>
</p>

*Left, Shooting Menu 2 with the help text for its Bracketing row. Its last row, Live ND Shooting, is one of ours (section 7). Right, page A1 (AF/MF) of the Custom Menu, the tab with the gear icon. Its rows are split into lettered groups, picked from the column of letters on the left. Emulator screenshots.*

Shooting Menu 2 has room for seven rows in the stock tab layout. An eighth overlapped the first in the
emulator. Some submenu lists have their own scrolling behaviour.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| tab lists | key table 0x6106a714 (keys 0x4e-0x54); Shooting 2 list 0x6106a644 | [code] |
| stock top-level tab layout | an eighth row overlapped row 0 in the emulator | [emu] 2026-11-19 |
| per-tab title / help lists | descriptors 0x610938b0; High Res title 0x61092af0, help 0x61092d84 (kind 4) | [code] |
| string lookup | 0x60c9350c(id); 34 languages × 3,447 strings | [code] |
| option-value records | static table 0x604d4ee4 (1,215 × 20 B), RAM hash 0x62118d08 built at boot | [code] |
| page chain | screen table 0x610b166c → controller table 0x61064b98 → submenu 0x61069f60 → page records 0x610d5794 | [code] |

*Menu tables in the firmware.*

Sources: [menu tables and row actions](../firmware/settings-and-menus.md#how-menus-are-built), [scrolling submenu](../features/saved-settings-and-menu-rows.md#scrolling-page).
</details>

## 5. Row to value

The High Res Shot row asks the menu getter for setting 772 when it needs to display the current value.
When you pick a choice, the menu setter takes the same id and the new value. Both look up the property and
sub-index and hand them to the property access code. On this path the property access code resolves the
location in RAM.

The menu's place for the row and the store's place for the value can therefore change independently. Some
other values bypass these accessors, and the special paths for ids such as 6000 are only
partly traced. The [OM-5 II settings map](../bodies/settings-map-om5ii.md#custom-modes) says how custom modes are kept.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| menu getter / setter | 0x602e6a02 / 0x602e6f11 | [code] |
| called during boot, before any menu opens | yes | [camera] |

*The menu getter and setter in the firmware.*

Sources: [one stock row end to end](../firmware/settings-and-menus.md#one-stock-row-end-to-end), [boot lesson](../features/saved-settings-and-menu-rows.md#where-the-code-goes-the-boot-lesson).
</details>

## 6. Adding settings

The obvious route, a new setting id and property for each new row, is blocked in several places. The stock ranges are
packed together with their caches, and each existing entry already has a property. A new stock range would also need
defaults and per-id data. The custom-mode save format uses setting ids up through 1649. Each custom-mode bank has 1,650
slots, so extending that range would affect the saved layout. The property registry sits in the early boot copy, where
the current list has no room to grow in place.

The Live ND example keeps the stock setting tables and registry in place. Its own ids reach values in the
unused tail through the menu accessors.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| no free id in any range | lookup 0x602e6b2a, 9 `cmp 15267` sites | [code] |
| custom modes by id | property 34260, index = slot × 3300 + bank × 1650 + id, ids above 1649 ignored | [code] |
| per-id data | defaults 0x602d364d, arrays 0x602e6f35 / 0x602e7088, reset loops 0x602cd3b0 / 0x602d2e0c | [code] |

*Why new setting ids are blocked, in the firmware.*

Sources: [settings and menus: no free setting ids](../firmware/settings-and-menus.md#no-free-setting-ids).
</details>

## 7. Example: the Live ND rows

On our E-M5 III using test firmware based on stock 1.7, Live ND Shooting sits after High Res Shot. RC Mode moves to
Shooting Menu 1 so Shooting Menu 2 still has seven rows. Press right and the menu opens a page, drawn by the stock menu
code, with three rows. Live ND Shooting and LV Simulation each offer Off and On. ND Number offers ND2, ND4, ND8 and
ND16.

The menu getter and setter route the three new setting ids to bytes in the unused tail of store 50. On first menu use
the extension checks a marker before trusting those bytes. A missing marker means the tail may contain old data, so the
extension writes defaults and the marker into RAM. Reads also check the value ranges. The camera saves the resulting
bytes as part of its usual settings save.

The page uses the stock menu renderer. Its screen, controller and page records agree on the destination of
the right press and on the rows to display. String ids let the renderer look up the new labels. Separate
option-value records let the picker offer the right choices when the page is first used.

The saved-tail idea comes from [Caduceus](../features/saved-settings-and-menu-rows.md#credits).

<p class="shots">
<a href="../images/live-nd-page.webp"><img src="../images/live-nd-page.webp" alt="The Live ND Shooting page" width="360"></a>
<a href="../images/live-nd-nd-picker.webp"><img src="../images/live-nd-nd-picker.webp" alt="Picking the ND number" width="360"></a>
</p>

*Left, the new page with its three rows. Right, the ND Number picker with its four values. Emulator screenshots.*

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| value block | settings image +0x39f00 (RAM 0x6240af00), 4-byte marker, +4 On/Off, +5 ND code, +6 LV Simulation, +8 to +0x47 reserved | [code], [camera] |
| ND code | 1, 2, 3, 4 select ND2, ND4, ND8, ND16 | [code], [camera] |
| menu accessors and ids assigned to the three rows | 0x602e6a02 / 0x602e6f11, ids 16000-16002 | [camera] |
| tab move | RC Mode (180) to the end of Shooting 1 | [camera] |
| text lookup | lookup 0x60c9350c, ids 4000-4015 | [camera] |
| page metadata | an additional page record, controller and submenu entry | [camera] |
| picker records | linked into 0x62118d08 on first menu use | [camera] |

*The Live ND rows on our E-M5 III using test firmware based on stock 1.7, 2026-11-19.*

Sources: [saved settings and menu rows](../features/saved-settings-and-menu-rows.md).
</details>

## 8. Code placement

Start-up calls the menu getter and setter before a menu opens. The loader tasks read sections 1 to 10 in
number order. A section is marked ready later than it is read. Sections 2 to 6 become ready individually, and sections
7 to 10 become ready together at start-up stage `5_1`. Until a section is ready, the access monitor can stop
boot if code reaches it.

In the first camera test the getter reached code in the gap after section 7 too early and the camera
boot-looped. The emulator lacked the monitor and ran the same code. In the working placement, a guard
uses the stock accessors while section 3 is unavailable. Once its ready bit is set, the guard can hand off
to the extension. The string lookup runs from a later section, and the picker records are registered
when the menu first needs them. The extension code must lie inside the area actually loaded for section 3
for its ready bit to cover it.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| section 3 gap | 0x605d4000-0x605da000, working guarded placement | [camera] |
| ready bit for section 3 | bit 0x04 of 0xa26565c0 | [camera] |
| first attempt (section 7 gap) | boot loop on our E-M5 III using test firmware based on stock 1.7 | [camera] 2026-11-19 |

*Code placement for the Live ND rows.*

Sources: [saved settings and menu rows: the boot lesson](../features/saved-settings-and-menu-rows.md#where-the-code-goes-the-boot-lesson),
[section readiness](../firmware/boot-and-sections.md#loaded-is-not-usable).
</details>

## 9. Proven results

On one E-M5 III using test firmware based on stock 1.7, the new page opened after the guarded code placement, the
pickers worked and values persisted through normal power-off and restart. The camera test observed English text. Other
language coverage comes from the emulator. The extension's page and saved values have yet to be verified on another
body. The effect of reset and restore on the saved block remains open.

Sources: [saved settings and menu rows](../features/saved-settings-and-menu-rows.md).

## Our features

A stock setting can already have a property and accessors even when it has no visible row. The focus-stack
shot count is one example. In the emulator, a new row showed the existing value but could not change it
until the page's picker recognised the setting id. Displaying a value and sending a new value to its setter
are separate menu actions.

Sources: [submenu pages](../firmware/settings-and-menus.md#submenu-pages).

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P5 and 10 other cameras. [All cameras](../bodies/cameras.md).*

| firmware detail | E-M5 III 1.7 | OM-5 1.2 | E-M1 III 1.6 | OM-5 II 1.1 | OM-1 1.9 | PEN-F 3.1 |
|---|---|---|---|---|---|---|
| setting-to-property table | mapped | matching opening entries | matching opening entries | matching opening entries | matching opening entries | matching opening entries |
| setting id for property 0xf1a1 | 772 | 771 | 770 | 771 | 770 | 779 |
| ordinary id range | 0–1649 | 0–1892 | not checked | 0–2264 | not checked | not checked |
| top-level menu and row count | seven rows in Shooting Menu 2 | seven rows in Shooting Menu 2 | not checked | OM-1-style menus | OM-1-style menus | not checked |

*Settings and menu details across camera bodies. The property number matches. Its High Res Shot meaning outside the E-M5 III is inferred.*

Sources: [setting ids across bodies](../firmware/settings-and-menus.md#same-table-on-every-body), [top-level menu tabs](../firmware/settings-and-menus.md#adding-a-row-to-a-top-level-tab).

## Further reading

- [Settings and menus](../firmware/settings-and-menus.md) has the reference notes behind every step.
- [Saved settings and menu rows](../features/saved-settings-and-menu-rows.md) describes the Live ND rows and the boot
  lesson.
- [Boot and sections](../firmware/boot-and-sections.md) explains when each section becomes ready.

## History

- 2026-12-29: the guide said how the registry maps each property to its offset was partly open. The rule is known. Values
  follow registry order, each aligned to its own size.
- 2026-12-29: the guide said store 50 has one bank. It has two. The
  [older reading](../firmware/settings-and-menus.md#history) took a copy in RAM for a bank.

