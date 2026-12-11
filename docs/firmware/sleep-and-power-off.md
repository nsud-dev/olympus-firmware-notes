# Sleep, standby and power-off

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-06.*

The camera saves battery in three steps. After a short idle time the screen dims, after the sleep time it goes to
sleep, and after the auto power-off time it switches off for good, so only the power switch brings it back. This page
follows the E-M5 III from the last button press through each step and back to a running camera, and says what that
means for anyone changing the firmware. Most of it comes from reading the firmware, and camera checks confirmed the main
finding.[^cam2]

It covers the two timers, the standby loop that keeps memory alive, the power-off path, the wake inputs and how the
next start learns why it woke, as well as the Bluetooth power-off standby, the long waits of interval shooting and how
the OM-5 and OM-5 II differ.

Addresses are E-M5 III 1.7 block0 addresses (base `0x60021020`) unless a body is named. The standby and power-off
code runs from the 6 KB fast-memory library at `0x47000800`, copied from block0 at `0x61483000`.

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P5 and 9 other cameras. [All cameras](../bodies/cameras.md).*

## Summary

- **Two timers drive everything.** A sleep timer and a power-off timer live in one small object. Each user action
  restarts them. When the sleep timer runs out the camera asks to sleep. When the power-off timer runs out it asks to
  power off.[^fw1]
- **Sleep is up to 5 minutes of standby and then a real power-off.** The sleep path asks the standby task to wait
  for a wake event with a time-out of 300,000 ms, which is the start value of a variable in the initialised data.
  The camera read the same value.[^fw4][^cam1] A wake within those 5 minutes resumes the running firmware with memory
  kept. After 5 minutes the camera powers off with the wake inputs armed and an alarm set for the rest of the auto
  power-off time. A wake after that is a fresh start of the firmware, with a "woken from sleep" flag.[^fw1][^inf1] A
  button can still turn it back on.[^cam2]
- **Auto power-off finishes at the alarm.** The alarm is set at the moment the camera goes to sleep, and it starts the
  camera at the auto power-off time. The start code sees "alarm after a sleep power-off" and classes it as a deep-sleep
  wake.[^fw1] What it then does is not yet traced.
- **Sleep Off also turns auto power-off off.** With sleep set to Off neither timer is armed, so the camera never turns
  itself off. The manuals say the same thing in their own words.[^fw1][^man1]
- **A quick switch off and on aborts the power-off.** The power-off code checks the wake inputs just before it cuts
  power. If the power switch is already back on, it returns and the camera keeps running. Nothing reloads, which is
  why that does not count as a restart.[^fw1][^inf1]
- **The OM-5 and OM-5 II run the same code.** The sleep object, the power-off reasons, the off-factor table and the
  debug-only standby time-out are the same in both. One shared flag word means different things in the E-M5 III and
  the OM-5 II.[^fw2]

## Settings

A handful of settings decide when the camera sleeps and when it powers off. The table lists them by setting number.
One hidden setting, 667, changes the rules. When it is on, the camera never sleeps and powers off after 5 minutes.

| setting | what it holds | values | default |
|---|---|---|---|
| 32 | sleep time, in seconds | 0 (Off), 60, 180, 300 | 60 |
| 115 | auto power-off time, in minutes | 0 (Off), 5, 30, 60, 240 | 240 |
| 161 | live-view backlight time, in seconds | 8, 30, 60, 255 (hold) | |
| 775 | Quick Sleep mode on or off | 0, 1 | 0 |
| 776 | Quick Sleep backlight time | 3, 5, 8 | |
| 777 | Quick Sleep sleep time, in seconds | 3 to 60 | |
| 667 | forces "no sleep, power off after 5 minutes" when 1. Named `MODE_GUIDE_EXPOSE_ONOFF` in our map | 0, 1 | |
| 1445 | Bluetooth power-off standby time, in seconds | | 43200 (12 hours) |
| 3015 | wake delay after a button or USB power-off, in seconds | | 0 |
| 3016 | `MODE_POWEROFF`, the off factor of the last power-off (property `0xa011`) | see [Off factor](#off-factor) | |
| 15259 | interval power-off step list selector (property `0x5241`) | 0, 1, 2 | |

*Power settings, by setting number. Values from the settings map and the code that reads them.[^fw1][^map1]*

The settings map has guessed names for 3015 and 3016 (`?EXPOSE_AVOPEN_OFFICIAL` and `?EXPOSE_CV_STB`). Both are
wrong. A debug print names 3016 `MODE_POWEROFF`, and the power-off path uses 3015 as a wake delay.[^fw1]

## Timers

The firmware keeps a sleep timer and a power-off timer. Every button press or dial turn restarts them. In normal use
only the sleep timer runs. When it runs out, the camera asks to sleep, unless something is busy, such as a card write,
a connection or a movie.

The sleep timer object (`OlyHfwSleepTimer`) is a 44-byte singleton. It holds a "banned" count, an interval-shooting
flag, the power-off time and the sleep time, each in milliseconds, plus saved copies of both.[^fw1]

- **Sleep time** is setting 32 times 1000. Quick Sleep replaces it with setting 777. A sleep time of 0 becomes 60,001
  ms in one helper, so a zero never arms a zero-length timer.[^fw1]
- **Power-off time** is setting 115 times 60,000.[^fw1]
- Both run on the system's soft timers. Timer 0 is the power-off timer, timer 1 the sleep timer. Timer 31 serves the
  interval-shooting wait.[^fw1]

**Re-arm rule.** Every user action calls the re-arm, which picks one of three cases.[^fw1]

1. If bit `0x100` of the power state word is set, sleep is off and the power-off timer runs for the auto power-off
   time. What sets the bit is open.
2. Otherwise, if setting 667 is 1, sleep is off and the power-off timer runs for 5 minutes.
3. Otherwise the sleep timer runs for the sleep time and the power-off timer is off.

The third case is the normal one. In it the power-off timer never runs while the camera is awake. Auto power-off
happens only through sleep. So with sleep Off, the camera stays on until the battery runs down.[^fw1][^inf1]

**Expiry.** When a timer runs out its handler turns it into a request.[^fw1]

| timer | request | event name | code |
|---|---|---|---|
| sleep | 3 | `EV_SLEEP_REQUEST` | `0x4` |
| sleep, Quick Sleep on | 299 | `EV_SLEEP_REQUEST_SAVING_MODE` | `0x12c` |
| power-off | 2 | `EV_POWER_DOWN_REQUEST` | `0x3` |

*What each timer posts when it runs out.[^fw1]*

The handler first asks six checks. If any says "busy", it restarts the timer and posts nothing. The checks are a
pending media write count, a sleep ban count, the `0x100` state bit, a playback or movie check, a soft-timer query
and one more state query.[^fw1] Two extra checks can upgrade a sleep request to a power-down request.[^fw1] The manuals
list multiple exposure, HDMI, a phone or PC connection and remote shooting as times the camera won't sleep.[^man1] The
mapping of each check to those cases is open.

## Sleep sequence

The sleep request goes through the display layer and down to a small standby routine. The request reaches the menu and display layer (`SubAppStateMisc`), which runs four named steps.[^fw1]

1. **Start sleep** and **ready sleep** prepare the display layer.
2. **Execute sleep** calls the system call "start sleep".
3. **End sleep** asks why the camera woke and acts on it (see [Wake reasons](#wake-reasons)).

The system call goes to the power object (`OlyHfwPower`). Its sleep body runs "sleep for system" in a loop.
It loops again only when a Wi-Fi memory card is busy uploading.[^fw1]

**Sleep for system** registers a key listener and calls the standby system call with a time-out. The time-out comes
from a variable called `ReturnSleep`.[^fw1]

- `ReturnSleep` starts at 300,000 ms (5 minutes). The value sits in an initialised-data section that the boot copies
  from flash.[^fw4] `sdk power_info` on our camera read 300000.[^cam1]
- Only the debug command `sdk api` stores to it in code. The same holds on the OM-5 and OM-5 II.[^fw1][^fw2]

**The standby system call** reads the media setting, tells the storage driver, and sends message 1 with a pointer to
the time-out to the `PWR_STANDBY` task's queue (`QPWRSTANDBY`).[^fw1] The task calls the standby loop.

## Standby loop

The standby routine runs from a tiny on-chip memory. It parks the other two processor cores, puts main memory into a
low-power refresh mode and waits for a button, a card or the clock. A wake in that time picks up where the camera left
off, with everything in memory kept.

The standby loop runs from the fast memory, because main memory is in self-refresh while it waits.[^fw1]

1. **Deadline.** It reads the seconds clock of the always-on block and adds the time-out in whole seconds. It prints
   `pwr standby enter` with that value.
2. **Stop devices.** It calls a set of driver stop functions and posts a stop message to two driver ports. On the E-M5 III it also stores a wake-ignore mask from setting 15259's property into a shared flag byte.
3. **Watchdog.** It sets the watchdog time-out to 1.
4. **Park the other cores.** It sends the park command `0x20001` to CPU1 and CPU2 through the mailbox and waits until
   both report state 6.
5. **Enter standby.** With interrupts locked, it drains the bus, sets the DRAM controller's standby flag, saves one
   controller register to fast memory, requests self-refresh and waits for it, then turns the PLLs off.
6. **Poll.** It loops on three checks, kicking the watchdog each pass.
   - Wake-input pending bits (`+0x50`, five bits) minus the ignore mask, plus input 2 when its level is low.
   - The masked GPIO interrupt status block.
   - The key-line block.

   Any hit sets the result to 0 (woken). Passing the deadline sets it to 1 (timed out).
7. **Exit.** It retrains the memory PHY, restarts the PLLs, leaves self-refresh, wakes CPU1 and CPU2 with `0x20002`,
   restarts the devices and prints `pwr standby return`.

*The register-level steps are in [Memory and storage](../hardware/memory-and-storage.md) and
[Power block](../hardware/power-block.md).*

**The time-out.** The deadline is "now plus the time-out in seconds", and the loop stops when the clock passes it.
With `ReturnSleep` at 300,000 ms the camera stays in standby for 5 minutes, or 300 to 301 seconds by the whole-second
clock.[^fw1][^fw4] Sleep for system then reports "sleep time-out" and the deep-sleep power-off follows. Its alarm is
the auto power-off time minus those 5 minutes, so auto power-off still counts from the start of sleep.[^fw1] With auto
power-off at 5 minutes the alarm would be 0, and the off factor is written as 1 instead of 9.[^fw1]

## Wake reasons

Sleep for system turns the standby result into a sleep wake-up issue (`API_SLP_WUI`).[^fw1]

| result | issue | name |
|---|---|---|
| 0, woken | from the key or event that came in | `KEY` (1), `BATTERY_STATUS` (2), `USB` (5) or `SD_CARD` (6) |
| 1, timed out | 3 | `SLEEP_TIMEOUT` |
| 2 | 2 | `BATTERY_STATUS` |
| 3 | 4 | `ETC` |
| 4 | from the power-on factor | power switch, play key, USB and others |

*Standby results and the issue each becomes.[^fw1]*

**End sleep** acts on the issue.[^fw1]

- `KEY` with the play key wakes into playback. Other keys wake into shooting.
- `SLEEP_TIMEOUT` starts the deep-sleep power-off.
- `USB` goes to its own handler.

## Power-off

A normal power-off waits briefly for the Wi-Fi module, saves the operating time, shuts the remaining parts down and
cuts the power. Just before that it checks the power switch. If the switch is already back on, it stops and the camera
keeps running. The camera also notes why it powered off, such as sleep, button, flat battery, interval shooting or
Bluetooth standby.

Every power-off goes through one function of the power object, "start shut down". It takes a reason
(`API_SHUTDOWN_REASON`) and picks a driver mode, a timed wake and an off factor.[^fw1]

| reason | name | driver mode | timed wake |
|---:|---|---:|---|
| 1 | `BUTTON` | 1 | setting 3015 seconds, normally none |
| 2 | `DAMAGE` | 0 | none |
| 3 | `USB` | 1 | setting 3015 seconds |
| 4 | `DEEP_SLEEP` | 7 | auto power-off time minus `ReturnSleep` |
| 5 | `NOBATTERY` | 4 | none |
| 6 | `FORCE` | 0 | none |
| 7 | `INTERVAL_SHOOTING` | | next frame time minus 10 s |
| 10 | `POWER_SAVING_DEEP_SLEEP` | 7 | auto power-off time minus the Quick Sleep sleep time |
| 11 | `WRITE_BCK` | | 1 second |
| 13 | `EASY_TRANS` | 1 | setting 1445 seconds (12 hours) |

*Power-off reasons and what each sets up. An emergency shut-down uses driver mode 6.[^fw1]*

### Off factor

Before it powers off, the power object writes the reason into setting 3016 (`MODE_POWEROFF`) as an off factor. At
every start it writes 10 there.[^fw1]

| reason | off factor |
|---|---:|
| `DAMAGE` | 10 |
| `USB` | 13 |
| `DEEP_SLEEP` | 9, or 1 when auto power-off is Off |
| `NOBATTERY` | 6 |
| `INTERVAL_SHOOTING` | 7 |
| `POWER_SAVING_DEEP_SLEEP` | 9 |
| `EASY_TRANS` | 19 |
| others | 1 |

*Off factor per power-off reason.[^fw1]*

So off factor 9 means "powered off by the sleep path, with an auto power-off alarm set".

### Driver steps

The power-off driver takes the mode, the timed wake in milliseconds and a list of allowed wake inputs.[^fw1]

1. Clear the cause flags and tell the device layer "powering off".
2. Wait up to about half a second for the Wi-Fi module, then power it down.
3. **Abort check, mode 1 only.** Ask which allowed wake input is already active. If one is, and it is not input 4,
   tell the devices "back on" and return its factor. The camera keeps running.
4. Save the operating time to flash and stop the remaining drivers.
5. If there is a timed wake of at least one second, set alarm A.
6. If setting 3016 is 9, set control bit 9. Otherwise clear it.
7. Shut the IO expander down and enable all five wake inputs.
8. Build the wake mask. Modes 0 and 4 get an empty mask. Other modes get the mask from the list, with input 2 always
   added.
9. Run the final step from fast memory. Lock interrupts, send the power command 75, set control bit 1 (clean
   power-off), write the inverted wake mask to `+0x48`, put the memory PHY in low power, write the power-off key to
   `+0x44`, commit and spin.

Main memory is not put in self-refresh at power-off. Only the PHY goes to low power, and the power then goes.[^fw1]

## Wake inputs

Before the final power-off, the camera arms the inputs that may start it again, and at the next start it combines
what woke it with the note of why it powered off. That is how it tells a wake from sleep from a normal start. The
firmware knows it is a wake, so it returns to shooting or playback without the full start-up screens.

| input | power-on factor | what it is |
|---:|---|---|
| 0 | `0xc` | power switch |
| 1 | `0x100` | open |
| 2 | 0 | always in the wake mask. Probably the key line that wakes the camera from sleep[^inf1] |
| 3 | `0x1506` | card inserted |
| 4 | `0x1229` | open. Skipped by the abort check, so it can be active at power-off. Possibly the Bluetooth module[^inf1] |

*Wake inputs. Factor `0x1223` comes from setting 15259's property and marks Bluetooth power-off standby.[^fw1]*

### Start after a wake

At start the power object combines the power-on factor with the last off factor into a wake kind (`API_WUI`). The
enum order comes from the debug help text, and every mapping below fits it.[^fw1]

| power-on factor | last off factor | wake kind |
|---|---|---|
| alarm | 9 | `SLEEP_DEEP` (13) |
| alarm | 7 | `INTERVAL_SHOOTING` (14) |
| alarm | 19 | `BLE_ALARM` (24) |
| alarm | other | `ALARM` (6) |
| power switch | 9 | `POWER_BUTTON_DEEP_SLEEP` (30) |
| power switch | 7 | `POWER_BUTTON_INTERVAL` (31) |
| power switch | 19 | `BLE_POWER_BUTTON` (22) |
| power switch | other | `POWER_BUTTON` (1) |
| `0x400` | other | `CONNECT_USB` (3) |
| card | other | `SD_CARD` (12) |
| watchdog | | `REBOOT` (5) |

*Power-on factor and last off factor to wake kind. Selected rows.[^fw1]*

The factor `0x400` maps to `CONNECT_USB`, which supports the Atlas reading of `0x400` as the USB cable. The `0x100`
factor of input 1 is therefore not USB.[^fw1][^inf1]

### Control bit 9

The power-off sets control bit 9 when the off factor is 9, which is the sleep path.[^fw1] The boot-area loader reads
bit 9 when OK is held at power-on. If it is set, the loader clears it and boots normally instead of starting the card
updater.[^ext1] So a press of OK that wakes the camera from sleep doesn't start a firmware update.[^inf1]

After the auto power-off alarm, the start code sees that the alarm followed a sleep. It then most likely powers off
again without the buttons armed. From then on only the power switch turns the camera on.

This answers which path sets `0xa011` to 9. The writer is the off-factor
table, reached through a jump table, which is why a scan for direct writes of 9 missed it.[^fw1]

## Bluetooth power-off standby

The manuals' "power-off standby" keeps Bluetooth up while the camera is off, for up to 12 hours.[^man1] In the code it
is the `EASY_TRANS` reason. It powers off in mode 1 with an alarm at setting 1445 (43,200 seconds) and off factor 19.
At the next start, off factor 19 turns each wake into its `BLE_*` kind.[^fw1] Input 4 is excluded from the abort
check, which fits a Bluetooth line that stays active at power-off.[^inf1]

## Interval shooting

Long waits between interval frames use a real power-off with reason `INTERVAL_SHOOTING`. The alarm is set 10 seconds
before the next frame. The start sees "alarm after an interval power-off" and resumes the sequence.[^fw1] So RAM
state, including anything a card mod set up, is gone between frames. Setting 15259 picks one of five step lists for
this path. What each list does is open.[^fw1]

## Restart on request

Reason 11 (`WRITE_BCK`) powers off and sets the alarm one second ahead, so the camera starts again by itself. Its
driver mode is 0, so the power-off has no abort check. It goes ahead even with the power switch on, and the alarm
still starts the camera. Off factor 1 makes the next start an `ALARM` wake. The OM-5 II program has the same case.
The debug shell command `sdk shutdown P1 P2` calls the power object's shut-down method with `P1` and the reason
`P2`, so `sdk shutdown 1 11` asks for this restart.[^fw5] Whether the settings image is saved on this route, and how
the start behaves after an `ALARM` wake, still need a camera check.[^inf1]


## Other cameras

The OM-5 and OM-5 II programs use the same sleep and power-off code. One shared flag means different things in the
E-M5 III program and in the OM-5 and OM-5 II programs.

| | E-M5 III 1.7 | OM-5 1.2 | OM-5 II 1.1 |
|---|---|---|---|
| `ReturnSleep` stored to only by the debug command | yes | yes | yes |
| off-factor table, same values | yes | yes | yes |
| setting number of `MODE_POWEROFF` | 3016 | 3023 | 3025 |
| standby loop reads the shared flag at `0x8ff001a0` | yes, as a wake-ignore mask | no | no |
| meaning of `0x8ff001a0` | wake-ignore mask byte | "damage info ready" halfword | "damage info ready" halfword |

*Sleep and power-off across the three programs.[^fw2]*

On the OM-5 and OM-5 II the `0x8ff001a0` word guards the damage report. On the E-M5 III the standby loop treats it as
a mask of wake inputs to ignore, so code written for one program can't assume the other's meaning.[^fw2]

## Gotchas

These are the points that matter most in use, for anyone running card mods or changing power code. Mods stay loaded
through a sleep shorter than 5 minutes and through a quick off and on. Expect them to reload after a longer sleep and
between long interval frames.

- **Sleep Off disables auto power-off.** The power-off timer runs only in the two special cases of the re-arm rule.
- **Sleep keeps RAM for 5 minutes only.** A wake inside the first 5 minutes resumes with mods and RAM state kept. A
  wake after that is a fresh start, so mods reload and RAM state is gone.[^fw1][^inf1]
- **Standby still drains the battery.** Memory refresh and the wake poll run for those 5 minutes. Only after them is
  the camera truly off.[^inf1]
- **A quick off-on is not a restart.** If the switch is back on before the power-off commits, the camera never powers
  off. This is why card mods stay loaded after a quick off-on.
- **Interval shooting restarts the camera between long gaps.** A mod that tracks an interval sequence has to keep its
  state on the card or in the settings store.
- **Power-off waits for Wi-Fi.** A stuck Wi-Fi module adds up to about half a second.
- **Setting 667 changes the timers.** When it is 1 the camera never sleeps and powers off after 5 minutes. Its map name
  says nothing about power.
- **The shared flag at `0x8ff001a0` differs by program.** See [Other cameras](#other-cameras).

## Debug console

The firmware's `sdk` console has power commands.[^fw1]

- `sdk power_info` prints `ReturnSleep`, the on factor and the off factor.
- `sdk sleep` with `dbg`, `api start`, `api stop`, `api state`, `sleep_api`, `sleep_off` or `charge_sleep`.
- `sdk api <mode> <backlight> <sleep>` sets `ReturnSleep` and the timers.

## Camera checks

The page is read in the firmware and partly confirmed on the camera. The 5-minute standby value, the wake after a short
and a long sleep, and Sleep Off are confirmed. A long sleep ends in a real power-off, and a half-press still wakes the
camera, through a fresh start. The console log of one sleep and the 30-minute auto power-off timing are still to
check. Checks 1 and 4 ran on our E-M5 III using test firmware based on the OM-5 II software, which has the same sleep
code. Checks 3 and 5 ran on the stock 1.7 software.

1. Done. `sdk power_info` read `ReturnSleep` 300000, which matches the initialised-data
   start value.[^cam1][^fw4]
2. Console log across one sleep. Expect `pwr standby enter` with 300 and no `pwr standby return` for 5 minutes.
3. Done, with a card mod loaded. A half-press woke the camera at once after a 1-minute sleep. After
   a 6-minute sleep a half-press also woke it, with no power switch needed. The heat log card mod started a new log
   at that wake and kept one log through the 1-minute wake. That fits a real power-off with the buttons armed as
   wake inputs, then a fresh start on the half-press. To the user the two wakes look the same.[^cam2][^inf2]
4. Done. Auto power-off at 30 minutes works. The camera powered itself off as set. The exact time after the last action was not logged.[^cam3]
5. Done. With Sleep Off the camera stayed on for the full 10 minutes.[^cam2]

## Open questions

- What the start code does after a `SLEEP_DEEP` alarm wake. It most likely powers off again with no key wake.
- What sets bit `0x100` of the power state word.
- Which of the six expiry checks matches each manual case.
- What wake inputs 1 and 4 are wired to.
- What the five interval step lists do.
- Charge sleep. A second entry to the sleep body waits on a semaphore instead of the standby loop. The name suggests USB charging while off.

## Further reading

- [Power and watchdog block](../hardware/power-block.md)
- Battery and performance

## Address reference

| what | address |
|---|---|
| sleep timer singleton, busy byte | `0x61e9bc9c`, `0x61e9bc98` |
| sleep time helper, power-off time helper | `0x60874d3a`, `0x60874d2a` |
| Quick Sleep time | `0x607c3a5d` |
| soft timer set, timer 0 and 1 starters | `0x6031266c`, `0x608750ac`, `0x608750d1` |
| re-arm | `0x6087517e` |
| timer expiry handler | `0x60874dd4` |
| event name table | `0x60aa96e8` |
| power state word, getter | `0xa263baf4`, `0x6031275e` |
| sleep steps start, ready, execute, end | `0x60c769eb`, `0x60c76a13`, `0x60c76a3d`, `0x60c76a67` |
| start deep-sleep power-off, start power-off, execute power-off | `0x60c76337`, `0x60c76235`, `0x60c763fe` |
| "start sleep" system call, power object start sleep, sleep body | `0x6080c7e6`, `0x608062d9`, `0x608065da` |
| charge sleep entry, suspected-sleep wait | `0x60805993`, `0x6080640c` |
| sleep for system, judge wake issue | `0x6080643d`, `0x60806347` |
| `ReturnSleep`, its setter, debug caller | `0x61e9b548`, `0x60805858`, `0x6080b555` |
| standby system call, power-off system call, power-on factor | `0x6031231f`, `0x603123da`, `0x60312462` |
| power-on factor word | `0xa2652ccc` |
| `PWR_STANDBY` task | `0x6005f871` |
| standby loop (fast memory) | `0x470008fa` |
| park and wake CPU1, CPU2 | `0x47000829`, `0x47000880` |
| standby enter, standby exit | `0x47000caf`, `0x470008d9` |
| wake poll, key-line poll | `0x470011b7`, `0x470011a7` |
| wake-ignore mask byte (E-M5 III), its writer | `0x8ff001a0`, `0x601222a1` |
| start shut down, reason table | `0x60806051`, `0x60ad2c44` |
| off factor writer, its table, start-up writer | `0x60805861`, `0x60ad2c10`, `0x60805810` |
| wake kind decision, wake kind variable | `0x608055f0`, `0x61e9b560` |
| power-off driver | `0x6005f203` |
| abort check, wake mask builder, factor table | `0x60121fa1`, `0x6012202f`, `0xa2652f40` |
| control bit 9 setter | `0x6006423a` |
| final power-off (fast memory), PHY low power | `0x47000afa`, `0x47000eab` |
| interval next-frame time | `0x60310cd5` |
| OM-5 `ReturnSleep`, its setter, debug caller | `0x61e4349c`, `0x6089712d`, `0x6089d086` (OM-5) |
| OM-5 II `ReturnSleep`, its setter, debug caller | `0x61e43ccc`, `0x608976bd`, `0x6089d832` (OM-5 II) |
| OM-5 II off factor writer, its table | `0x608976c6`, `0x60b7e138` (OM-5 II) |
| OM-5 II damage-info flag users | `0x60024476` to `0x6002453a` (OM-5 II) |

*Functions, tables and variables used on this page.*

## Sources and dates

[^fw1]: Read in the firmware, 2026-11-30. E-M5 III 1.7 block0 and its fast-memory library, disassembled with
    mn10300-elf objdump.
[^fw2]: Read in the firmware, 2026-11-30. OM-5 1.2 and OM-5 II 1.1 RAM images, compared with the E-M5 III.
[^inf1]: Inferred, 2026-11-30.
[^fw5]: Read in the firmware, 2026-12-10. E-M5 III 1.7 shut-down entry `0x60806051` and shell command
    `0x6080b34d`; OM-5 II 1.1 entry `0x60897fba`, case table `0x60b7e16c`.
[^map1]: Settings map of the E-M5 III and OM-5, read 2026-11-30.
[^man1]: From the E-M5 III, OM-5 II and OM-1 instruction manuals, read 2026-11-30, in our own words.
[^fw4]: Read in the firmware, 2026-11-30. Initialised-data section at flash `0x409af000`, copied to `0x61e8b540`.
[^cam2]: Seen on our E-M5 III with the stock 1.7 firmware and the card mod loader, 2026-12-06, from notes and the heat
    log files of three power-ons.
[^cam3]: Seen on our E-M5 III using test firmware, 2026-12-09, auto power-off set to 30
    minutes.
[^inf2]: Inferred 2026-12-06 from the heat log: its file number counts power-ons, and the 6-minute wake began a new
    number while the 1-minute wake did not.
[^cam1]: Seen on our E-M5 III using test firmware, 2026-11-30, `sdk power_info` in the Wi-Fi shell.
[^ext1]: Read in a dump of our camera's boot area, 2026-11-23.

See also: [Power block](../hardware/power-block.md), [Memory and storage](../hardware/memory-and-storage.md),
Battery and performance.

## History

- The first version of this page said sleep powers off within a second, because it took `ReturnSleep` to start at 0.
  It starts at 5 minutes, and the camera confirmed it the same day.

- Earlier power-block notes said the power-off puts main memory in self-refresh. It only puts the memory PHY in low
  power. Self-refresh happens in standby.
- The settings map's names for settings 3015 and 3016 were guesses. 3016 is `MODE_POWEROFF`.
- The maintenance notes list `0x8ff001a0` as the damage flag. That holds for the OM-5 and OM-5 II only.


### Sleep and power in the decompile (2026-12-06)
- [code] Sleep timer keeps last-seen times at 0x61e9bc94 (sleep ms) and 0x61e9bc90 (power-off ms); 0x608753b2 reacts to settings 0xcb3, 0x20, 0x73. 0x60876549 picks SLEEP PATTERN 0/1/2/0xff (0xff when 0x607c9c1c and 0x607c9cc2 both hold; uses setting 0x273c = 2/3).
- [code] 0x60c5fa50 checkBootService... writes the boot reason (3/4/5/6/0xc) to 0x621de5f0 from battery, temperature and HDMI state.
- [code] 0x60805810 OlyHfwPower::writeStartupOffFactor sets 0xbc8 = 10 and 0x11a8 = 1 then saves; 0x60806c45 probably the Wi-Fi card busy check (EyeFi state == 4). DevPower singleton 0x61e99b80; 0x61e99b7c gates USB-storage mount.
