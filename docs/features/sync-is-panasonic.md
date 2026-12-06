# Sync IS with Panasonic lenses

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-06.*

Olympus bodies can combine their in-body stabiliser with the lens's own stabiliser on Olympus lenses. This is called
Sync IS. Panasonic lenses use Panasonic's own scheme instead, called Dual IS. So on an E-M5 III you get one or the
other. This page records why a simple patch can't switch Sync IS on for Panasonic lenses, and what routes might work.

The study of the idea is done. Nothing has been built.[^pol1]

The small numbers after a fact link to [Sources and dates](#sources-and-dates), which say how the fact is known and when.
On the notes site the number's colour shows the evidence: green = seen on our camera, blue = read in the firmware,
grey = inferred.

## Summary

- **Olympus lenses share the work.** With an Olympus stabilised lens, the E-M5 III can run the lens's stabiliser and its
  own in-body stabiliser together. Olympus calls this Sync IS.[^fw1]
- **Panasonic lenses get one or the other.** A stabilised Panasonic lens uses Panasonic's own scheme, Dual IS. So the
  camera uses one stabiliser or the other, never both.[^fw1]
- **The lens decides.** The lens reports whether it can share the work, so there is no switch in the body to
  flip.[^fw1]
- **Splitting the work is the best bet.** The lens would correct up-down and left-right tilt and the body rotation. The
  body can already hand the lens the whole tilt correction.[^inf1][^fw4]
- **Studied, not built.** The idea has been studied. Nothing has been built.[^pol1]

## Patch limits

It is the lens that tells the body whether it can do Sync IS. At start-up the body asks the lens, and stores the
answer. An Olympus lens answers yes. A Panasonic lens does not understand the question in that form, because it speaks
Dual IS.

Sync IS is called "copt" internally, short for cooperative. It is reported by the lens, so a body-only flag patch
won't work.[^fw1]

1. The body checks that the lens sets function flag page 2 bit 3.[^fw1]
2. Only then does it ask the lens with Olympus private function 41.[^fw1]
3. It stores the reply in the copt flag.[^fw1]

Function 41 is a private function number, not a wire command.[^fix1] See
[lens communication](../hardware/lens-communication.md#focus-aperture-zoom-and-is-drive) for the difference.

Panasonic lenses speak Panasonic Dual IS, not copt. So there's nothing in the body to flip.[^fw1] Forcing the answer to
"yes" would make the body try to cooperate with a lens that does not know how.

## Panasonic lens detection

The body spots a Panasonic lens by its lens ID.[^fw1]

- The test reads the lens ID, `L_ID[6]`, at offset `0x444` in `lens_info`.[^fw2]
- It checks that byte 0 is 2 or 3 and byte 1 is 0.[^fw1]
- An ID of {0,0} selects the Olympus private function set. An ID of {2 or 3,0} selects the Panasonic one.[^fw2]
- The Panasonic status is `L_STAT_PANA`, bit 0 at offset `0x24d8` in `lens_info`.[^fw1]
- Non-Panasonic lenses branch off to a separate path.[^fw1]

See also: [lens_info](../hardware/lens-communication.md#lens_info-what-the-body-knows-about-the-lens).

The stabiliser side of the body and lens split is on [stabiliser](../hardware/stabiliser.md).

## How the body sets the split

The body decides how much of the up-down and left-right correction the lens takes. This share runs from 0 to 128,
where 128 means the lens does all of it.[^fw4]

1. The copt answer from the lens is passed to the stabiliser host, where `bc dbginfo` shows it as `copt_enable`.[^fw4]
2. A share helper needs copt and a 16-bit lens value of at least `0x1040`. That value is probably a protocol or
   algorithm version.[^fw4][^inf2] Without both, the body keeps the whole correction and the lens share is 0.[^fw4]
3. With both, each axis gets a share from the ratio of the body and lens stroke figures.[^fw4]
4. The lens share goes to the stabiliser chip in its start command, command 13.[^fw4] One mode forces the lens share
   to 128 on both axes.[^fw4]

The OM-5 II program has the same share helper, byte for byte.[^fw4]

The body also keeps a Panasonic private block in its lens record, with Panasonic function flags and a Panasonic status.
It reads them only for a Panasonic lens. No code was found that sends a Panasonic lens a share.[^fw4]

## Possible routes

Three routes are open. They differ a lot in effort and in their odds.

- **A.** Force the flag. Very low odds.[^inf1]
- **B.** Split the work. The lens's optical stabiliser (OIS) does yaw and pitch, and the body does roll. The best
  bet.[^inf1] The knob exists, because the body can already send a lens share of 128 on both axes.[^fw4] Open
  questions are whether the stabiliser chip still corrects roll then, and how to keep the Panasonic stabiliser on.[^inf2]
- **C.** Implement Panasonic Dual IS. A long project.[^inf1] It needs Panasonic's lens command for the share, which
  the body doesn't have.[^fw4]

## Help wanted

We have no Sync IS lens to test with. If you own an E-M5 Mark III or OM-5 II and an Olympus or OM System Sync IS lens, or a Panasonic or Leica lens with optical stabilisation, you are welcome to get in touch. A few read-only readings from such a camera would settle how the body shares the work. Use the corrections link at the bottom of this page.

## Related work

A separate aperture-ring hack exists in azqeurio/om-c-firmware (dbv0.3.0). We read it to learn only and never copy it.
We credit it and point users there.[^pol2] It is worth reading for ideas.

## Older bodies

The lens-communication strings this analysis used (`copt`, `L_STAT_PANA`) are absent from the E-M5 II 4.1 and the
E-M5 Mark I 2.3 firmware.[^fw3] So the E-M5 III findings here don't carry over. Any route would need its own study.

See also: [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Further reading

- [Image stabiliser](../hardware/stabiliser.md) explains how the body and lens share the stabilising work.

## Address reference

E-M5 III 1.7 block0 addresses (base `0x60021020`).

| item | address |
|---|---|
| private function 41 request | `0x600fd973` |
| send path | `0x602072f5` |
| function flag page 2 bit 3 check | `0x6020d42e` |
| copt flag | `0x620a688e` |
| copt flag get / set | `0x602075ce` / `0x602075d7` |
| Panasonic lens test | `0x6020d782` |
| Panasonic status `L_STAT_PANA` | `0x6020d094` |
| non-Panasonic branch | `0x6021012d` |
| copt into the stabiliser host, setter | `0x601064ec` |
| share helper (lens share 0-128) | `0x6010658b` |
| share helper on the OM-5 II 1.1 | `0x60115224` |
| lens share getter | `0x60105c45` |
| lens share globals, yaw and pitch | `0x620a8a36`, `0x620a8a37` |
| send IS command 13 with the share | `0x60118870` |

*Sync IS query, flags and Panasonic detection.*

| field | offset in `lens_info` |
|---|---|
| lens ID `L_ID[6]` | `0x444` |
| `L_STAT_PANA` (bit 0) | `0x24d8` |
| Panasonic function flags `L_FUNC_FLAG_PANA` | `0x1bce8` |
| Panasonic status in the Panasonic private block | `0x1bd6e` |

*Lens fields the Panasonic test reads.*

## Sources and dates

The small numbers in the text point here. Each note says how a fact is known and when.

[^fw1]: Read in the firmware.
[^fw2]: Read in the firmware, decoded 2026-11-25.
[^fw3]: Read in the E-M5 II and E-M5 Mark I firmware, 2026-11-21.
[^fw4]: Read in the E-M5 III 1.7 and OM-5 II 1.1 firmware, 2026-12-06.
[^inf1]: Inferred. Not traced or tested.
[^inf2]: Inferred, 2026-12-06. Not tested on the camera.
[^pol1]: Study done 2026-11-01.
[^pol2]: Project decision, 2026-11-01.
[^fix1]: Corrected 2026-11-25.

## History

- 2026-11-25: function 41 was first read as a wire command. It is a private function number.

