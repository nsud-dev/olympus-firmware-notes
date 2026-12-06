# Settings map OM-5 II

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-06.*

The OM-5 II runs a newer version of the OM-5 firmware with a new menu system. This page compares its settings with
the OM-5's and the E-M5 III's, one by one. It is meant for anyone who changes or studies settings on the OM-5 II, and
for anyone who moves settings between these cameras. It builds on the
[E-M5 III ↔ OM-5 settings map](settings-map-om5.md), which explains setting numbers and saved values.

In detail, the page maps every setting id and every saved value of the OM-5 II 1.1 against the OM-5 1.2 and the E-M5 III 1.7.
It follows the same method as the [E-M5 III ↔ OM-5 map](settings-map-om5.md), which explains setting ids,
properties and the option records. Here the focus is what the OM-5 II changed, how its saved settings reach flash, and
the traps we found on the way. Nothing here was tried on a camera.

The small numbers after a fact link to [Sources and dates](#sources-and-dates), which say how the fact is known and when.
On the notes site the number's colour shows the evidence: blue = read in the firmware, grey = inferred, amber = a
correction.

## Summary

- **About 2,900 setting numbers.** The OM-5 II has 2,885 setting ids, against 2,363 on the OM-5 and 2,054 on the
  E-M5 III.[^fw1]
- **Renumbering from 908.** Ids 0 to 907 are the same on the OM-5 and the OM-5 II. Most shared settings keep their
  meaning, but from id 908 onwards the OM-5 II counts differently.[^fw2]
- **The same number can mean another setting.** A number taken from an OM-5 or E-M5 III note can point at a different
  setting on the OM-5 II. OM-5 ids 1681 to 1683 are Live ND, but on the OM-5 II they are autofocus settings.[^fw2]
- **573 new settings.** The main ones are Live GND, two-level zebras, SH2 Pro Capture limits, focus stacking step and
  charge time, Starry Sky AF start and the computational modes panel. There is no setting for body, head or eye
  priority in subject detection.[^fw2]
- **A second store.** The OM-5 II keeps language, world time and the Wi-Fi security choice apart from the other saved
  settings.[^fw1][^fw2]
- **Desk research only.** The map comes from reading the three firmware files. Nothing was tried on a camera.

## Setting tables

Each menu row has a setting number, and behind it sits the stored value. The main block grows
from 1,893 numbers on the OM-5 to 2,265 on the OM-5 II. The OM-5 II keeps the OM-5's layout of one main table and five range tables, back to back in the order 3000, 4500,
4000, 10000 and 15000. The id lookup walks the ranges with one compare pair per range.[^fw1]

| table | E-M5 III 1.7 | OM-5 1.2 | OM-5 II 1.1 |
|---|---|---|---|
| main | 0–1649 | 0–1892 | 0–2264 |
| range 3000 | 3000–3019 | 3000–3032 | 3000–3046 |
| range 4500 (u16 property only) | 4500–4521 | 4500–4521 | 4500–4521 |
| range 4000 (u16 property only) | 4000–4021 | 4000–4022 | 4000–4022 |
| range 10000 | 10000–10071 | 10000–10110 | 10000–10069 |
| range 15000 | 15000–15267 | 15000–15280 | 15000–15457 |
| total ids | 2,054 | 2,363 | 2,885 |

*Setting id ranges in each body, from the compare limits in each body's id lookup.[^fw1]*

- The 10000 range shrank. The OM-5's 10071 to 10110 and 10006 have no OM-5 II partner.[^fw1]
- Per-id u32 default tables cover the main, 10000 and 15000 ranges, as in the other bodies.[^fw1]
- There are 1,589 option-value records (OM-5 1,439, E-M5 III 1,215). Their 20-byte format is unchanged.[^fw1]
- The lookup keeps a RAM cache of resolved entries per id, filled on first use.[^fw1]

## Key names

The `MODE_*` key names sit in block 2 as one dense list of 52-byte names. The index is the setting id, as on the
OM-5.[^fw1]

- Of the 1,880 names the OM-5 II shares with the OM-5, 1,875 sit on the same property and sub-index on both bodies,
  even where the id moved by hundreds. The five misses are long names cut to the same 51 characters.[^fw2]
- **The list does not stop at the main table.** Its next 47 names are the 3000-range ids in order, so list index
  2265 + k names id 3000 + k. The OM-5 works the same way (1893 + k). All 33 names the two bodies share in this range
  sit on the same property.[^fw2]
- The last 40 names (`MODE_INFO_NULL`, the `MODE_EDIT_*` playback edits and label markers) have no id range in the
  lookup. They are left unplaced.[^fw2]
- Long names can collide after the cut. Pair by property and sub-index, and treat the name as a label.[^inf1]

The OM-5 II settles three ids the [C++ shooting layer](../firmware/cpp-shooting-layer.md) reads.[^fw2]

| id | name | property | what it does |
|---:|---|---|---|
| 1184 | `MODE_ZERO_TIME_LAG` | `0x53f1` | Pro Capture (E-M5 III id 1150, OM-5 1148) |
| 1708 | `MODE_PIXSHIFT_SR_HANDHELD` | `0x1e31` | handheld choice of High Res (OM-5 1680) |
| 1709 | `MODE_DIGITAL_ND` | `0x1e41` | Live ND on (OM-5 1681) |

*Three OM-5 II ids that pick shooting parts.[^fw2]*

## Settings that moved

1,834 settings are shared with the OM-5 with the same meaning, and 800 of them have a new number. Ids are only labels. The property and sub-index are what the camera stores, so the map pairs by those.[^fw1]

| OM-5 II against | same | renumbered | changed | other property | new on OM-5 II | no OM-5 II partner |
|---|---:|---:|---:|---:|---:|---:|
| OM-5 1.2 | 1,034 | 800 | 477 | 0 | 573 | 51 |
| E-M5 III 1.7 | 888 | 620 | 514 | 2 | 860 | 29 |

*Every OM-5 II setting id paired with the other two bodies by stored property. "Changed" covers a different default, choices or element count, and for the E-M5 III also 21 settings whose key name differs.[^fw2]*

- **Renumbering starts at id 908.** Ids 0 to 907 are the same on the OM-5 and the OM-5 II. From 908 the shift grows in
  steps to +34 to +36 around the custom and AF settings, with larger jumps past 2059.[^fw2]
- **Most "changed" rows are grown arrays.** Colour and monochrome profiles hold 4 sets instead of 3. Custom buttons
  grow from 20 to 24, info-display pattern lists from 14–16 to 21, the My Set lists from 4 to 10, and the long-press
  list from 19 to 31.[^fw2]
- **New on the OM-5 II (573).** The main groups are Live GND (2166 to 2175), two-level zebras (1978 to 1980), SH2
  Pro Capture and sequential limits, a third custom info display, focus stacking step, charge time and cursor (2123 to
  2125), Starry Sky AF start (2120), subject display (2060, 2061), subject priority (2154 to 2159), the computational
  modes panel, USB power supply (2132) and many "recently used" menu cursors.[^fw2]
- **No part-preference setting.** None of the OM-5 II names covers body, head or eye priority for subject detection.
  The OM-1 has that choice. A mod that needs it has to keep its own value.[^fw2]
- **Values that are setting ids** still occur. The new `MODE_FOCUS_STACKING_DIRECT_CURSOR` (2125) offers 1495, 2123 and
  2124, which are the ids of the shot count, step and charge time. That also confirms the name order.[^fw2]

| setting | E-M5 III | OM-5 | OM-5 II | property |
|---|---:|---:|---:|---|
| Pro Capture (`MODE_ZERO_TIME_LAG`) | 1150 | 1148 | 1184 | `0x53f1` |
| focus stacking shot count | 1448 | 1459 | 1495 | `0x9842` |
| High Res handheld choice | | 1680 | 1708 | `0x1e31` |
| Live ND on, ND number, live view | | 1681–1683 | 1709–1711 | `0x1e41`–`0x1e61` |
| subject detection | | 1684 | 1712 | `0x1e71` |
| Starry Sky AF | | 1839–1845 | 1864–1870 | `0xb981`–`0xb9c1` |
| Live GND | | | 2166–2175 | `0xa941`… |
| zebra on, level 1, level 2 | | | 1978–1980 | `0x49c1`, `0x4b41`, `0x4b51` |
| Connection Security (`MODE_WIFI_AP_SECURITY`) | | | 3035 | `0xe231` |
| power-off state (`MODE_POWEROFF`) | 3016 | 3023 | 3025 | `0xa011` |

*Settings that mods and other pages use, by id on each body. Empty means the body has no such id.[^fw2]*

> [!WARNING]
> The same id means different things on the OM-5 and the OM-5 II. OM-5 ids 1681 to 1683 are Live ND. On the OM-5 II
> they are AF centre-priority entries and C-AF centre start. A value written by OM-5 id lands in the wrong setting.

## Saved user settings

The OM-5 II saves its settings the same way as the older cameras, marked with a layout number of its own. The saved
user settings are one store image of 256 KB, packed in registry order without ids, as on the other
bodies.[^fw1]

| item | E-M5 III 1.7 | OM-5 1.2 | OM-5 II 1.1 |
|---|---|---|---|
| layout id (u16 at +0) | `0x32` | `0x0a` | `0x17` |
| properties | 1,028 | 1,105 | 1,219 |
| packed size | `0x22cd4` | `0x27eb8` | `0x304a1` |

*User store of each body.[^fw1]*

- **Each body resets the others' images.** The layout id is the first word of each registry, and the boot check
  compares it. All three ids differ.[^fw1]
- **Shared properties.** 1,012 properties are in all three user stores. The OM-5 II shares 81 more with the OM-5. 126
  are OM-5 II only. 63 shared properties change their element count between the OM-5 and the OM-5 II.[^fw2]
- **Header, check word and counter** work as on the other bodies. The check, check-word and counter functions are
  exact twins of the OM-5's.[^fw1]

### Settings that left the user store

Twelve OM-5 properties moved out of the OM-5 II user store. They are language, the language and world-time flags,
home and travel time zones with summer time, location, the time difference and the Wi-Fi private setup state.[^fw2]

- On the OM-5 II they sit in store `0x4a`, together with the new Connection Security and BLE remote pairing. Store
  `0x4a` is the second store, the one that also holds the maintenance counters such as the shutter count.[^fw1]
- Their ids moved with them, from the main range (OM-5 1465 to 1476, 1690, 1691) to the 3000 range (3036 to 3046).[^fw2]
- So on the OM-5 II these values live apart from the other settings. Whether a menu reset clears them is not
  traced.[^inf2]

### How a store reaches flash

The store set-up builds the same six stores as the OM-5, in the same order.[^fw1]

1. A store object keeps one RAM bank, the registry and a cached live image.
2. A flash table pairs each RAM bank with its flash banks. The user store has two 256 KB flash banks in window A, and
   the second store has two 64 KB banks. The pairs are the same on all three bodies.[^fw1]
4. As on the OM-5, the window-A pair is slot 27 of a ring of 27 more 512 KB slots higher in flash, with a slot
   header. The ring functions are exact twins of the OM-5's. The E-M5 III has no ring.[^fw1]

## Custom modes

The camera keeps the custom modes as nine sets of values, indexed by setting number. Set 0 is loaded under every custom
mode, and sets 1 to 8 are the saved custom sets.

Property `0x85d4` holds the custom modes as setting values indexed by id.[^fw1]

| body | index | array size |
|---|---|---:|
| E-M5 III | slot × 3300 + bank × 1650 + id | 29,880 = 9 × 3,320 |
| OM-5 | slot × 3786 + bank × 1893 + id | 34,200 = 9 × 3,800 |
| OM-5 II | slot × 4530 + bank × 2265 + id | 41,400 = 9 × 4,600 |

*Custom-mode array in each body. Only ids of the main range are kept.[^fw1]*

- **Each slot is allocated with room to spare.** The code steps by 2 × (main range size), but each slot holds a
  rounded-up 2 × 1,660, 1,900 or 2,300 values. The top of each slot is never indexed.[^fw2]
- **Slot 0 is loaded first.** When the selected slot changes, the camera reads the exposure mode (id 43) and scene
  setting (id 109) stored in the new slot, loads slot 0 into the working copy, applies those two, and then loads the
  new slot.[^fw1] So slot 0 acts as the base set under every custom slot.[^inf4]
- **Slots 1 to 8 are the "my state" sets.** The slot reset maps slot n to setting `3000 + n − 1`
  (`MODE_RESET_MY_STATE_n`) for n = 1 to 8, on the E-M5 III and the OM-5 II alike.[^fw1]
- The OM-5 II names ten such resets (3000 to 3009) but keeps nine slots. The slot reset stops at 8. Id 3008 appears
  as a constant in two other functions and 3009 in none.[^fw1] What they reset is not traced.
- The working copy `0x8b64` holds 2 banks of one value per id, and `0x8b54` one value per id.[^fw1]

## Factory values

The registry default of a property is often a placeholder. The per-id default table carries the real factory
value.[^fw2]

- For 1,269 of the OM-5 II's 2,763 setting ids with both kinds of default, the two differ. Where the setting has a
  choice list, the per-id default is a valid choice in 695 of those cases, and the registry default is the only valid
  one in 4.[^fw2]
- The reset loop walks every id of the main, 10000 and 15000 ranges. For each it writes the per-id default into two
  per-id RAM arrays, and for main-range ids into both banks of the working copy. The E-M5 III loop and the OM-5 II
  loop have the same shape.[^fw1]
- So a converter's factory state is the registry defaults overlaid with the per-id defaults, as the
  [OM-5 map](settings-map-om5.md#conversion-rules) assumed. The order is now read in the code.[^fw1]

## Property hash

Every property gets one hash slot, slot = property >> 4, with no probing. A second property on a taken slot logs an
error and overwrites it.[^fw1]

- The six registries of each body fill the hash without a collision. That is 1,286 slots on the E-M5 III, 1,423 on the
  OM-5 and 1,551 on the OM-5 II.[^fw2]
- **Free property ranges shrink.** On the E-M5 III, `0x1e30` to `0x1e7f` and `0xfe00` to `0xfe3f` are free. The OM-5
  and OM-5 II use `0x1e31` to `0x1e71` for High Res handheld, Live ND and subject detection. Only `0xfe00` to `0xfe3f`
  is free on all three bodies.[^fw2]
- The pixel-defect stores fd1 and fd2 use header-only registries. Their records carry no defaults.[^fw1]

## Conversion

The PC converter from the [OM-5 map](settings-map-om5.md#conversion-rules) works for the OM-5 II
unchanged. Each body's strides, layout id and registry come from its own extract.[^fw3]

- Default images of the E-M5 III and the OM-5 II round-trip byte for byte.[^fw3]
- Factory settings converted from the E-M5 III to the OM-5 II differ from the OM-5 II's own in 59 properties. The other
  way it is 50. Each of these is a property whose factory value differs between the bodies.[^fw3]
- Values that left the user store (language, world time) are dropped by the converter. They would need a second pass
  over store `0x4a`.[^inf3]

## Open questions

- What setting resets 9 and 10 clear, and whether a menu reset clears the values in store `0x4a`.
- What the 40 trailing names (`MODE_EDIT_*`) are keyed by.
- The OM-1 program is not mapped here. The E-M5 III page lists where its id table sits
  ([settings and menus](../firmware/settings-and-menus.md#address-reference)).
- Nothing was tried on a camera.

## Further reading

- [Settings map E-M5 III ↔ OM-5](settings-map-om5.md) explains setting numbers and how a settings image converts.
- [Settings and menus](../firmware/settings-and-menus.md) covers setting numbers and stored values in general.

## Address reference

OM-5 II 1.1 block0 addresses (base `0x60021020`) unless a body is named.

| what | OM-5 II 1.1 |
|---|---|
| setting id → `{u16 prop, u16 sub}`, main table | `0x605193e8` |
| range tables 3000, 4500, 4000, 10000, 15000 | `0x6051b74c`, `0x6051b808`, `0x6051b834`, `0x6051b862`, `0x6051b97a` |
| id lookup (compare limits 2264, 3046, 4022, 4521, 10069, 15457) | `0x602f4d8c` |
| lookup cache, main range | `0xa26391bc` |
| per-id defaults (main, 10000, 15000) | `0x604db258`, `0x604dd5bc`, `0x604dd6d4` |
| per-id default getter | `0x602e1554` |
| option-value records (`cmp 1589` at `0x602e1ed2`) | `0x6050dad4` |
| `MODE_*` key names, block 2 | `0x445803f0` |

*Setting tables and lookups.[^fw1]*

| what | OM-5 II 1.1 |
|---|---|
| store set-up | `0x6005ec23` |
| user store object pointer | `0xa26c435c` |
| user registry (layout `0x17`), live image, RAM bank | `0x600a0668`, `0x6242cd80`, `0xa2a25580` |
| store `0x4a` registry, live image, RAM bank | `0x6009b708`, `0x6241cd80`, `0xa2aa5580` |
| other registries: adjust (17), small, fd1, fd2 | `0x60099b0c`, `0x6007e598`, `0x600d2908`, `0x600d2938` |
| flash table `{size, RAM bank, flash}` | `0x6002f354` (user store `0x40240000`, `0x40280000`; store `0x4a` `0x402c0000`, `0x402e0000`) |
| store classifier | `0x6005b868` |
| property setter | `0x6005fb5a` |
| layout id check, check word, counter | `0x6005d8b5`, `0x6005c6b0`, `0x6005d93c` |

*Stores and flash.[^fw1]*

| what | OM-5 II 1.1 | E-M5 III 1.7 |
|---|---|---|
| slot → working copy, working copy → slot | `0x602f504f`, `0x602f508b` | `0x602e6ded` (copy) |
| one custom value, working-copy read, write | `0x602f50c7`, `0x602f50f8`, `0x602f5121` | |
| mode-dial slot switch (reads ids 43, 109) | `0x602daa6d` | |
| slot reset (slot n → id 3000 + n − 1) | `0x602db235` | `0x602cd2e6` |
| factory reset loop | `0x602db57f` | `0x602cd3b0` |
| property hash fill | | `0x6005bbe0` (hash `0xa262585c`) |

*Custom modes, reset and the property hash.[^fw1]*

## Sources and dates

The small numbers in the text point here. Each note says how a fact is known and when.

[^fw1]: Read in the firmware, 2026-11-30. OM-5 II 1.1, OM-5 1.2 and E-M5 III 1.7 block0, disassembled. OM-5 II
    function twins from the function match of 2026-11-05.
[^fw2]: Read in the firmware and counted with our extract and compare scripts, 2026-11-30.
[^fw3]: Read in the firmware and tested with our converter on a PC, 2026-11-30.
[^inf1]: Inferred from the five name collisions, 2026-11-30.
[^inf2]: Inferred from the store move, not traced, 2026-11-30.
[^inf3]: Inferred from the converter rules, 2026-11-30.
[^inf4]: Inferred from the load order, 2026-11-30.

## History

- 2026-11-30: first version. It also corrects three earlier readings. The OM-5 names past id 1892 are the 3000-range
  names, not unplaced extras. The OM-5 II Connection Security setting is the one named `MODE_WIFI_AP_SECURITY`. The
  2026-11-23 OM-5 map counts came from an earlier pass of the compare script.

