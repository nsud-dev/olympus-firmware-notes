# Open gate video

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-11.*

Could the E-M5 III keep the top and bottom of a 4:3 still photo when you switch to video? Recording the whole
4:3 area instead of cutting out a 16:9 band is called **open gate**. The camera doesn't offer it. Even Cinema 4K
(4096 × 2160) uses only part of the sensor's height, though it takes the full width.[^fw1]

## Summary

The sensor can cover the same area in two ways. It can read each pixel separately, or combine pixels in groups of
2 × 2. Combining them gives the image processor about a quarter as many samples per frame while keeping the full
field of view.[^fw1][^inf1]

- In **HQ** mode the sensor delivers 2624 × 1960. The only request we found for this mode comes from the Wi-Fi
  remote code, probably for OI.Share live view. For a movie, that readout could supply 2560 × 1920 at 30 frames
  a second (30p) or 1920 × 1440 at up to 60p.[^fw1][^inf1]
- In **FULL** mode the sensor delivers 5248 × 3912. Even if the encoder only has to record 2880 × 2160, the
  image processor has to handle the larger frame before scaling it down. We estimated 15 to 24 frames a second
  for this route.[^fw1][^inf1]

## Verdict

Compare 30p from HQ with 24p from FULL. The encoder would see almost the same number of pixels per second,
but the image processor would have to take in over three times as many in FULL. The [readout sizes](#sensor-readout)
include extra columns. We used the effective widths of 2607 and 5208 pixels to estimate the input rates.[^inf2]

| proposed recording | pixels per second into the image processor | pixels per second into the encoder |
|---|---|---|
| 2560 × 1920 at 30p | 2607 × 1960 × 30 ≈ 153 million | 2560 × 1920 × 30 ≈ 147 million |
| 2880 × 2160 at 24p | 5208 × 3912 × 24 ≈ 489 million | 2880 × 2160 × 24 ≈ 149 million |

*Estimated pixel rates before scaling and before compression.[^fw1][^inf1][^inf2]*

Cinema 4K at 24p already takes about 350 million pixels a second at the input. That makes 2560 × 1920 at 30p
the most promising first target. It looks feasible, though adding a recording mode would be a substantial
change. We don't know how much more than Cinema 4K the processor can sustain. We studied the firmware without
building or testing an open gate mode.[^inf1]

The [sensor modes](../hardware/sensor.md#sensor-modes) give the mode IDs, readout records and crop table.
The [movie pipeline](movie.md#movie-pipeline) shows where the encoder and playback limits apply.

## Sensor readout

The sensor driver has 16 mode records of 104 bytes each, with a copy.[^fw1]

| readout | size | records |
|---|---|---|
| full 1:1 | 5248 × 3912 | 0, 12, 13 |
| full-width 16:9 band | 5248 × 2984 | 4, 7, 8 |
| 16:9 2 × 2 band | 2624 × 1504 | 5 |
| **full 4:3 area 2 × 2** | **2624 × 1960** | **11** |
| 3 × 3 and 4 × 4 | live-view and high-speed modes | |

*Sensor driver readout records. Read in the firmware.*

- A binned full-area 4:3 readout already exists.[^fw1]
- The OM-5 1.2 and E-M1 III 1.6 have the same records.[^fw1]
- **Sensor mode ids** (type-7 request): HSSC 0, MSSC 1, LSSC 2, CLIP 3, HSHR 4, MSHR 5, **4K 6, C4K 7**, PD 8, MSPD 9,
  LSPD 10, **HQ 11**, FULL 12, FULL_LQ 13, STILL 14, MOVIE_HS 16, STILL_HS 17, MSHDR 18, HSMR 19. They are printed by
  an enum printer.[^fw1]
- **Per-mode table.** It is 76 B, indexed by mode id.[^fw1][^inf1]
    - HQ is 2 × 2 with 1976 lines, the full-area 4:3 readout.
    - 4K and C4K are 1:1 with 3044 lines (the 16:9 band).
    - FULL, FULL_LQ and STILL are 1:1 with 3956 lines.

### Request types

A chooser and a table map the exposure (AE) request type to a mode. 35 → HQ, 37 → 4K, 38 → C4K, 52 → FULL.[^fw1]

Type 35 is sent from only one place, called from the Wi-Fi remote code. So HQ is in use today, likely for the OI.Share
remote live view.[^fw1][^inf1]

### Frame rate

Multiplying the line count by the [apparent time per line](../hardware/sensor.md#lines-and-readout-rate)
gives consistent estimates for two known modes, MSSC at 120 fps and 4K at 30 fps. On that basis HQ could reach
about 80 fps and FULL about 23.5 fps.[^inf1]

The FULL estimate is close to the 24p offered for Cinema 4K, but Cinema 4K reads fewer lines. Pro Capture can
also shoot full-size stills at 30 fps. We don't know whether that burst uses the same timing as FULL or how
long the sensor could sustain it for video. Neither comparison establishes a movie frame rate.[^inf1]

## Image pipeline crop and scale

The geometry table has 24-byte entries, indexed by mode, with a getter. No entry gives a 4:3 video output.[^fw1][^inf1]

| mode | reads | output | final |
|---|---|---|---|
| 4K | 1:1 centre crop 4088 × 2348 | 4080 × 2295 | 3840 × 2160 (about 1.27x crop) |
| C4K | full width 5208 × 2800 | 5184 × 2734 | 4096 × 2160 |
| FHD | 2 × 2 16:9 band 2640 × 1522 | 2592 × 1458 | |

*Pipeline geometry per movie mode. Read in the firmware.*

The movie scaler is the fixed pipeline set from these tables, and it already uses non-integer ratios. Image-engine job
10 doesn't scale the movie picture. It gets a separate buffer that the firmware names for white balance, and in
movie mode the code normally skips it.[^fw2][^inf3]

## Encoder and playback

The E-M5 III's video source recognises 2560 × 1920, but the [recording size switch](movie.md#recording-size)
has no setting for it. That switch selects the dimensions when recording starts. A size can also fit the H.264
limits yet be too tall for the camera to play back, as 3328 × 2496 would be.[^fw1][^inf1]

- **Codec.** H.264 only, in a Panasonic-style AVpi framework.[^fw1]
- **Level.** The rate-control level table tops at Level 5.1 (MaxMBPS 983040). That allows at most 36864 macroblocks per
  frame.[^fw1][^inf1]
    - 2560 × 1920 30p, 1920 × 1440 60p and 2880 × 2160 30p fit.
    - 3328 × 2496 fits only to 30 fps.
- **Height branches.** About 21 encoder branches test `height == 2160` (4K special cases). Two test `>= 2160`. Other
  heights take FHD branches. 2880 × 2160 would ride the 4K branches.[^fw1]
- **Video-source sizes.** The video-source size list (`CAvpiVsoVideoSource`) already has 2048 × 1536 and
  2560 × 1920, besides 3840 and 4096 × 2160. Unlisted sizes get a small default class.[^fw1]
- **Playback.** The playback decoder (`CAvpiVdeCodec`) rejects width > 4096 or height > 2160. So taller clips wouldn't
  play in camera.[^fw1]
- **Size switch.** The encoder size switch sits in the rec-init chain. Resolution byte 5 → 4096 × 2160, 6 → 3840 × 2160,
  2 → 1280 × 720, 3 → 640 × 480, 4 → 640 × 360, else 1920 × 1080. The max size is 4096 × 2160 only for 5 and 6.[^fw1]
- **Size constants.** There is one switch, but the width constants 4096, 3840 and 1920 and the height constants 2160 and 1080 recur across many
  movie modules (ISP setup, YC buffers, display, metadata).[^fw1]

## Memory and throughput

A frame can fit in memory even if the camera can't process a whole second of them in time. The estimates below
use the [crop dimensions](#image-pipeline-crop-and-scale) for existing modes and the effective sensor dimensions
for open gate. Mpx/s means millions of pixels per second.[^inf1][^inf2]

- **YC pool.** Movie YC pool slots are `0xca8000` bytes, which is 4096 × 2160 × 1.5. A 4:2:0 frame up to about
  3424 × 2568 fits.[^fw1]
- **Pipeline input today.** The 4K30 crop needs about 288 Mpx/s and C4K24 about 350 Mpx/s. C4K has no 30p.[^inf1]
- **Open gate input.** At 30p the 2 × 2 readout needs about 153 Mpx/s. At 24p the 1:1 readout needs about
  489 Mpx/s, roughly 40% more than Cinema 4K. We don't know whether sensor timing, image processing or memory
  bandwidth would limit continuous recording.[^inf1][^inf2]
- **Rolling shutter.** At the same time per line, reading 3912 lines instead of the 4K band's 2984 would take
  1.31 times as long.[^inf1]
- **Stabilisation.** Electronic IS needs a crop margin (4K works at 4288 × 2416). So open gate means sensor-shift IS
  only.[^inf1]

## Other cameras

The OM-5 1.2 and E-M1 III 1.6 share every table above. The OM-1 has a new engine and HEVC. None has open gate,
anamorphic or 4:3 movie strings, so there is nothing to port. 10-bit would need a new encoder (OM-1 class), so it isn't
part of this.[^fw1][^inf1]


## Hardware limit or product limit

The limit is probably not product segmentation.[^inf1]

- The E-M1 III (flagship, same processor) has the same 4K crop, the same 24p-only C4K and the same Level 5.1 tables.
  Only the OM-1's new processor goes further.[^inf1]
- 4K30 uses a 1:1 crop instead of the full width. That suggests full-width 30p might exceed the
  processing budget.[^inf1]
- The limit could still be thermal or bandwidth headroom rather than hard silicon. So a short-clip test might go
  further.[^inf1]

## Older bodies

This was not checked in depth. Both older bodies use the same sensor-mode names. But their recording stack, encoder
and sensor readout code are different code on a different chip (E-M5 II) or an older one (the E-M5 Mark I). So none of
this page's tables apply.[^fw1][^inf1]

See also: [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Open questions

- The ISP geometry entry for HQ and each movie size.[^inf1]
- Whether movie raw frames sit in DRAM. A Wi-Fi shell peek while recording at each size would settle it without
  changing the firmware.[^inf1]
- The smallest experiment would reuse the 720p setting with sensor mode HQ (request type 35), ISP output 1920 × 1440
  and encoder code 2 → 1920 × 1440.[^inf1]

## Further reading

- [Sensor](../hardware/sensor.md) describes the sensor and its readout modes.
- [Movie recording](movie.md) covers the movie encoder and the recording limit.

## Address reference

E-M5 III 1.7 block0 addresses (base `0x60021020`).

| item | address |
|---|---|
| sensor readout records (16 × 104 bytes) | `0x601b9428`, copy at `0x601b9c50` |
| sensor mode enum printer | `0x6015908e` |
| per-mode table (76 B, index = mode id) | `0x601de514` |
| AE request type to mode | chooser `0x60411219`, table `0x60542874` |
| only sender of request type 35 | `0x6044c385` |
| its caller in the Wi-Fi remote code | `0x61232f2f` |

*Sensor readout.*

| item | address |
|---|---|
| pipeline geometry table (24-byte entries) | `0x604f1444`, getter `0x6036e377` |
| encoder size switch | `0x603ecf4b` |
| encoder level table jump | `0x6117e4ba` |
| `CAvpiVsoVideoSource` size list | `0x6118ce61` to `0x6118d0ff` |
| `CAvpiVdeCodec` playback size check | `0x6116ac26` |
| movie YC pool | pool id `0x2f00` |

*Pipeline, encoder and memory.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware, 2026-11-21.
[^inf1]: Inferred, not traced or tested, 2026-11-21.
[^fw2]: Read in the firmware, 2026-12-23, E-M5 III 1.7: every caller of job 10, its buffers and the test that
    skips it. The buffer's purpose comes from its name. We haven't seen its contents.
[^inf3]: Inferred, 2026-12-23, E-M5 III 1.7. We followed the skip value through the code from the exposure record to the
    frame. One combination of settings may still let the job run, and we haven't tested it on a camera.
[^inf2]: Inferred from the sensor records and proposed recording sizes of 2026-11-21. Arithmetic checked 2026-12-16. These are pixel counts, not measured rates.

