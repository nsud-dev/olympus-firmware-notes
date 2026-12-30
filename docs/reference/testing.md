# Testing

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

In November one of our test builds gave a black screen on the camera. A driver we had added kept its working data in what
looked like an unused gap, but the gap was inside the program code the camera keeps loaded all the time.[^cam1] The
camera found that fault, not our tests. Afterwards we added a check to the emulator that watches for any write into that
code. It fails the broken build, and it passes both the repaired build and the official firmware.[^emu1]

Checks like this can stop us making the same mistake twice, and they show when a change to
one feature has broken another. They can't tell us that a build is safe, so each feature also has a list of things only a
run on the camera can show.

This page describes the tests as they stood on 6 December 2026. The test suite itself isn't published.

## Summary

- One command runs every test the computer has the files and tools for. It reports the others as skipped, with the
  reason.[^fw1]
- A separate check looks for changes to the code behind heat protection, battery judgement, power-off, sleep and the
  watchdog. It works from a list of 81 protected entries.[^fw1]
- We test the checks too. Each one gets inputs we broke on purpose, which it must reject, and clean ones it must
  accept.[^fw1]
- The full run on 6 December had 17 passes, no failures and three skips.[^fw2]
- The emulator has no sensor and doesn't start the camera the way the hardware does. A build can pass there and still
  fail on the camera.

## What each kind of test needs

The quick tests need no firmware, so they run on every change we push. The rest need the official firmware file, which we
never upload, and run on machines that have it.

| tier | what it checks | needs |
|---|---|---|
| quick | file hygiene, the list of features, unit tests of our file and card-mod tools, the safety rules on our sources and patch lists, the origin of stored builds, the network's image-engine programs | any computer |
| stock | each stored build can be rebuilt from the official firmware and leaves the protected code alone. The protected list is generated again and compared | the official firmware file |
| tool | each card mod rebuilds to the same bytes, and the safety check catches broken firmware and code. The C kit's own tests | the MN10300 assembler tools, and the C kit's compiler and simulator |
| emulator | the pre-flash check's self-test, card mods under their loader, and the display mods | [om-emu](../tools/om-emu.md) with our patches |
| package | every package handed over for a camera test is complete, intact and passes the safety check | the shared project folder |

*The five tiers and what each needs, 6 December 2026.[^fw1]*

Every feature and card mod has a row in an inventory, naming its tests and what only the camera can show. Adding a
feature without a row fails a test of its own. In a full run we can also count a skipped test as a failure, so a missing
tool doesn't pass unnoticed.[^fw1]

## Protected paths

The camera watches the temperature of its sensor and battery and stops shooting when they get too hot. It judges the
battery level and turns itself off at the end of a charge. A watchdog can restart it after some hangs. None of our changes
may weaken any of this, so we keep a list of the code and memory that does the work. [Heat and battery
limits](../hardware/thermal.md) explains the heat side.

The entries come from the address tables on our heat, power and sleep pages. Each function's end is taken from the symbol
table, and where we could match the function in the OM-5 II its address there is listed too. An entry has one of three
policies.[^fw1]

| policy | meaning |
|---|---|
| protect | no changed byte, and no call, jump or pointer from our code |
| read | no changed byte, and calling it is fine (state getters, the A/D read, the release check, the noise-reduction decision) |
| nostore | memory our code may read but never write (heat state, saved state, power state word, sleep time) |

*Policies in the protected list.[^fw1]*

A heat logger, for example, may read the sensor temperature but may not write to the heat state.

### Protected-paths guard

The check, which we call the guard, reads four kinds of input.

| input | method |
|---|---|
| firmware | decode the container, expand compressed sections, compare the main program byte for byte with the closest stock image, map each changed byte to an address, disassemble each changed run |
| card mod | scan every 32-bit value at every byte offset for pointers into protected code or data, disassemble the image for calls, jumps and stores, track address registers loaded with constants in straight-line code |
| patch lists | check every byte a patch list would change |
| scripts | search sources and card scripts for console commands that force a heat state or stop the watchdog |

*What the guard reads and how.[^fw1]*

A few changes inside protected ranges were made on purpose. Each is written down with its reason and source, and the
guard prints it on every run so that nobody forgets it's there.[^fw1]

## Testing the checks

A check that has never failed might not be checking anything. The guard's self-test feeds it 23 cases. It must reject
each deliberately broken one and accept each clean one, so a check that rejects everything is caught too.

| case | expected |
|---|---|
| patch site in the heat check, in the °C table, in the off-factor writer, overlapping a protected function | fail |
| pointer to the heat save routine or the power-off driver in a card mod | fail |
| call into the power-off driver, absolute store to the heat state, store through a register loaded with the power state word | fail |
| one flipped byte in the heat debounce, the final power-off, the battery thresholds or the sleep timer | fail |
| `ccdtemp lock`, `ccdtemp int-end`, `wdt off` in a card script | fail |
| print-only `ccdtemp all-st`, read of the heat state with a call to its getter, unrelated patches and pointers, an allowed change | pass |

*Guard self-test cases.[^fw1]*

It proved useful on its first run. The guard missed a write made through an address register, and we fixed that the same
day.[^fw1]

## Reproducible builds

If the same source always gives the same file, we can rebuild a card mod and know whether it's the one that ran on the
camera. The suite rebuilds each mod from source and compares it, byte for byte, with the recorded file. It does the same
for stored firmware builds, which we keep as lists of differences from the official file.[^fw1]

## Pre-flash check

Before we hand over a firmware build for a camera test, a separate pre-flash check looks at the container and its
checksums, the start-up code, how sections load at power-on, memory that belongs to other features, and the address of
everything our code touches. Our private set-up also runs the build in the emulator, through the menus, a shot and
playback. A build that fails either part is not handed over.

The check has its own self-test, with builds we broke on purpose and builds that once failed on a camera. It must still
catch every one. The public `preflash-mn103` has a smaller set of checks, for builds of the stock E-M5 III 1.7 firmware
only, and no emulator run.

## Results on 6 December

We ran the suite twice that day. The first run left out the emulator and became the baseline. The counts differ a little
between the runs, so each has its own table.

| check | result |
|---|---|
| stored builds | 179 read correctly. 154 trace back to stock with full records, and 25 have a known gap |
| card-mod rebuilds | 18 rebuilt. 16 equal the file that ran on the camera. Two match no file in our notes |
| network player programs | every case bit-exact in our image-engine simulator |
| guard on sources | 4,206 files, no forbidden console command |
| guard on patch lists | 262 sites, none in a protected range |
| guard on packages | 123 packages, every card mod clean, every firmware clean or explained |

*The first run, without the emulator.[^fw1]*

The second run, that evening, included the emulator. The C kit's two tests were skipped because its compiler and simulator
weren't installed there, and the training export check because it needs the training library.[^fw2]

| check | result |
|---|---|
| pre-flash self-test | 30 broken or known-bad builds, each caught by the check meant to catch it. Stock passes |
| card mods in the emulator | the heat and battery logger, the histogram and the display mods start under their loaders and write their files |
| card-mod rebuilds | 18 rebuilt, all equal to the recorded files. The list of recorded files had been brought up to date since the first run |
| stored builds | 180 rebuilt and checked, no unexplained change to a protected byte |
| guard on packages | 119 packages, all clean or explained |

*The full run, with the emulator.[^fw2]*

## Limits

An emulator pass can miss a fault that stops the camera from starting. One of our November builds restarted over and over
at power-on, because it used a part of the program before the camera had finished loading it. The same build had passed
the emulator, which doesn't load the sections the way the camera does.[^cam2]

Our emulator set-up on 6 December also had no sensor, no lens, and no real timing for the image engine or the flash. A change
in code that the emulator never runs stays untested, and so does anything about speed, such as how often detection can
run. [What om-emu can do](../tools/om-emu.md) has the current limits.

Camera runs follow a written procedure that includes a way back to the official firmware. We write down the result
before starting the next build. The way back has limits of its own, which are on [Recovery](../firmware/recovery.md).

## Further reading

- [Heat and battery limits](../hardware/thermal.md) explains the heat protection that the tests guard.
- [What om-emu can do](../tools/om-emu.md) says what an emulator run covers on each body.
- [om-emu additions](../tools/om-emu-additions.md) has the write check from the start of this page.
- [Failure patterns](failure-patterns.md) lists the camera failures behind many of these checks.

## Sources and dates

[^fw1]: Our test suite, written and run on 2026-12-06. The suite isn't published.
[^fw2]: Full run with the emulator tier, 2026-12-06 evening.
[^cam1]: Seen on our E-M5 III using XF2 test firmware. See [the code-write check](../tools/om-emu-additions.md).
[^cam2]: Seen on our E-M5 III using test firmware, 2026-11-19. Our test firmware is based on the stock 1.7 software.
[^emu1]: Seen in om-emu with our patches, 2026-11-23, on the broken build, its repair, and stock E-M5 III 1.7 and OM-5 II
    1.1.

## History

- 2026-12-29: we wrote that the watchdog restarts the camera if it hangs. Some hangs leave the watchdog running, so that
  was too broad. We also gave the pre-flash check a count of 18, which didn't match its own list.
- Added the full run with the emulator tier (2026-12-06).
- First version.

