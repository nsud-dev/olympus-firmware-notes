# Testing

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-06.*

A camera is not a phone app. A bad change can stop it from starting, drain the battery or let it run too hot. We want
each change to be boring by the time it reaches a camera. So every change we make to the camera's firmware goes through
the same automated tests before it reaches a camera, and a computer does most of the checking. The tests also keep old
features working. When one change breaks another feature, a test should say so before anyone flashes it.

This page describes the test runner, the five test tiers, the guard that keeps our changes away from the camera's heat
protection, battery checks, power-off and watchdog, the self-tests that prove each check works, and the results of the
first runs. [Heat and battery limits](../hardware/thermal.md) explains the heat protection that the tests guard.

The small numbers after a fact link to [Sources and dates](#sources-and-dates), which say how the fact is known and when.
On the notes site the number's colour shows the evidence: green = seen on our camera, blue = read in the firmware,
grey = inferred or seen in an emulator.

## Summary

- **One runner.** It reads a registry of tests, finds the tools and files each one needs, and skips with a reason what
  it can't run. One command runs all of them and writes a report.[^fw1]
- **Five tiers.** Tests sit in five tiers by what they need: quick, stock, tool, emulator and package.
- **Protected paths.** A guard checks firmware builds, card mods, patch-site lists and scripts against 81 protected
  entries for the heat monitor, the battery judge, power-off, sleep and the watchdog.[^fw1]
- **Every check is tested.** Each guard check has mutants that must fail and clean twins that must pass. Card mods are
  rebuilt from source and compared byte for byte with recorded hashes.
- **Camera-only checks.** Tests on a computer can't show everything. Each feature lists what only a run on the camera
  can show.

## Tiers

The tests are arranged in layers. Each layer catches a different kind of mistake and needs different tools. The quick
layer runs on every change we push. The other layers run on our build computer, because the official firmware is never
uploaded anywhere.

| layer | what it checks | needs |
|---|---|---|
| quick | file hygiene, unit tests of our tools, the safety rules on our sources, the image-engine programs | any computer |
| stock | each stored build can be rebuilt exactly and leaves the protected code untouched | the official firmware file |
| tool | each card mod rebuilds to the same bytes, our code makes no calls into protected code | the MN10300 assembler tools |
| emulator | the firmware starts, menus work, card mods load and run | an MN10300 system emulator |
| package | every package handed over for a camera test is complete, intact and safe | the shared project folder |

*The five test tiers and what each needs.*

The registry places each test in one tier.

| tier | tests |
|---|---|
| quick | repository hygiene, inventory, unit tests of the delta, container and card-mod tools, guard on sources and patch-site lists, guard self-test, stored-build provenance, NN player kernels |
| stock | every stored build rebuilt from its delta and guarded, protected table regenerated and compared |
| tool | card mods rebuilt and compared, guard self-test with firmware and code mutants, C kit packer and self-test |
| emulator | pre-flash self-test, card mods under the loader, display mods |
| package | every package in the project folder audited |

*The tests in each tier.[^fw1]*

## Runner and registry

One runner runs every test. The runner is `tests/run_all.py`. It reads `tests/registry.toml`. Each entry gives an id, the feature it protects,
a tier, the resources it needs, a shell command and the output lines it must print.

A small resolver finds resources. It reads environment variables first, then the usual places. Resources are the
stock firmware files, the unpacked main program, the MN10300 binutils, the C kit compiler and simulator, and the
emulator. A test whose resource is missing is reported as SKIP with the reason. `--strict` turns a SKIP into a failure.

The runner writes a Markdown report, a JSON report and a JUnit file. The quick tier runs in continuous integration on
every push and pull request. No firmware is used there.

An inventory file lists every feature folder and every card mod. Each row names its tests and what only the camera can
show. A new folder without a row fails the inventory test.

## Protected paths

The camera protects itself. It watches the sensor and battery temperature and stops shooting when they get too hot.
It judges the battery level and turns itself off at the end of a charge. A watchdog restarts it if it hangs. None of
our changes may weaken any of this. So we keep a list of the code and memory that does this work. The list covers the
heat monitor, the battery judge, power-off, sleep and the watchdog. It has 81 entries.[^fw1]

A safety check then looks at every change in four ways. It compares each firmware build with the official one, reads
each card mod, reads each list of patch sites and reads our scripts. Reading a temperature is allowed. A heat logger
needs to read the sensor temperature, and that is safe. A few changes inside the list were made on purpose. Each one is
written down with its reason and the research behind it, and the check prints those every time, so they never become
invisible.

### Protected-paths guard

The protected list comes from the address tables of the heat, power and sleep pages. A generator adds each function's
end from the symbol table and its OM-5 II twin from the cross-body function families.

| policy | meaning |
|---|---|
| protect | no changed byte, and no call, jump or pointer from our code |
| read | no changed byte, and calling it is fine (state getters, the A/D read, the release check, the noise-reduction decision) |
| nostore | memory our code may read but never write (heat state, saved state, power state word, sleep time) |

*Policies in the protected list.[^fw1]*

The guard has four modes.

| mode | method |
|---|---|
| firmware | decode the container, expand compressed sections, compare the main program byte for byte with the closest stock image, map each changed byte to an address, disassemble each changed run |
| card mod | scan every 32-bit value at every byte offset for pointers into protected code or data, disassemble the image for calls, jumps and stores, track address registers loaded with constants in straight-line code |
| patch sites | read every `sites` list in any JSON spec, check every patched byte |
| scripts | search sources and card scripts for console commands that force a heat state or stop the watchdog |

*The four modes of the guard.[^fw1]*

Changes made on purpose inside a protected range sit in an allow file with a reason and a source. The guard prints them
as notes on every run.

## Self-tests

A check that never fails proves nothing. So each check has a self-test. It builds broken inputs on purpose, such as a
patched byte of the heat check, a call to the power-off routine, a write to the heat state or a flipped byte in the
battery thresholds, and the check must catch each of them. It also feeds the check clean inputs that must pass, so a
check that fails everything is caught too.

The guard self-test has 23 cases. Each mutant must fail and each clean twin must pass.

| case | expected |
|---|---|
| patch site in the heat check, in the °C table, in the off-factor writer, overlapping a protected function | fail |
| pointer to the heat save routine or the power-off driver in a card mod | fail |
| call into the power-off driver, absolute store to the heat state, store through a register loaded with the power state word | fail |
| one flipped byte in the heat debounce, the final power-off, the battery thresholds or the sleep timer | fail |
| `ccdtemp lock`, `ccdtemp int-end`, `wdt off` in a card script | fail |
| print-only `ccdtemp all-st`, read of the heat state with a call to its getter, unrelated patches and pointers, an allowed change | pass |

*Guard self-test cases.[^fw1]*

The first run found that the guard missed a store through an address register. The register tracker matched the
mnemonic twice. It was fixed the same day.[^fw1]

## Reproducible builds

Every card mod is built from source by a script. If the same source always gives the same file, anyone can rebuild the
exact file that ran on the camera and compare it. So the test suite rebuilds each card mod and compares it, byte for
byte, with the recorded result.

## Pre-flash check

Before any firmware build is handed over, a pre-flash check runs 18 checks on it. They cover the container and its
checksums, the start-up code, how sections load at power-on, memory that belongs to other features, and the address of
everything our code touches. The build also starts in an emulator and runs through the menus, a shot and playback. A
build that fails is not handed over.

The pre-flash check has its own self-test with deliberately broken builds. It also keeps every build that once failed
on a camera, and it must still catch each of them.

## Results of the first run

The first run is the baseline for later runs. It shows how much of our earlier work could be traced back to stock and
rebuilt exactly.[^fw1]

| check | result |
|---|---|
| stored builds | 179 deltas parse. 154 are fully traceable to stock and documented. 25 have a known gap. |
| card-mod rebuilds | 18 mods rebuilt. 16 equal the file that ran on the camera. Two rebuild to files no note records. |
| NN player kernels | every case bit-exact in the strict engine simulator |
| guard on sources | 4,206 files, no forbidden console command |
| guard on patch-site lists | 262 sites, none in a protected range |
| guard on packages | 123 packages, every card mod clean, every firmware clean or explained |

*Results of the first run.[^fw1]*

## Results of the full run

The second run on the same day included the emulator tier.[^fw2] It gave 17 passes, no failures and three skips. The C kit
tests were skipped because they need the kit's own compiler and simulator. The training export check was skipped because it needs
the training library.

| check | result |
|---|---|
| pre-flash self-test | 30 mutants and known-bad builds, each caught by the check meant to catch it. Stock passes. |
| card mods in the emulator | the heat and battery logger, the histogram and the display mods start under their loaders and write their files |
| card-mod rebuilds | 18 mods rebuilt, all equal to the recorded files |
| stored builds | 180 deltas rebuilt and guarded, no protected byte changed |
| guard on packages | 119 packages, all clean or explained |

*Results of the full run with the emulator tier.[^fw2]*

## Limits

An emulator doesn't model everything. So each feature in the test list also names what only a camera run can show,
such as how fast detection runs. Camera runs follow a written procedure with a way back to the official firmware. The
result is written down before the next build starts.

The emulator has no sensor, lens, image engine timing or flash timing. Section loading at power-on is only partly
modelled. Patch sites that the emulator never runs stay untested there. These are listed per feature in the inventory
and left to camera runs.

## Further reading

- [Heat and battery limits](../hardware/thermal.md) explains the heat protection that the tests guard.
- [Recovery](../firmware/recovery.md) covers the way back to the official firmware.

## Address reference

| what | where |
|---|---|
| protected list (seed and generated) | `tests/safety/protected-seed.csv`, `tests/safety/protected.csv` |
| explained changes | `tests/safety/allow.csv` |

*Where the protected list and the allow file live.*

## Sources and dates

[^fw1]: Our test suite, written and run on 2026-12-06 in the features repository, `tests/`.
[^fw2]: Full run with the emulator tier, 2026-12-06 evening, report in the project files.

## History

- First version.
- Added the full run with the emulator tier (2026-12-06).

