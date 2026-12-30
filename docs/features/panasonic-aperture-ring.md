# Panasonic aperture rings

<!-- one page -->

*Last reviewed 2026-12-29.*

If you turn the aperture ring on a Leica DG lens to f/4, how does the camera know you've done it?

On a Lumix body you can set the aperture that way. On the E-M5 III we'd expect you to have to use the
camera's dials. We couldn't find anything in the stock 1.7 firmware that took any notice of the ring.[^fw1][^inf1]

The slightly frustrating thing is that the E-M5 III already asks the lens for a status report about ten
times a second once polling starts. And there's an aperture in the reply. It's the aperture the lens is set to now, though.
What we'd like to know is where you've just turned the ring. Those needn't be the same thing.[^fw1]

So far we have only studied the body firmware. We haven't built a mod, opened any lens firmware or tried a lens with a
ring. If you have one and a modded body, we'd be glad to hear from you.

## Summary

- Cribug2022's open-em1m3 project (MIT licence) lists a patch for the E-M1 Mark III
  running firmware 1.6. We have the hook locations, but we haven't seen the patch code.
  In A and M it lets the ring take the place of the dial. The changes appear to be entirely on the camera
  side, with no Panasonic code or hardware changes needed.[^ext2][^inf1]
- The polling interval in the code is 100 ms. The Panasonic request `81 e3` needs the extended protocol
  and a Panasonic lens that the camera marks as having a stabiliser. Other lenses get different requests.
  The same status parser handles several kinds of reply.[^fw1][^fw3] We haven't checked which of the ring lenses below
  the camera marks that way.
- In the reply to that Panasonic request there's a 16-bit word, `L_STAT_PANA`. The code that stores it
  checks bit 0, which seems to tell it whether the lens stabiliser (O.I.S.) is on. A lens that never gets the request
  wouldn't send this word.[^fw1][^inf1]
- If we can find the ring value, we'd expect about ten places to add our own code, plus some unused
  firmware space to put it in, going by the E-M1 III patch.[^inf1]

| question | answer |
|---|---|
| needs Panasonic code? | apparently not, going by the E-M1 III patch's hook list. We haven't seen its code[^ext2][^inf1] |
| needs a hardware or power change? | apparently not, on the same evidence[^ext2][^inf1] |
| does the E-M5 III get the ring position? | we don't know. It may need to ask for extra fields |
| which lenses have rings? | examples to check, not tested for compatibility, include Leica DG 10-25/1.7, 25-50/1.7, 12/1.4, 15/1.7, 42.5/1.2. The Lumix-branded 12-35/2.8 II and 35-100/2.8 II appear to have no ring (check the lens) |

## Where a patch would hook

open-em1m3 publishes its E-M1 III 1.6 hook sites but not the patch code. Matching runs of bytes in E-M5 III
1.7 gave us three groups on the lens side.[^fw2] We couldn't confidently match the separate aperture input,
`selected_av`.

- The reply handler that stores the lens ID.
- The lens status parser `0x6020fd51` and its six calls from the reply dispatcher `0x602174cc`. The same parser and
  dispatcher exist in the OM-5 II 1.1.[^fw2]
- The request encoder `0x60217143`, where the option bytes of a status request are copied.[^fw2]

It's that last one that's interesting. Why change the question if all you want to do is read the answer?
The option bytes tell the lens which extra blocks to send. The ring position might be in a block the stock
camera never asks for.[^inf1]

## What the status reply contains

The status parser `0x6020fd51` reads the reply in the order below and stores each field in the STATE section of
`lens_info`. Labels are Olympus's own, from the firmware's `lens data` debug output. The option bits come from the request.[^fw1]

| order | size | stored as | meaning |
|---|---|---|---|
| 1 | 4 bytes | `+0x04` `L_STATUS_M` | lens status bits |
| 2 | 1 | `+0x08` `L_ZMENC` | zoom position (encoder) |
| 3 | 1 | `+0x09` `L_FCENC` | focus position (encoder) |
| 4 | 2 | `+0x0c` `L_OBJdst` | subject distance, x5 = mm, `0xffff` = infinity |
| 5 | 2 | `+0x10` `L_APACTnow` (or `+0x12`) | the aperture the lens is set to now |
| 6 | 1 + 1 | `+0x14`, `+0x15` | zoom and focus encoder for distortion data |
| 7 | 8 x 2, option mask `0x02` | `+0x16` `LAF_DIS_M[8]` | AF distance values |
| 8 | n x 2 | `+0x28` `L_PULSE_M[]`, count `+0x26` | focus pulse positions, list ends at `0x8000` |
| 9 | 2 + 2, option mask `0x08` | `+0x226` `L_STATUS_EZ`, `+0x228` `L_SPEED_EZ` | power zoom state and speed |
| 10, Panasonic request | 2 | `+0x1bd6e` `L_STAT_PANA` | Panasonic status word. Bit 0 appears to mean O.I.S. on |
| 10, Olympus | 4 per page, then options | `L_FuncFlag[]`, `+0x1bd6c`, `L_IS_STATUS`, `L_IS_MOVESTEP`, `L_IS_GAVE` | Olympus function flags and lens IS state |

None of the named fields is the ring position. It could be in `L_STATUS_M`, in `L_STAT_PANA` if requested, or in an extra block that
only comes back when the request sets more option bits.[^inf1]

## What a port would do

There are two quite different A settings here. Put the camera in A (aperture priority) and we'd like the
ring to work, just as we would in M (manual). Put the ring itself on A and we'd like the camera dial back. Here's how we think a port
might handle that, if we can find the missing value.[^inf1]

1. **Find the ring field.** We don't know which part of the status reply changes as the ring turns.[^inf1]
   Don't use the debug shell's lens commands to look for it. They aren't on our [list of safe shell lines](wifi-debug-shell.md#which-commands-are-safe).
2. **Capture it.** Hook the status parser when it reads the relevant reply and store the ring value in our own slot.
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
- Where the `selected_av` site is on the E-M5 III. A byte match on the E-M1 III site did not give a confident hit.

## Sources and dates

[^ext2]: open-em1m3 by Cribug2022 (MIT licence), github.com/Cribug2022/open-em1m3, `README.md` (feature `ring-native`) and `CONFLICT_REPORT.md` (sites, 1,592-byte cave at the section-1 tail), read 2026-12-09.
[^fw3]: Read in the E-M5 III 1.7 polling and lens-stabiliser checks, 2026-12-29.
[^fw1]: Read in the firmware, 2026-12-09. Status parser `0x6020fd51`, Panasonic word store `0x6020e3a6` (`lens_info` `+0x1bd6e`), ask encoder case `0x54`/`0x5a` -> `81 e3`, reply dispatcher `0x602174cc`, polling start `0x6021e5ac` (period 100).
[^fw2]: Read in the firmware, 2026-12-09. Byte-run match of the open-em1m3 sites against stock E-M1 III 1.6, E-M5 III 1.7 and OM-5 II 1.1 block0. 14-byte unique runs for all but identity (10 bytes) and `selected_av` (weak).
[^inf1]: Inferred, 2026-12-09, from the stock code at each site and the patch's own wording.

## History

- 2026-12-30: the table gave a flat no to Panasonic code and hardware changes. We infer that from the patch's hook list.
- 2026-12-29: we gave the Panasonic status request as the rule for all Panasonic lenses. It depends on
  the protocol and a stabiliser flag. We also overstated the match for the aperture input.

- 2026-12-29: the opening said that the ring does nothing on an Olympus body. We have read only the stock E-M5 III code
  for this and tried no lens, so it now says that.[^fw1][^inf1]
- 2026-12-29: we listed the 25/1.4 II as a lens with an aperture ring. Panasonic's diagram of it shows a focus ring only,
  so it is off the list.

## Credits

The ring idea and the E-M1 III hook sites come from open-em1m3 by Cribug2022.
