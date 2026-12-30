# Sync IS with Panasonic lenses

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

With Olympus lenses, Olympus bodies can combine their in-body stabiliser with the lens's own, which is called Sync IS.
Panasonic lenses use Panasonic's own way of combining the two, Dual IS, which Olympus bodies don't speak, so on an
E-M5 III you get one stabiliser or the other. The E-M5 III checks for Sync IS only on compatible Olympus lenses.
Even if the body treated a Panasonic lens as compatible, the lens would still use a different protocol.[^fix3] Having the lens correct some directions of shake and the
body the rest might work.[^inf1] The study is done, and nothing has been built.[^pol1]

## Summary

- With an Olympus stabilised lens, the E-M5 III can run the lens's stabiliser and its own in-body stabiliser together.
  Olympus calls this Sync IS.[^fw1]
- With a stabilised Panasonic lens the camera uses one stabiliser or the other, never both.[^fw1]
- The body checks the lens family and protocol before it asks whether the lens can share the work. It skips
  this check for Panasonic lenses.[^fix3]
- The best bet is to split the work. The lens's optical stabiliser would correct the camera turning left and right and
  tilting up and down, and the body would correct rotation around the lens axis. The body can already give the lens the
  whole of both of those corrections.[^inf1][^fw4][^fix2]

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III, E-M1X, OM-3, OM-1 II, OM-1 and E-M1 II. Mostly the same on the E-PL7. [All cameras](../bodies/cameras.md).*

## Patch limits

It is the lens that tells the body whether it can do Sync IS. The body puts the question only to a lens whose ID selects
the Olympus private commands and whose protocol is new enough, and it stores the answer. A Panasonic lens has a
different ID, so this code never asks it.[^fix3]

Sync IS is called "copt" internally, short for cooperative. It is reported by the lens, so a body-only flag patch
won't work.[^fw1]

1. The body reads the Olympus function flags with `c1 02 00 00`.[^fw6]
2. It checks page 2 bit 3 and passes the result to local private function 41.[^fw6]
3. It stores the local result in the copt flag.[^fw6]

The [lens communication trace](../hardware/lens-communication.md#focus-aperture-zoom-and-is-drive)
shows the reply layout and the local callback.

Panasonic lenses speak Panasonic Dual IS, not copt. So there's nothing in the body to flip.[^fw1] Forcing the flag on would make the body try to cooperate with a lens that does not know how.

## Panasonic lens detection

The body spots a Panasonic lens by its lens ID.[^fw1]

- The test reads the lens ID, `L_ID[6]`, at offset `0x444` in `lens_info`.[^fw2]
- It checks that byte 0 is 2 or 3 and byte 1 is 0.[^fw1]
- An ID of {0,0} selects the Olympus private function set. An ID of {2 or 3,0} selects the Panasonic one.[^fw2]
- The Panasonic lens-stabiliser check reads bit 0 at offset `0x24d8` in `lens_info`. The status word the lens sends,
  `L_STAT_PANA`, is stored separately at `0x1bd6e`.[^fix3]
- Non-Panasonic lenses branch off to a separate path.[^fw1]

See also: [what the body knows about the lens](../hardware/lens-communication.md#what-the-body-knows-about-the-lens-lens_info).

The stabiliser side of the body and lens split is on [stabiliser](../hardware/stabiliser.md).

## How the body sets the split

The body computes two correction gains for the lens, on a scale from 0 to 128, where 128 is full gain.[^fix2]

1. The body passes the copt value to the stabiliser host, where `bc dbginfo` shows it as `copt_enable`.[^fw4]
2. The helper can calculate two shares from the stroke figures or use fixed values. The fixed-value branch checks
   copt and a 16-bit lens value of at least `0x1040`. That value may be a protocol or algorithm version.[^fix2][^inf2]
3. The E-M5 III sends the lens-bound pair in a lens command. The calculated complement goes to the body's stabiliser
   in local command 13. Each byte in the complement is 128 minus the corresponding lens share.[^fix2]
4. An older path can send 128 for both local ratios. The stabiliser applies the ratios to two translation increments
   when its ratio option is set. The roll calculation bypasses that multiply.[^fix2][^fw5]

The OM-5 II program has the same share helper, byte for byte.[^fw4]

The body also keeps a Panasonic private block in its lens record, with Panasonic function flags and a Panasonic status.
It reads them only for a Panasonic lens. No code was found that sends a Panasonic lens a share.[^fw4]

## Possible routes

Three routes are open. They differ a lot in effort and in their odds.

- **A.** Force the flag. Very low odds.[^inf1]
- **B.** Split the work so the lens's optical stabiliser (OIS) corrects yaw and pitch and the body corrects roll.
  The translation ratios and roll calculation follow separate paths in the controller.[^fw5] Which camera modes
  enable the ratio option, whether roll stays active on hardware and how to keep Panasonic OIS on remain open.[^inf2]
- **C.** Implement Panasonic Dual IS. A long project.[^inf1] It needs Panasonic's lens command for the share, which
  the body doesn't have.[^fw4]

## Help wanted

We have no Sync IS lens to test with. If you own an E-M5 Mark III or OM-5 II and an Olympus or OM System Sync IS lens, or a Panasonic or Leica lens with optical stabilisation, you are welcome to get in touch. A few read-only readings from such a camera would settle how the body shares the work. On the notes site, use the corrections link at the bottom of the page.

## Related work

azqeurio/om-c-firmware (dbv0.3.0) has an aperture-ring patch. We read it to learn only and never copy it. We credit it
and point users there.[^pol2] It is worth reading for ideas. open-em1m3 by Cribug2022 lists one for the E-M1 III, and
our own study, [Panasonic aperture rings](panasonic-aperture-ring.md), starts from the hook sites it publishes.

## Older bodies

The lens-communication strings this analysis used (`copt`, `L_STAT_PANA`) are absent from the E-M5 II 4.1 and the
E-M5 (Mark I) 2.3 firmware.[^fw3] So the E-M5 III findings here don't carry over. Any route would need its own study.

See also: [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Further reading

- [Image stabiliser](../hardware/stabiliser.md) explains how the body and lens share the stabilising work.

## Address reference

E-M5 III 1.7 block0 addresses (base `0x60021020`).

| item | address |
|---|---|
| local private function 41 caller | `0x600fd973` |
| private function dispatcher, stock function 41 handler | `0x602072f5`, `0x6010616c` |
| function flag page 2 bit 3 check | `0x6020d42e` |
| copt flag | `0x620a688e` |
| copt flag get / set | `0x602075ce` / `0x602075d7` |
| Panasonic lens test | `0x6020d782` |
| Panasonic lens-stabiliser check (bit 0 at `0x24d8`) | `0x6020d094` |
| Olympus capability request, with its lens ID and protocol checks | `0x600fcb00` |
| non-Panasonic branch | `0x6021012d` |
| copt into the stabiliser host, setter | `0x601064ec` |
| share helper (lens share 0-128) | `0x6010658b` |
| share helper on the OM-5 II 1.1 | `0x60115224` |
| older local ratio getter | `0x60105c45` |
| local ratio globals read by the getter | `0x620a8a36`, `0x620a8a37` |
| local command 13 sender | `0x60118870` |

*Sync IS query, flags and Panasonic detection.*

| field | offset in `lens_info` |
|---|---|
| lens ID `L_ID[6]` | `0x444` |
| lens-stabiliser flags (bit 0 is what the Panasonic check reads) | `0x24d8` |
| Panasonic function flags `L_FUNC_FLAG_PANA` | `0x1bce8` |
| Panasonic status word `L_STAT_PANA` | `0x1bd6e` |

*Lens fields the Panasonic test reads.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware.
[^fw2]: Read in the firmware, decoded 2026-11-25.
[^fw3]: Read in the E-M5 II and E-M5 (Mark I) firmware, 2026-11-21.
[^fw4]: Read in the E-M5 III 1.7 and OM-5 II 1.1 firmware, 2026-12-06.
[^fw5]: Read in the stock E-M5 III 1.7 controller program, 2026-12-06. [Stabiliser trace](../hardware/stabiliser.md#body-and-lens-split)
[^inf1]: Inferred. Not traced or tested.
[^inf2]: Inferred, 2026-12-06. Not tested on the camera.
[^pol1]: Study done 2026-11-01.
[^pol2]: Project decision, 2026-11-01.
[^fw6]: Read in stock E-M5 III 1.7 block0, 2026-12-06.
[^fix2]: Corrected 2026-12-06 from the stock E-M5 III 1.7 share helper, lens request and local IS start paths.
[^fix3]: Corrected 2026-12-29 from the stock E-M5 III 1.7 capability request, Panasonic check and status store.

## History

- 2026-12-29: we wrote that the body asks a Panasonic lens about Sync IS and the lens doesn't understand. The request is
  sent only to lenses with the Olympus ID. The flag at `0x24d8` was also labelled `L_STAT_PANA`, which is the word at
  `0x1bd6e`.[^fix3]
- 2026-12-29: the note on aperture rings credited only azqeurio/om-c-firmware. Our own study starts from the hook sites in
  open-em1m3 by Cribug2022, which is now credited too.
- 2026-12-06: the lens share and local command 13 ratios were first treated as the same pair. The traced calculation sends complementary pairs.
- 2026-12-06. The stock body reads the function flags over the lens link and derives copt in a local callback.
- 2026-11-25. Function 41 was identified as a private function number.

