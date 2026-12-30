# Color and Monochrome Profiles

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

Color Profile Control lets you set the saturation of 12 hue sectors. With Monochrome Profile Control you can
choose the filter, grain and shading. You can save several looks and switch between them.

On the PEN-F you reach the two modes with the creative dial. Each mode has three slots.
The E-P7 uses a profile control switch and has four slots per mode.[^fix3]

The E-M5 III lists Color Creator in Picture Mode, but neither profile mode. Yet its
[firmware 1.7](#back-end-on-the-e-m5-iii-17) has six slots of its own, three colour and three monochrome,
and can apply the profile settings when processing a photo.[^fw2]

In our [on-camera experiment](#on-camera-editor) we added the missing entries to Picture Mode and built an
editor around a colour wheel.[^pol1] We could then see the changes in live view and in the photos.[^cam1][^cam2]

## Summary

- The E-M5 III 1.7 already has the settings, the code that loads each mode and the processing for both profiles, and it
  numbers the two modes the same way the E-P7 does (11 and 12).[^fw2]
- The stock camera had three gaps. There was no way to select the modes, no editor screen, and the E-M5 III's own
  colour-wheel drawing routines are stubs that only print "not supported".[^fw2][^fix1]
- In our editor builds one profile of each kind can be picked in the Picture Mode list. An on-camera editor with a
  colour wheel and a side bar changes them. Edits to the 12 saturation values, the mono filter and level, and the
  Olympus tone curve show in live view and in photos.[^cam1][^cam2] The controls for hue and lightness work too, but
  we still need to check what they do to a picture.[^cam3]
- The wheel drawing routines come from the E-M1 III, where we found no stock screen that reaches them.[^fw9] The wheel
  pictures come from the PEN-F.[^cam1]
- We also tried a [Free curve](#on-camera-editor) with five movable points. The editor worked in the om-emu emulator
  and on the camera, but the first version made no difference to live view and possibly none to photos.[^emu1][^cam4]

*Other cameras: Also on the OM-3, E-P7 and PEN-F. Not on most other cameras. [All cameras](../bodies/cameras.md#screen-and-drawing).*

## Names and picture-mode ids

The PEN-F names both profiles differently inside its firmware, and those internal names are what lead to the matching
code on the E-M5 III.

- The PEN-F 3.1 firmware uses the same container format as the E-M5 III. Its header starts `OE 12 20` and it has
  4 blocks. It also has the same MN103 CPU. Its block0 base is listed in [Address reference](#address-reference). It has no LZ4 compression.[^fw1]
- Color Profile Control is called **ColorCreator2** internally. It has 12 hue sliders,
  `chColorCreator2Saturation[0..11]`.[^fw1]
- Monochrome Profile is called **MonochromeCreator** internally, with `ucMonochromeCreatorLevel/Granular` and
  `chMonochromeCreatorShading`.[^fw1]
- The picture-mode ids are the same on the E-M5 III and the E-P7.[^fw2]
    - 9 Color Creator
    - **11 Color Profile** (`COLOR_CREATOR_2`)
    - **12 Monochrome Profile** (`MONOCHROME_CREATOR`)

## Back end on the E-M5 III 1.7

For Color Profile the E-M5 III stores three sets of 12 saturation values. A shot needs just one set.
The [settings registry](../firmware/settings-and-menus.md#from-setting-ids-to-properties) has separate entries
for the 36 saved values (property 63226) and the 12 in use (63210).[^fw2]

| setting ids | property | meaning |
|---|---|---|
| 904 | 63153 | colour profile number |
| 911–922 | 63210[0..11] | effective 12-sector saturation |
| 923–958 | 63226[0..35] | **3 slots × 12** |
| 969 | 63281 | mono profile number |
| 970–1002 | mono per-slot properties | |

*Profile settings and their properties in the E-M5 III 1.7 saved-settings registry.[^fw2]*

For the settings we matched on the E-P7, the ids were four higher.[^fw2] That offset tells us where to look
for corresponding settings. It doesn't establish the layout of the whole E-P7 registry or how many slots
its menus offer.[^fix3]

Names such as mode+24952 and params+5538 are byte offsets, in decimal, into two records the firmware fills for each shot.
Still develop lists most of these fields in hexadecimal, under [the mode record](../firmware/still-develop.md#where-the-fields-come-from)
and [the parameter block](../firmware/still-develop.md#the-parameter-block).

- **Mode loader.** Mode 11 loads 63153 and mode 12 loads 63281. Property 63210 goes to mode+24952. The mono
  properties 63401, 63337 and 63433 go to mode+24978 to mode+24980. This is the same logic as on the E-P7.[^fw2]
- **Develop.** For mode 11 and 12, the stills develop step copies these values to params+5538 to params+5552. Live
  view does the same.[^fw2]
- **Colour builder.** For mode 11, the image signal processor (ISP) colour builder calls a helper with request+1816
  and the COLOR table. This is the same selector shape as the PEN-F hue, saturation and lightness (HSL) hook in
  Caduceus, a mod project for the E-P7 and other bodies. The mono path is separate.[^fw2]
- **Playback.** Playback RAW develop reads the slot array 63226.[^fw2]
- **Strings.** The GUI strings "Color Profile 1-3" and "Monochrome Profile 1-3" are in block1.[^fw2]

Beyond the menu strings, we could follow the settings all the way to the code that
processes the image.[^fix2]

### Stock gaps

How do the 12 values from the chosen slot (63226[p]) get into 63210? On the E-P7 the editor copies them.
We found no such copy on the E-M5 III shooting path.[^inf1] Our colour editor writes each
change to both the slot and 63210.[^fw8]

We found three gaps in the stock E-M5 III interface.[^fw2]

1. There is no way to select mode 11 or 12, in the picture-mode list or on the dial.
2. There is no profile editor screen.
3. The wheel renderers for Color Profile (CC2) and Monochrome Profile (MONO) are stubs that print
   "not supported". The E-M1 III has real renderers. The OM-5 has none.[^fix1]

## Back-end test

We designed a test that would bypass the missing controls and supply test values for each shot while it was armed.
We built it but never ran it on the camera. By then we could try both modes in the
[editor](#on-camera-editor).[^inf2]

- A hook at the mode loader replaces 11 bytes with a call to a stub. The stub's body is in firmware
  [section 4](../firmware/boot-and-sections.md#section-4-spare-space).[^inf2]
- When armed from the card, it forces picture mode 11 with test saturations, or mode 12 for the mono test.[^inf2]
- It changes only the per-shot mode record. Nothing is saved.[^inf2]
- It used our E-M5 III 1.7 test firmware.[^inf2]
- The saved-settings registry defaults for 63210 are 0 ×12. 0 is neutral, and the values are likely signed ±5.[^inf2]

## On-camera editor

In our E-M5 III 1.7 test firmware you pick Color Profile 1 or Monochrome Profile 1 in Picture Mode and open its editor
there.[^cam1][^cam2] We don't share test builds.

The PEN-F puts its profile controls in a bar across the top of the screen. For our editor we took
a design cue from the OM-3 and OM-5 II and put a side bar down the left. That way the dials keep the roles
they have everywhere else in the camera, and the bar sits better with the E-M5 III's own menus.

- **Selectable modes.** Color Profile 1 and Monochrome Profile 1 are entries in the Picture Mode carousel, and the
  choice survives power-off.[^cam1] The other two slots of each kind can't be added the same way, because the camera
  keeps the slot number in a separate setting.[^fw6] The method follows the Caduceus OM-5 II port, which
  restored the hidden profiles on that body.[^ext1]
- **Wheels.** The E-M5 III's own wheel drawing routines for these modes are stubs, and the OM-5 has none. The E-M1 III
  1.6 has complete ones, though we found no stock screen that reaches them.[^fw9] We relocated them, plus the wheel
  pictures they draw from. The E-M1 III doesn't ship those pictures. They come from the PEN-F.[^cam1]
- **Why the wheel was first invisible.** The wheels drew correctly into memory, but the [screen layer](../hardware/osd-drawing.md#the-three-gui-layers) stayed off. The
  stock background routine stops early for these two wheel kinds, which no stock E-M5 III screen uses, and skips the
  display setup. Letting it continue fixed it. A shell dump of the drawing buffers was the check that the renderers
  worked.[^cam1]
- **Edits reach photos and live view.** Colour edits (12 hue sectors) and mono edits (filter, level) are applied to
  photos and to live view. Live view reads some values through its own pointers, so we had to
  check the two paths separately.[^cam2]
    - The mono editor must also write the plain monochrome filter and level settings the shooting path reads.
    - Live view only takes the 12 sector values when its parameter message is flagged for them.
- **Labels, reset, panel.** The editor reuses the Color Creator panel. Its labels are pictures, not text, so new
  labels ("Filter", "Level") are new pictures. Hold-OK resets to the stored defaults. The coloured box follows the
  filter.[^cam2]
- **Super Control Panel.** Sharpness and contrast per profile slot work from the Super Control Panel.[^cam2]
- **Side-bar editor.** UP and DOWN move between rows. Values show as stock ± digits, and slider rows get the
  stock bottom slider. Holding OK resets the selected row.[^cam2] The rows are these.
    - the wheel (Color / Vivid, or Filter / Level)
    - Sharpness
    - Contrast
    - Highlight & Shadow (front dial highlight, rear dial shadow)
    - Midtone
    - on Mono also Shading, Film Grain and Mono Color, which all showed up in our photos[^cam2]
- **Per-profile tone curve, PEN-F style.** In Color and Mono Profile, the Highlight & Shadow and Midtone settings edit
  the profile's own curve. They can be set from the side bar, the Super Control Panel tile or the stock curve screen.
  Live view and photos follow the profile's curve. Other picture modes keep the shared curve. The curve rows show the
  stock curve screen's grid, with the live histogram behind it when the live-view histogram display is on. Playback
  RAW edit still uses the shared curve for profile shots.[^cam2]
- **Per-colour hue, saturation and lightness (HSL).** Color Profile gets one HSL row. It is a compact strip of the 12
  colour sectors inside the stock Reset bar. INFO switches between Saturation, Hue and Lightness, and the dials change
  the selected colour. The row and its controls work on the camera.[^cam3] Hue and lightness are applied by hooking the
  step that builds the profile's colour table, the same place the stock saturation values go in. We still need to check
  what they do to a photo and to live view.
- **Free tone curve.** Each profile can switch its tone curve from the Olympus controls (Highlight,
  Shadow, Midtone) to a Free curve. The Free curve has five movable points from black to white and is stored with the
  camera's settings, one set of points for Color and one for Mono.[^fw7] The editor works in om-emu and on the camera.[^emu1][^cam4]
  The first version made no difference to live view and possibly none to photos.[^cam4] The photo develop step only builds a curve when an
  Olympus tone value is non-zero, and in Free they are usually all zero.[^fw1] We built a change to apply the Free curve
  directly in that case.[^fw5] For live view, we found the table the camera rebuilds when we adjust the Olympus
  controls.[^cam5] A Free curve could probably go there too.[^inf1] We still need to check whether the photo and live preview follow
  all five points. Inspiration: androidfanman.
- **Saved settings.** The wheel saturations, filter, level, sharpness, contrast and Olympus tone values are saved by
  profile slot, so a card loader like the one in Caduceus could fill the same settings.[^fw7][^inf1]
  From reading our builds, hue and lightness are kept in memory only until power-off, and every Color Profile slot shares
  them.[^fw7]
- **Credit.** The idea of bringing these profiles and looks to bodies that lack them comes from the Caduceus E-P7,
  OM-3 and OM-5 II projects. The wheel code is Olympus's own, from the E-M1 III, and the artwork is from the PEN-F.
  Since then, xulfr's Caduceus for the OM-5 II has moved to OMKit, with an on-camera editor called Studio.[^ext2]

<p class="shot">
<a href="../images/profile-editor-animation.webp"><img src="../images/profile-editor-animation.webp" alt="The Color Profile editor in use" width="480"></a>
</p>

*The Color Profile editor. A colour is picked on the wheel, its hue and lightness change, then the free tone curve is bent into an S. Emulator screenshot.*

<p class="shots">
<a href="../images/profile-editor-hsl.webp"><img src="../images/profile-editor-hsl.webp" alt="Hue, saturation and lightness sliders" width="360"></a>
<a href="../images/profile-editor-free-curve.webp"><img src="../images/profile-editor-free-curve.webp" alt="A free tone curve with five points" width="360"></a>
</p>

*Left, the colour row with the hue, saturation and lightness sliders along the bottom. Right, a free tone curve made from five points. Emulator screenshots.*

> [!WARNING]
> A picture widget holds at most 8 picture states. On our camera, asking for a ninth state read a wild pointer and reset the camera.[^cam2][^fw3]

See [picture widgets in Menus and screens](../reference/gotchas.md#menus-and-screens).

## Colour looks on the E-M5 III

The E-M5 III has the colour profile back end, and our test builds add the UI.[^cam2] Colour looks of the kind the
Caduceus E-P7 project builds need the profile slots and the colour wheel. Per-sector saturation, the hue and lightness
hook site and the settings exist here.[^fw1]

E-P7 addresses don't carry over. The signature match is 36%, and the SD loader was not matched. So each site has to be
found again on the E-M5 III.[^fw1]

Our original plan put card-loaded looks between slot selection and the editor, with a back-end test first
and extras last.[^inf1] In practice we could select and edit a profile of each kind on the camera without loading a
look from the card.[^cam1][^cam2] Loading a set of colours from a file was a separate proposal.[^inf1]

## On the E-M5 II and E-M5 (Mark I)

The older bodies split: one has a close donor, the other has nothing to build on.

- **E-M5 II 4.1.** The `ColorCreator2` / `MonochromeCreator` back end that the E-M5 III kept is absent.[^fw4] The
  PEN-F has the whole feature. Its firmware and the E-M5 II's share 98% of register constants and 971 source files. So a PEN-F to E-M5 II port is the natural route there, as the OM-5 is for the
  E-M5 III.[^inf3]
- **E-M5 (Mark I) 2.3.** No back end and no close donor.[^fw4][^inf3]

See also: [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Open questions

- The picture-mode setter and validator range.[^inf1]
- The option lists.[^inf1]
- The EXIF tag for modes 11 and 12.[^inf1]

## Further reading

- [Settings and menus](../firmware/settings-and-menus.md) explains how saved settings and menu rows work.
- [Drawing on the GUI layers](../hardware/osd-drawing.md) covers how the editor's own graphics are drawn.

## Address reference

E-M5 III 1.7 block0 addresses (base `0x60021020`) unless a body is named.

| item | address |
|---|---|
| saved-settings registry, profile block | `0x600bcdc4` to `0x600bceb4` |
| registry defaults for 63210 | `0x600bcde4` |
| mode loader | `0x602bccd3` |
| stills develop copy | `0x6040289b` |
| live view copy | `0x60343414` |
| ISP colour builder, mode 11 | `0x603d087c` |
| colour builder helper | `0x603d0623` |
| COLOR table | `0x605229cc` |
| mono path | `0x60373551` |
| playback RAW develop, slot array read | `0x612b308d` |
| CC2 wheel renderer stub | `0x60c26bdb` |
| MONO wheel renderer stub | `0x60c26beb` |
| Caduceus PEN-F HSL hook (E-P7) | `0x603b02d9` |
| PEN-F 3.1 block0 base | `0x60021020` |

*Profile back end.*

| item | address |
|---|---|
| back-end test hook at the mode loader (11 bytes) | `0x602bce58` |
| back-end test stub | `0x600d00e0` |
| back-end test body (section 4) | `0x6079f000` |
| hue and lightness hook (colour table step) | `0x603d0894` |
| photo develop tone check | `0x6036f16e` |

*Back-end test and editor hook sites.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware.
[^fw2]: Read in the firmware, traced 2026-11-07.
[^fw3]: Read in the firmware, 2026-11-20.
[^fw4]: Read in the E-M5 II 4.1 and E-M5 (Mark I) 2.3 firmware, 2026-11-21.
[^fw5]: Read in the revised photo processing code, 2026-11-22. Its effect on photos is unconfirmed.
[^fw6]: Read in the firmware and checked in the om-emu emulator, 2026-11-19.
[^fw7]: Read in the firmware and our test builds, 2026-11-20 to 2026-11-22. We have not checked it by switching the camera off.
[^fw8]: Read in our test builds and checked in the om-emu emulator, 2026-11-19.
[^fw9]: Read in the E-M1 III 1.6 firmware and checked in the om-emu emulator, 2026-11-19 to 2026-11-20.
[^cam1]: Seen on our E-M5 III using test firmware, 2026-11-19. Our test firmware is based on the stock 1.7 software.
[^cam2]: Seen on our E-M5 III using test firmware, 2026-11-20. Our test firmware is based on the stock 1.7 software.
[^cam3]: Seen on our E-M5 III using test firmware, 2026-11-21 to 2026-11-22. Our test firmware is based on the stock 1.7 software.
[^cam5]: Seen on our E-M5 III using test firmware based on stock 1.7, 2026-11-23.
[^cam4]: Seen on our E-M5 III using test firmware, 2026-11-22. Our test firmware is based on the stock 1.7 software.
[^emu1]: Seen in the om-emu emulator, 2026-11-22.
[^ext1]: Reported by the Caduceus OM-5 II project, read 2026-11-19. Not our camera.
[^ext2]: Described by the project for [v0.3.0-alpha1](https://github.com/xulfr/caduceus-om5/releases/tag/v0.3.0-alpha1), its December 2026 release for the OM-5 II. This account comes from the project.
[^inf1]: Inferred. Not traced or tested.
[^inf2]: Inferred from the test design, 2026-11-08. The test was built but not run.
[^inf3]: Inferred, 2026-11-21.
[^pol1]: Status as of 2026-11-20.
[^fix1]: Corrected 2026-11-19. The OM-5 has no real renderers.
[^fix2]: Traced 2026-11-07. An earlier note said "strings only, not traced".
[^fix3]: Corrected 2026-12-21 using the official English instruction manuals. See the [PEN-F manual, pp. 39–40](https://download.omsystem.com/pages/inst/penf/manual_penf_ENU.pdf#page=39) and the E-P7 manual for [Mono1–4, p. 46](https://download.omsystem.com/pages/inst/ep7/manual_ep7_ENU.pdf#page=46) and [Color1–4, p. 51](https://download.omsystem.com/pages/inst/ep7/manual_ep7_ENU.pdf#page=51).

## History

- 2026-10-19: a note said the profile modes were "strings only, not traced". Tracing on 2026-11-07 showed the back
  end is wired.
- 2026-11-19: real wheel renderers were first placed in the OM-5 too. Only the E-M1 III has them.
- 2026-11-20: the back-end test was dropped before it ran, because the on-camera editor made it unnecessary.
- 2026-12-21: clarified what the live-view trace showed. We found the table for the Olympus controls on
  2026-11-23. That leaves the five-point preview unconfirmed.[^cam5]
- 2026-12-21: we previously gave the PEN-F and E-P7 the same front dial and three slots per mode.
  The E-P7 uses a profile control switch and has four slots per mode.[^fix3]
- 2026-12-23: we previously said all three slots of each kind could be picked in our editor builds, and that hue and
  lightness worked in full. The camera runs showed one profile of each kind, and only the controls for hue and
  lightness.[^cam1][^cam3]
- 2026-12-29: we said the PEN-F and E-M5 II have the same chip. Shared register constants can't show that. The Caduceus
  OM-5 II result was also marked as seen on our camera. It is the project's own report.

