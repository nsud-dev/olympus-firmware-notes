# Screen pictures and colour tables

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

Everything the E-M5 III shows on its screens, and much of how its photos look, comes from a handful of tables in the
firmware. Icons come from one numbered picture table, the picture mode editors are drawn by a small vector graphics processor
with the help of stored artwork, and tone and colour come from lookup tables that the camera rebuilds when you change a setting.

These tables are where a mod would start to add a picture mode, a new editor screen or a custom tone curve. Every key press and dial turn also passes through one firmware function, which a mod can hook to filter keys. Addresses are E-M5 III 1.7 block0 addresses unless another body is named. The live-view
tone table was also watched on our E-M5 III using test firmware while the tone settings were changed.

## Summary

- GUI pictures are looked up by number through one table. Each has a 24-byte header and a run-length stream in a
  16-colour or a 12-bit format.[^fw1]
- Color Creator and Art Filter selection are drawn by the c3d task on the camera's
  [vector graphics processor](../hardware/c3d-gpu.md). It combines artwork from texture sheets in block 2 with shapes it
  works out itself. A kind table maps each screen kind to a drawing type.[^fw2]
- The photo develop step and live view each read their tone curve through a pointer. The pointer names a ROM straight
  line while Highlight, Shadow and Midtone are 0, and a rebuilt RAM table otherwise.[^fw3][^cam1]
- Picture mode colour settings act on 12 sectors around the colour wheel. One builder turns a fixed table of those
  sectors and the current settings into hue, saturation and lightness records. The sector table is identical on five
  bodies.[^fw4]
- Every key press, release and dial step passes one function, the app-event post function, so a mod that hooks its entry
  sees every input. The entry can take a 5-byte jump without splitting an instruction.[^fw5][^inf1]

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7 and 7 other cameras. Mostly the same on the E-P5. The E-P5 has no Color Creator, Midtone strings or live-view tone table. [All cameras](../bodies/cameras.md).*

## Picture table

The camera does not draw its icons from fonts or shapes. It keeps several thousand small pictures in the firmware,
each looked up by number, in a 16-colour format for simple icons or a 12-bit format for detailed ones such as mode
dials and lens symbols. The 12 bits hold both a colour number and a run length.

The GUI keeps its pictures in one numbered table. A fixed word holds the table base, and the lookup function adds four
times the picture number to it to reach the picture's header pointer.[^fw1]

| part | size | contents |
|---|---|---|
| header | 24 B | kind, width, height, depth, stream size, stream pointer and format |
| stream header | 4 B | precedes the pixel stream |
| stream, format `0x0a` | varies | one byte per run, colour index 0 to 15 and run length |
| stream, format `0x0b` | varies | 12-bit tokens, five per 64-bit word |

*Layout of one GUI picture.[^fw1]*

The formats and the draw calls are on [Drawing on the GUI layers](../hardware/osd-drawing.md#pictures).

## Editor screens

The picture mode editors are not drawn like the rest of the GUI. Color Creator and Art Filter selection use the
camera's vector graphics processor. The coloured wheel in Color Creator is a stored picture from a texture sheet. The
arc is a shape drawn as a path, and the cursor is a small picture placed along it. The sheets and a small kind table also
show the history of the line. The PEN-F has two editors that the later bodies dropped.

### Texture sheets

A c3d drawing type loads its sheets when a screen starts that type. Each type has a list of {atlas, width, height} entries and
a list of byte sizes. The pixels are fetched by the resource reader from block 2, resource category `0x8006`, with the
atlas number as the entry. The pixel order is the GPU's own, not a linear raster, so sheets are only ever copied as
bytes.[^fw2]

| body | sheets in the group | sizes |
|---|---|---|
| E-M5 III 1.7 | 3 | 512 × 512, 1024 × 1024, 1024 × 512 |
| OM-5 1.2 | 3, identical to the E-M5 III | as E-M5 III |
| E-M1 III 1.6 | 1 | 512 × 512 |
| PEN-F 3.1 | 7 | from 64 × 512 to 1024 × 512 |

*Editor texture sheets per body.[^fw2]*

The E-M1 III has the renderers of the PEN-F's newer editors but ships only its first sheet. The E-M5 III's first sheet
has a different layout from the PEN-F's, with its own 23 rectangles.[^fw2]

### Kind table

A screen starts a drawing type through the background-control API (`OlyApiBackGroundCtrl`), which posts it to the c3d
task. The kind setter picks the type from a per-body kind table.[^fw2]

| kind | drawing type | E-M5 III | E-M1 III | OM-5 | PEN-F |
|---|---|---|---|---|---|
| -8 | Color Creator | yes | yes | yes | yes |
| -12, -11, -10 | part colour | yes | yes | yes | yes |
| -20 | Color Profile editor | no | no | no | yes |
| -23 | Monochrome Profile editor | no | no | no | yes |
| -22 | shading | yes | yes | yes | yes |
| -21 | art filter | yes | yes | yes | yes |

*Editor kinds and drawing types per body. "Yes" means the kind table has a row for it.[^fw2]*

A row doesn't mean the screen draws. The E-M5 III's shading renderer is empty, and the OM-5's drawing code refuses that
type. [Draw kinds by camera](../hardware/c3d-gpu.md#other-cameras) lists what each one draws.

### Color Creator screen

Screens are built by id through a 512-slot hash table with linear probing. 298 slots are used. Color Creator is screen
`0x6081`. Its constructor builds the screen object and its children from a RAM list and a run of ROM descriptors. The
screen's statechart starts drawing type 0 through the kind setter. One API handler then builds the parameter block for
the c3d task by drawing type, reading the picture mode colour properties.[^fw2][^emu1]

This screen is the natural template for a new editor screen. A new editor needs a screen id, a kind table row, a
renderer for its drawing type and its sheets.[^inf2]

## Tone curves

Highlight, Shadow and Midtone each take a value from -7 to +7. The camera turns the three into a tone curve, stored as
a table of 256 steps that each map an 8-bit input level to a 10-bit output level. When all three are 0 it builds
nothing and points at a straight line kept in the firmware. As soon as one changes, it builds a new table and points at
that instead. Live view and the saved photo each have their own copy.

### Photo develop

The develop step keeps a pointer and an inline table in the develop object. When Highlight, Shadow and Midtone are all
0 the pointer names a straight-line table in ROM. Otherwise the step builds the Highlight and Shadow curve as a spline at
fixed knots, adds the Midtone curve and points at the inline table. A check on the develop job decides whether the
builder runs at all.[^fw3]

The tone table then goes to the image engine's LUT RAM with the gamma tables.[^fw3]

| LUT RAM offset | table | record B offset of its pointer |
|---|---|---|
| `+0x0000` | one gamma table, when red, green and blue share it | +2596 |
| `+0x0400`, `+0x0800`, `+0x0c00` | red, green and blue gamma tables | +2596, +2600, +2604 |
| `+0x1000` | tone table | +2608 |

*LUT RAM layout of the photo develop step.[^fw3]*

Each table has 256 entries of 16 bits, with 8-bit input and 10-bit output.[^fw3]

### Live view

Live view has its own develop object with the same layout. Its tone pointer sits at object +2608 and its table at
object +2612. On our E-M5 III using test firmware, the table was rebuilt on every change of Highlight, Shadow or
Midtone, and the pointer moved back to the ROM straight line when all three returned to 0. The stale RAM table stays in
place.[^cam1]

| change | entry | value |
|---|---|---|
| none | 64, 128, 192 | 256, 512, 768 |
| Shadow +7 | 64 | 355 |
| Midtone +7 | 128 | 750 |
| Highlight +7 | 192 | 888 |

*Live-view tone table entries at three settings.[^cam1]*

Live view reads the three values through a 36-entry pointer table of 12 bytes each. One small stub per value returns it
for the live-view record. They are the only values live view takes, so live view cannot show black or white point moves
that the photo applies.[^fw3][^cam1]

## Colour sectors

Picture mode colour settings act on 12 sectors around the colour wheel. A fixed table gives each sector its centre and
width, and a small builder combines it with the current settings. The table is the same on the [five bodies we
checked](#other-bodies), the PEN-F to the OM-5 II. So a colour profile made for one of them should aim at the same
sectors on the others.[^inf5]

### Sector table and builder

The sector table has 12 records of 28 bytes. Each record gives a sector's centre angle and width, plus fixed shaping
values. The centre angles fall steadily with the index, so the sector order is the same on every body that carries the
table: yellow, orange, orange-red, red, magenta, violet, blue, blue-cyan, cyan, green-cyan, green and yellow-green.[^fw4]

The builder has a single caller. It writes 12 records of 24 bytes into the develop
output, followed by one control word. Its loop runs over two halves of six, so record r reads saturation index i = 2 × (r mod 6) + r ÷ 6.[^fw4]

| record offset | field | stock value |
|---|---|---|
| +0, +2 | centre angle, width | from the sector table |
| +18 | hue shift | 0 |
| +20 | saturation change | from the curve table, scaled by the sector's setting |
| +22 | lightness shift | 0 |

*Builder output record, the fields a colour mod changes.[^fw4]*

The stock firmware never sets hue or lightness. They are left at 0, so one hook after the builder can set them for
photos. The table and the builder exist once in the firmware, and saturation changes reach live view, so live view most
likely passes the same builder.[^fw4][^inf3]

### Colour matrix

The image parameter block of each photo holds a 3 × 3 colour matrix of nine 16-bit values. The same block carries the
12 Color Profile saturation values, one per sector.[^fw3]

### Other bodies

The 336-byte sector table is byte-identical on the E-M5 III 1.7, PEN-F 3.1, OM-5 1.2, E-M1 III 1.6 and OM-5 II 1.1.
Only its address differs.[^fw4]

## Key filter

Every key press, key release and dial step passes through one firmware function on its way to the menus and the
shooting screens. A mod that hooks the start of that function sees every input and can keep some for itself. That is
how our Doom port shares the buttons with the camera.

### App-event post function

Every key press, key release and dial step reaches the GUI through the app-event post function. It posts the event to
the app-event queue. Its first block drops two event codes while a state byte holds 119, after a check call.[^fw5][^emu2]

| entry byte | instruction | length |
|---|---|---|
| +0 | register move | 1 B |
| +1 | register move | 2 B |
| +3 | byte load from a fixed address | 6 B |
| +9 | register move | 2 B |
| +11 | compare with 119 | 2 B |

*The first five instructions of the app-event post function.[^fw5]*

The function is called directly from 65 places.[^fw5]

### Hook

A 5-byte jump at the entry covers the first three instructions, 9 bytes in all. None of them is relative to the program
counter, so they can be replayed in a trampoline unchanged. The 5 jump bytes sit inside one 16-byte line, so the jump
is written in one cache-line update. The hook would see the event code and its argument registers before any filtering.[^fw5][^inf1]

Our Doom port filters keys this way on our E-M5 III using test firmware. A hook at the stock entry has not been run on
the camera.[^cam2][^inf1]

## How OMKit uses these

OMKit, by necrostaz, is a mod framework for the OM-5 II. As of 6 December 2026, when we read its documentation, it reached
the screen through the same mechanisms as this page,
and its approach is worth knowing before you design your own.[^ext1]

- **Editors through Color Creator.** OMKit's own editors reuse the Color Creator path. It replaces the handler words of
  three picture-mode items, so that opening them leads to its code.[^ext1]
- **Drawing with the firmware's OpenVG.** A hook at the entry of the Color Creator renderer, on the second CPU, draws
  with the firmware's own OpenVG calls. OMKit has no general drawing service for its modules.[^ext1]
- **Icons by table entry.** New icons come from rewriting entries in the UI picture table. OMKit checks those entries
  again on every pass, because the camera can restore them.[^ext1]

The E-M5 III has the same picture table and the same Color Creator screen, so the approach carries over in principle.
We have not tried OMKit's method on the E-M5 III.[^inf4]

## Notes for mods

- Change the tone table through its pointer, not by rewriting the ROM straight line. The pointer swap is how the camera
  itself does it.
- A tone hook has to make the stock builder run. While Highlight, Shadow and Midtone are 0 it never builds a table.
- Hue and lightness are free. The stock builder leaves them at 0.
- Copy sheets and pictures as bytes. Their pixel order is the hardware's own.
- A key filter must return quickly and must not do file I/O. It runs in the caller's task for every input.

## Open questions

- Whether live view passes the 12-sector builder by the same path as photos. Only the saturation effect has been seen.
- The meaning of the state byte value 119 that drops two event codes.
- Whether a Free tone curve set through the photo hook also shows in live view.

## Further reading

- [Drawing on the GUI layers](../hardware/osd-drawing.md)
- [Drawing to the screen](../guides/drawing-to-the-screen.md)
- [Vector GPU](../hardware/c3d-gpu.md)
- [Color and Monochrome Profiles](../features/pen-f-profiles.md)
- [Buttons](../guides/button-press.md)

## Address reference

| item | address |
|---|---|
| picture table word, lookup | `0x61eb7628`, `0x60c934bb` |
| c3d sheet loader | `0x60c27449` |
| atlas list, sheet sizes | `0x60e56be4`, `0x60e55af4` |
| resource reader | `0x60167060` |
| kind table, kind setter | `0x61101974`, `0x60e1d57c` |
| background-control vtable, start handler | `0x60afc3b8`, `0x6083e6c6` |
| screen hash table, lookup | `0x60eb8690`, `0x60cb467a` |
| Color Creator statechart, constructor | `0x60ce38bd`, `0x60ce3838` |
| editor API handler | `0x607f384a` |
| photo tone LUT step | `0x603d0f5f` |
| photo develop tone check | `0x6036f16e` |
| gradation table picker | `0x603d0cf8` |
| ROM straight-line tone table | `0x60501fea` |
| LUT RAM writer, LUT RAM | `0x6036636b`, `0x9f00a400` |
| live-view tone pointer, table | `0x61c538f0`, `0x61c538f4` |
| live-view tone pointer table, binder | `0x604ea2e8`, `0x6033ac5c` |
| live-view tone stubs | `0x6033aea9`, `0x6033aeb5`, `0x6033aec1` |
| colour builder, caller | `0x603d0623`, `0x603d0894` |
| sector table | `0x605229cc` |
| saturation curve table | `0x60536150` |
| colour matrix, Color Profile saturation | image parameters `+0x1192`, `+0x15a2` |
| app-event post function, queue post | `0x60046008`, `0x602e39b9` |
| app-event queue id | `0x60040f24` |
| event drop state byte, check | `0xa25b897e`, `0x602e69f9` |

*E-M5 III 1.7 addresses. Kind tables of other bodies: E-M1 III `0x612afc88`, OM-5 `0x61315ff8`, PEN-F `0x60fb0c2c`.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the E-M5 III 1.7 firmware, 2026-11-25. See [Drawing on the GUI layers](../hardware/osd-drawing.md).
[^fw2]: Read in the E-M5 III 1.7, OM-5 1.2, E-M1 III 1.6 and PEN-F 3.1 firmware, 2026-11-19 and 2026-11-21. See [Vector GPU](../hardware/c3d-gpu.md).
[^fw3]: Read in the E-M5 III 1.7 firmware, 2026-11-22 to 2026-11-30.
[^fw4]: Read in the E-M5 III 1.7 firmware and checked against four other bodies, 2026-11-19 and 2026-11-21.
[^fw5]: Read in the E-M5 III 1.7 firmware, 2026-12-06.
[^cam1]: Seen on our E-M5 III using test firmware, 2026-11-23. Shadow, Midtone and Highlight were set to 0 and +7 in live view while a card mod read memory. Our test firmware is based on the stock 1.7 software.
[^cam2]: Seen on our E-M5 III using XF2 test firmware, 2026-12-04.
[^emu1]: Seen in om-emu, 2026-11-19.
[^ext1]: From OMKit's public documentation (SDK, architecture and OM-5 II platform notes), read 2026-12-06. Credit: necrostaz.
[^emu2]: Seen in om-emu, 2026-12-04. Key presses, releases and dial steps were traced through the post function.
[^inf1]: Inferred from the instruction layout, 2026-12-06. Not yet run on a camera.
[^inf2]: Inferred from the screen's construction, 2026-11-19.
[^inf3]: Inferred from the single builder and the camera result for saturation, 2026-11-21.
[^inf4]: Inferred from the matching picture table and Color Creator screen, 2026-12-07.
[^inf5]: Inferred from the identical sector table, 2026-12-29. Whether the same profile gives the same colours on different cameras is untested.

## History

- First written 2026-12-06 from the looks port notes. The live-view tone path was first thought to run on another core.
  The camera run of 2026-11-23 showed the table in main-CPU memory.
- 2026-12-07: added how OMKit uses the picture table and the Color Creator path.
- 2026-12-29: corrected. The page called the graphics processor a 3D unit and the 12-bit picture format 4,096-colour. The
  format holds a colour number and a run length. On the E-M5 III the processor draws paths and pictures
  through OpenVG. The page also read as if a kind table row meant a working screen, and as if every body had been
  checked for the sector table.

