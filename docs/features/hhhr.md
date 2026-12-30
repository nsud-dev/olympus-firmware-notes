# Handheld High Res Shot


<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

The stock E-M5 III can take a High Res Shot only from a tripod. On our E-M5 III using [XF2 test
firmware](../guides/before-you-start.md#test-firmware), which is the OM-5 II 1.1 software, we took a handheld High Res
Shot and the camera combined its frames.[^cam4] We have no record of how the picture came out, so we can't say whether
it was any good. We don't share test builds.

High Res Shot combines several frames into one larger picture, 50 MP for a handheld shot. On a tripod the camera
shifts the sensor by a tiny amount between frames. The OM-5 can also do it handheld because it measures how the
camera moved between frames and lines them up before combining. That handheld version, Handheld High Res (HHHR,
pixshift SR handheld or `iseq_pixshift_sr` in the firmware), was the second big feature this project set out to
bring over.[^fw1]

## Status

| software on the E-M5 III | handheld High Res | how far it got |
|---|---|---|
| stock 1.7 | no, tripod only | |
| XF2 test firmware | yes | a handheld shot taken and combined, picture quality not recorded[^cam4] |
| stock 1.7 with OM-5 1.2 code added ([our port](#the-om-5-12-port)) | never finished | parts tested on the camera, stopped before it took a handheld High Res Shot[^pol1] |

*Handheld High Res on our E-M5 III, by software.*


## The handheld shot

With XF2 running, our E-M5 III entered handheld High Res, took the shot and combined the frames.
Our note says the combine was long, but gives no time.[^cam4]

So the E-M5 III's hardware can run a handheld shot, from the burst to combining the frames. That is all the shot shows.
We have no record of the subject, lens, shutter speed or ISO, or of the finished file and its size. Our note says
the frames were combined, but we have no file to check that against. We also have no
comparison with a single frame or a tripod High Res Shot, so sharpness, noise and how well the frames lined up are
all open.

### In the OM-5 II manual

XF2 is the OM-5 II's software, so that camera's manual describes how the mode is meant to work. These points come
from the manual. Our note of the shot doesn't mention any of them.[^man1]

- A handheld shot gives a 50 MP picture. The 80 MP size needs a tripod.
- The drive mode is silent single, and the silent self-timers also work. Stabilisation is set to Auto for a
  handheld shot and turned off for a tripod shot.
- It can't be used with [Live ND](live-nd.md#with-high-res-shot), HDR, focus stacking, bracketing, multiple exposure,
  interval shooting, keystone correction, fisheye correction or the anti-flicker setting.
- With an art filter selected, the picture is recorded in Natural.
- If the camera can't combine the frames, because of blur or for another reason, it saves the first shot as a normal
  picture instead.
- The camera moves the image sensor between shots. The manual says this of High Res Shot as a whole and doesn't say
  whether a handheld shot differs.

The OM-5 II firmware sets aside room for 12 handheld frames, the same number as the OM-5.[^fw6] That is buffer space. Our
note of the shot doesn't say how many frames it used.

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, OM-3, OM-1 II and OM-1. Not on most other cameras. [All cameras](../bodies/cameras.md).*

Handheld High Res needs an ARM helper, the motion-detection hardware and four engine programs. This table shows which
bodies have it.

| camera | handheld High Res | notes |
|---|---|---|
| OM-5 | built in | the source of this port |
| OM-5 II | built in | two of the four engine programs changed, so we chose the OM-5 for the port |
| E-M1 III | built in | up to 16 frames, the same design |
| OM-1, OM-1 II | built in | newer engine programs that can't be reused |
| E-M5 III | tripod only | a handheld shot was taken and combined using XF2 test firmware[^cam4] |
| E-M5 II | tripod only (40 MP) | no ARM processor at all, so this design can't work there |
| E-M5 (Mark I) | none | no pixel-shift code |

*Handheld High Res in stock firmware, with the E-M5 III test result in the notes.*

## Terms

- **Tripod and handheld High Res** are the same feature, picked by a "Shooting Method" setting on the OM-5.
- **Jobs 14 to 17** are the OM-5's image-engine programs that compose, fill, convert and resize the HHHR result. See
  [Image engine](../hardware/image-engine.md).
- **ARM, CA9 and `hhhr`.** The ARM is the Cortex-A9 (CA9) co-processor. `hhhr` is the small Linux program on it that
  computes alignment matrices. See [ARM co-processor](../hardware/arm-coprocessor.md).
- **ISC** is the mailbox between the main processor (an MN103) and the ARM.
- **Take lease** is our name for asking the camera's own CA9 power manager to keep the ARM running for a shot.

## The OM-5 1.2 port

Our first approach was to add the OM-5 1.2 feature to the E-M5 III's own software. Its camera tests ran on 5 and 6
November 2026, before the XF2 shot. We stopped the port on 24 November, the day after that shot, when it had no
user-visible feature.[^pol1]

- The OM-5 has room for 12 frames. Its ARM co-processor helps line them up and four image-engine programs turn them
  into the 50 MP picture.[^fw1]
- The E-M5 III already has the alignment program. We could start and stop the ARM between shots without
  Wi-Fi.[^cam3] The camera reset when we requested a [power change mid-shot](#camera-results).[^cam5]
- The four OM-5 programs, jobs 14 to 17, loaded on the E-M5 III with matching checksums, but the port never
  got as far as running them on real frames.[^cam1]
- Only the tripod buffers occupied the space we wanted for the handheld frames in our snapshots of a tripod
  shot.[^cam2]

The XF2 shot doesn't settle whether the port would have worked. XF2 used later programs. Jobs 14 and 15 had changed
since the OM-5 1.2 release, so that shot can't tell us how the original pair would have handled the same frames.[^fw1]

We chose to spend the time documenting the camera's systems and studying how far this hardware shares its
design with newer bodies.

## On the OM-5

The OM-5 1.2 was our donor. HHHR there is a method of High Res Shot, not a separate mode. Prop 7729 "Shooting Method"
(setting 1680) picks tripod or handheld. Nine code readers branch on it. The pool select function picks pool `0x6100`
for handheld and `0x4f00` for tripod.[^fw1]

Because the method is a setting, the camera decides at the shutter press which kind of shot to take. A handheld shot
runs in this order.[^fw1]

1. Prep, then `api_start` when both of the shot's HHHR flags are set.
2. `HsContTake` runs a per-frame callback.
3. `api_comp` takes up to 16 frames on the E-M1 III. The OM-5's handheld frame pool has [12 slots](#memory). For each
   frame:
    1. the camera makes a brightness (Y) image
    2. motion detection (mdet) estimates the motion against frame 1 (`mdet_hhhr_request`, type 17). On the E-M1 III this starts with the second frame.
    3. the ARM `hhhr` program works out the alignment and replies with three 3 × 3 matrices, over ISC channels 30 and 31
4. Image-engine job 14 composes the frames into 4 planes of 10416 × 7824.
5. The sequence reaches state 34, `PixShiftSrHandHeldEnd`.
6. Job 15 fills, job 16 converts to RGB and job 17 resizes, giving the 50 MP output (`term_post_50m`).

The done callback is always called, also on abort.[^fw1]

On a tripod, the motion estimate and the alignment matrices are unnecessary. That is why the E-M5 III can already do
the tripod version.

The OM-5 module is about 30 KB with 232 named functions. The slave-ASIC paths of the E-M1 III version are dropped. Its
API has init, start, comp, term, query and end entry points.[^fw1] The addresses are in the
[address reference](#address-reference).

## In the stock E-M5 III

The E-M5 III has tripod High Res, with states 25 to 30, pool `0x4f00` and the 50 MP record path. It also has the ARM
`hhhr` daemon, started when the ARM boots and identical to the E-M1 III's apart from addresses.[^fw1]

The MN103 HHHR module, prop 7729, pool `0x6100`, state 34 and jobs 14 to 17 are compiled out. Forcing the debug flag
`fcs seq set2 6` won't work.[^fw1]

## Constraints for the port

The E-M5 III has room for the programs. Fitting the frames into memory is harder because the two cameras
organise their buffers differently.[^fw1]

### Memory

The OM-5's HHHR buffers come to about 640 MiB.[^fw1]

| pool | frames |
|---|---|
| `0x5f00` | 4 × 26.7 MiB |
| `0x6200` | 4 × 26.7 MiB |
| `0x6000` | 4 × 13.5 MiB |
| `0x6100` | 12 × 31.3 MiB |

*OM-5 HHHR buffer pools. Read in the OM-5 firmware.*

The E-M5 III needed its own layout because 55 of 68 buffer ids differ.[^fw1] The proposed layout uses two blocks of
pool memory (see the [address reference](#address-reference)). It adds no new ids or lock tags and uses an adapter
instead.[^inf1]

That layout still needed a change. The last 12 MB or so of its work buffers fall in memory the ARM's Linux uses, and a
handheld shot needs the ARM running. Those buffers would have had to end below it.[^fw5]

### Image-engine programs

| job | size |
|---:|---:|
| 14 | `0x41800` |
| 15 | `0xd600` |
| 16 | `0x29c00` |
| 17 | `0x7600` |

*OM-5 jobs 14 to 17 and their sizes in bytes.[^fw1]*

There is flash room for them in bank 6. A 296 KB gap in engine RAM fits job 14, or jobs 15, 16 and 17 together.[^fw1]
Job 14 has to be loaded at a different address there, because at the OM-5's own address it [runs past the free
range](../hardware/image-engine.md#address-reference).

We kept the OM-5 1.2 set together because jobs 14 and 15 changed on the OM-5 II. The OM-1 jobs are unusable here.[^fw1]

### Code space

The port needed about 45 KB in the upper part of section 9. The OM-5 module takes about 30 KB of that, and the rest is
the code around it and its data. The instruction that holds the end address of section 9 must be changed to the end of
that range.[^fw1] Section 9 loads late, so each hook must first check that it is ready. The area for those checks is
nearly full, with 98 B left, so the hooks share one. The port's end state would be 38, in place of the OM-5's 34.[^fw1]

### ARM link

The E-M5 III has no caller of ISC channel 30.[^fw1]

The ISC receive call blocks (service code 3). That is not safe to call from the shooting path, so the port uses the
non-blocking form. The non-blocking receive is the dispatcher called with `d0` =
`0x15c00002`. It returns -5 when the mailbox is empty.[^fw2]

The ARM `hhhr` daemon's request is read from its binary.[^fw2]

- Frame index (+8) counts from 0. Index 0 is the reference path, for frame 1 of the shot. It maps the Y pointer at +0,
  about `0x13f000` bytes.
- A nonzero index maps +4 (+`0x40`), about `0x5800` bytes.[^fix1]
- Both mmaps are `PROT_READ`/`MAP_SHARED` (r2=1, r3=1 in the binary), so the ARM only reads that memory.
- An ISC error on the ARM side makes the daemon exit.

### Pool objects

To see which buffers a tripod shot actually uses, we needed to find the in-use bits for each pool.
Their position depends on which of three classes the pool belongs to.[^fw2]

- The base class, used by 40 pools, has its in-use word at +4.
- The bitmap class and the two-block class have it at +64, up to 6 words.[^fix2]

The proof is each class's usage method at vtable +44.[^fw2] Constructors, vtables and methods are in the
[address reference](#address-reference).

## Test ladder

The last build of the port never ran on the camera. It would have sent one request to `hhhr` on channel 30, first with
Wi-Fi off, since a Wi-Fi connection could itself keep the ARM awake. For a second run with Wi-Fi on we also built a
read-only memory viewer into the stock Wi-Fi debug shell, so we could watch from a laptop as we had with Live ND.
Neither run took place.[^pol1]

The tripod memory census in the plan [was done](#camera-results). Still to come were separate trials of jobs 14 to 17,
starting with job 16 on a test pattern without the ARM. After those came motion detection (type 17), a handheld burst,
combining frames into a file, recording the shot and adding a menu entry.[^pol1]

## Camera results

These tests ran on test firmware based on the stock 1.7 software, as steps towards the port. The XF2 shot is
[described above](#the-handheld-shot).

On our E-M5 III the camera's own flash loader put all four OM-5 programs in memory with matching checksums.
Writing them into memory by hand would have meant guessing at the engine's state.[^cam1]

The OM-5 selects a different pool for each method.[^fw1] On the E-M5 III during a tripod
High Res shot all eight tripod buffers were in use, but the snapshots showed no other pool using the space
we wanted for HHHR. That made reuse look practical. The snapshots couldn't tell us which buffers would be
live throughout a handheld shot.[^cam2]

The alignment helper was already installed, but its processor was asleep. With wireless off, the ARM hadn't started.
Turning wireless on left it asleep until we connected a phone with OI.Share.[^cam5] The [power
manager](../hardware/isc-link.md#start-and-stop) accepts requests from two users, Wi-Fi and a general one. The general
one is for the shooting system, which the firmware calls Take. With Wi-Fi off, we asked for power between shots as Take.
The ARM started, we took two ordinary shots with the shutter button and the ARM shut down cleanly when we released it
between shots.[^cam3]

> [!WARNING]
> With Wi-Fi off, the camera powered off after we pinged the sleeping ARM. The camera reset on both shots
> where we sent a Take request during capture, once for power on and once for power off. The records don’t show whether
> either power change took place. Between shots, both requests worked.[^cam5]

## Older bodies

The two older E-M5 bodies cannot take this port, for different reasons.

- **E-M5 II 4.1.** Tripod High Res (40 MP, `pixshift_*`) is native. Our design for HHHR needs the ARM `hhhr` helper and
  jobs 14 to 17, and the E-M5 II has no ARM co-processor at all. Impossible as designed.[^fw3][^inf2]
- **E-M5 (Mark I) 2.3.** It has no pixel-shift code. Impossible.[^fw3]

See also: [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Open questions

For the [XF2 shot](#the-handheld-shot), we would like to know how the picture compares with a single frame and with a
tripod High Res Shot, and how long the combine takes.

The OM-5 1.2 programs remain untested on real frames in the port. The [camera tests](#camera-results) also
left questions about fitting them into the shooting sequence.

- Which buffers would still be in use when the handheld sequence needed the same memory?
- Which OM-5 code sends the stabiliser's handheld High Res command, and with what values? The E-M5 III's
  [stabiliser](../hardware/stabiliser.md#command-set) accepts the same command (16), but its stock main program never
  sends it.[^fw4] Two readers of the Shooting Method setting (prop 7729) are the
  [places to check](#address-reference).
- Does a handheld shot shift the sensor on purpose, or rely on the movement of your hands? The handheld command carries
  an x and a y offset, but we haven't traced what the camera sends.[^fw4]

## Further reading

- [Image engine](../hardware/image-engine.md) explains the engine programs.
- [ARM co-processor](../hardware/arm-coprocessor.md) covers the helper processor and the mailbox.

## Address reference

E-M5 III 1.7 addresses unless the OM-5 is named. Functions are block0 addresses (base `0x60021020`).

| item | address |
|---|---|
| pool select | `0x602bcb39` |
| HHHR module | `0x6067f9xx` to `0x606871xx` |
| API init | `0x6067d37a` |
| API start | `0x6067d39d` |
| API comp | `0x6067d3f0` |
| API term | `0x6067d45b` |
| API query | `0x6067d4c8` |
| API end | `0x6067d527` |

*OM-5 1.2 addresses.*

| item | address |
|---|---|
| proposed HHHR work buffers | `0xb0000000` to `0xc0bc0000` |
| proposed HHHR frames | `0xc4000000` to `0xdb758800` |
| ARM Linux memory, overlapping the end of the work buffers | `0xc0000000` to `0xc2aa0000` |
| flash room in bank 6 | `0x45c86e00` to `0x45d60000` |
| engine RAM gap (296 KB) | `0xa4277140` to `0xa42bf540` |
| section 9 upper (code space) | `0x613d4000` to `0x613fe800` |
| immediate holding the end of section 9 | `0x60045e13`, must become `0x613fe800` |

*Memory and code space on the E-M5 III.*

| item | address |
|---|---|
| ISC send | `0x61205800` |
| ISC receive (blocking) | `0x6120581c` |
| ISC dispatcher (non-blocking receive with `d0` = `0x15c00002`) | `0x61206cfe` |
| `hhhr` daemon mmap arguments (ARM binary) | `0x947c`, `0x9638` |
| prop 7729 readers to check for IS control | `0x6058e07e`, `0x60592ca2` |

*ARM link and open checks.*

| class | constructor | vtable | usage method (vtable +44) | in-use word |
|---|---|---|---|---|
| base (40 pools) | `0x603f8aa6` | `0x6053e698` | `0x603f8fee` | +4 |
| bitmap | `0x603f92dc` | `0x6053e740` | `0x603f934f` | +64 |
| two-block | `0x603f96c6` | `0x6053e778` | `0x603f9732` | +64 |

*Pool object classes.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware.
[^fw2]: Read in the firmware, 2026-11-05.
[^fw3]: Read in the firmware, 2026-11-21.
[^fw4]: Known since 2026-11-06. See [Stabiliser](../hardware/stabiliser.md).
[^fw5]: Read in the firmware, 2026-11-05 and 2026-11-06.
[^fw6]: Read in the OM-5 II 1.1 firmware, 2026-12-07.
[^man1]: OM-5 II instruction manual, High Res Shot section (pp. 245 to 248), read 2026-11-27 and 2026-12-23, in our own words.
[^cam1]: Seen on our E-M5 III using test firmware based on the stock 1.7 software, 2026-11-05.
[^cam2]: Seen on our E-M5 III using test firmware based on the stock 1.7 software, 2026-11-05.
[^cam3]: Seen on our E-M5 III using test firmware based on the stock 1.7 software, 2026-11-06.
[^cam4]: Seen on our E-M5 III using XF2 test firmware, 2026-11-23. One short note of the run.
[^cam5]: Seen on our E-M5 III using test firmware based on the stock 1.7 software, 2026-11-05 and 2026-11-06.
[^inf1]: Read in the firmware for the ids, inferred for the layout.
[^inf2]: Inferred from the firmware, 2026-11-21.
[^pol1]: Port plans and status on 2026-11-13. Work stopped on 2026-11-24.
[^fix1]: Corrected 2026-11-05. See [History](#history).
[^fix2]: Corrected 2026-11-05. See [History](#history).

## History

- 2026-12-29: we said the OM-5 keeps 12 frames. Its handheld pool has room for 12, which doesn't show how many a shot takes.
- 2026-12-29: the buffer table mixed MB and MiB. All its sizes are now in MiB.
- 2026-12-23: the proposed memory layout was given as one range, without saying that part of it falls in the ARM's own
  memory.
- 2026-11-05: an earlier note said frame 0 maps only +4. That was our error, corrected by the build tool's
  build and checked the same day.
- 2026-11-05: an earlier note said all pools use +64. Corrected the same day.

