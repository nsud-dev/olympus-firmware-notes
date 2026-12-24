# Panasonic aperture rings

<!-- one page -->

*Last reviewed 2026-12-11.*

Some Panasonic and Leica DG lenses have a physical aperture ring. On a Lumix body the ring sets the f-number. On an
Olympus body the ring does nothing, and the camera sets the aperture from its own dials. The E-M5 III already asks
such a lens for its status ten times a second, through the same code that an E-M1 III ring patch hooks, so a body-side
mod could work once we find where the lens reports the ring.[^fw1][^ext2]

It is desk work. Nothing was built, no lens firmware was opened, and the camera check that would find the ring's
value hasn't been done because we don't have a lens with a ring. If you have one and a modded body, we'd be glad to
hear from you.


## Summary

- The idea comes from open-em1m3, an open firmware-mod project for the E-M1 Mark III (Cribug2022, MIT licence). It lists a body-only ring patch for the
  E-M1 III 1.6. It hooks the body's own lens-status code, reads the ring position the lens sends and uses it in
  place of the user's aperture in A and M. No Panasonic code and no hardware change are involved.[^ext2][^inf1]
- The E-M5 III asks a Panasonic lens for its status every 100 ms with the lens-bus command `81 e3`. The reply goes through
  the same status parser that open-em1m3 hooks, and the OM-5 II has the same parser and dispatch code.[^fw1][^fw2]
- From the Panasonic reply the E-M5 III stores one 16-bit word, `L_STAT_PANA`, and uses only bit 0, which says whether
  the lens's own stabiliser (Panasonic's O.I.S.) is on. Where the ring position sits in the reply is not known to us.[^fw1]
- Bringing the patch to the E-M5 III would be a small job, about ten places where our code hooks into the body's own
  plus some unused firmware space for the new code. It needs one read-only camera check first, to find where the lens
  reports the ring.[^inf1]

| question | answer |
|---|---|
| needs Panasonic code? | no, body hooks only |
| needs a hardware or power change? | no |
| does our body already receive the data? | it polls the Panasonic status (`81 e3`) every 100 ms. Whether the ring is in the default reply or needs extra request bits is open |
| which lenses? | lenses with a ring, for example Leica DG 10-25/1.7, 25-50/1.7, 12/1.4, 15/1.7, 25/1.4 II, 42.5/1.2. The Lumix-branded 12-35/2.8 II and 35-100/2.8 II appear to have no ring (check the lens) |

## Where a patch would hook

open-em1m3 publishes its hook sites for the E-M1 III 1.6 but not its code. We matched each site to stock E-M5 III
code by unique byte runs.[^fw2] They fall in three places: the reply handler that stores the lens ID, the lens status
parser `0x6020fd51` and its six calls from the reply dispatcher `0x602174cc`, and the request encoder
`0x60217143` where the option bytes of a status ask are copied. Those option bytes tell the lens which optional blocks
to add to its reply, so the ring value most likely sits in an extra block that a modified ask turns on.[^inf1] The
same parser and dispatcher exist in the OM-5 II 1.1.[^fw2]


## What the status reply contains

The status parser `0x6020fd51` reads the reply in this order. It stores each field in the STATE section of
`lens_info`. Labels are Olympus's own, from the `lens data` printer. The option bits come from the request.[^fw1]

| order | size | stored as | meaning |
|---|---|---|---|
| 1 | 4 bytes | `+0x04` `L_STATUS_M` | lens status bits |
| 2 | 1 | `+0x08` `L_ZMENC` | zoom position (encoder) |
| 3 | 1 | `+0x09` `L_FCENC` | focus position (encoder) |
| 4 | 2 | `+0x0c` `L_OBJdst` | subject distance, x5 = mm, `0xffff` = infinity |
| 5 | 2 | `+0x10` `L_APACTnow` (or `+0x12`) | the aperture the lens is set to now |
| 6 | 1 + 1 | `+0x14`, `+0x15` | zoom and focus encoder for distortion data |
| 7 | 8 x 2, option bit 2 | `+0x16` `LAF_DIS_M[8]` | AF distance values |
| 8 | n x 2 | `+0x28` `L_PULSE_M[]`, count `+0x26` | focus pulse positions, list ends at `0x8000` |
| 9 | 2 + 2, option bit 8 | `+0x226` `L_STATUS_EZ`, `+0x228` `L_SPEED_EZ` | power zoom state and speed |
| 10, Panasonic | 2 | `+0x1bd6e` `L_STAT_PANA` | Panasonic status word. The body uses only bit 0 (O.I.S. on) |
| 10, Olympus | 4 per page, then options | `L_FuncFlag[]`, `+0x1bd6c`, `L_IS_STATUS`, `L_IS_MOVESTEP`, `L_IS_GAVE` | Olympus function flags and lens IS state |

The ring position is not a named field. It could be in `L_STATUS_M`, in `L_STAT_PANA`, or in an extra block that only
comes back when the request sets more option bits.[^inf1]

## What a port would do

1. **Find the ring field.** Over the Wi-Fi shell, run `lens askdata` with code `0x54` and different option bits, turn
   the ring, and compare the raw replies. Read-only, no drive commands.[^inf1]
2. **Capture it.** Hook the status parser after the Panasonic word is read and store the ring value in our own slot.
3. **Mark the lens.** From `L_ID` (Panasonic = {2 or 3, 0}) and the reply, decide if the lens has a ring and whether
   the ring is on its "A" stop.
4. **Override the aperture.** In A and M only, replace the user's selected aperture with the ring value. When the ring
   is on "A", leave the dials in charge. P and S stay stock.
5. **Show it.** The normal aperture display then follows, because it reads the selected aperture.[^inf1]

The hooks are all in the main program's lens and exposure code, so a card mod built with the C kit is the natural
form.[^inf1]

## Open questions

- Which reply block and bits hold the ring position, and in which unit (f-stop step or raw position).
- Whether the lens drives its own iris when the ring turns, or waits for the body's aperture command. The patch's
  "only in A/M" wording suggests the body still sends the aperture.[^inf1]
- The E-M5 III `selected_av` site. A byte match on the E-M1 III site did not give a confident hit.

## Sources and dates

[^ext2]: open-em1m3 by Cribug2022 (MIT licence), github.com/Cribug2022/open-em1m3, `README.md` (feature `ring-native`) and `CONFLICT_REPORT.md` (sites, 1,592-byte cave at the section-1 tail), read 2026-12-09.
[^fw1]: Read in the firmware, 2026-12-09. Status parser `0x6020fd51`, Panasonic word store `0x6020e3a6` (`lens_info` `+0x1bd6e`), ask encoder case `0x54`/`0x5a` -> `81 e3`, reply dispatcher `0x602174cc`, polling start `0x6021e5ac` (period 100).
[^fw2]: Read in the firmware, 2026-12-09. Byte-run match of the open-em1m3 sites against stock E-M1 III 1.6, E-M5 III 1.7 and OM-5 II 1.1 block0. 14-byte unique runs for all but identity (10 bytes) and `selected_av` (weak).
[^inf1]: Inferred, 2026-12-09, from the stock code at each site and the patch's own wording.

## Credits

The ring idea and the E-M1 III hook sites come from open-em1m3 by Cribug2022.
