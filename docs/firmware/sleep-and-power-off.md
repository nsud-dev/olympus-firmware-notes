# Sleep, standby and power-off

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

Left alone, the camera dims its screen and goes to sleep. With Auto Power Off set to 30 minutes or longer, the
code shows two switch-offs.[^fw1][^fw6]

- **After 5 minutes of sleep**, the camera switches off. A half-press of the shutter button can still start the camera.
- **At the Auto Power Off time**, counted from the start of sleep. An alarm starts the camera briefly so that it can switch
  off again, and this time the half-press isn't armed.

So what the longer setting buys is time in which a half-press still works. On our camera one worked 6 minutes into
sleep.[^cam2] We haven't tried one after the alarm.

## Summary

| time | what the camera does | what brings it back | memory |
|---|---|---|---|
| backlight time after the last touch | dims the screen | | kept |
| sleep time after the last touch, 1 minute by default | sleeps, in a low-power standby | a button, a card or the power switch | kept |
| 5 minutes after sleep began | switches off, with the half-press still armed | a half-press, a card going in or the power switch, each through a fresh start | lost |
| Auto Power Off time after sleep began, 4 hours by default | an alarm starts it briefly so that it can switch off for good, by the code | the power switch, going by a manual for another model. The code we read doesn't explain how | lost |

*An E-M5 III left alone with Sleep and Auto Power Off on.[^fw1][^map1][^cam2][^fw6][^man2]*

On the camera we have seen a half-press wake it 1 minute and 6 minutes into sleep. The rest is read in the firmware,
apart from the power switch in the last row, which [After the auto power-off alarm](#after-the-auto-power-off-alarm)
explains. After the switch-off at 5 minutes, other buttons may not wake the camera, so use the half-press or the power
switch. After the alarm, by the code, the half-press isn't armed either.[^fw6]

- Two Auto Power Off settings differ from that table. At 5 minutes the last two rows happen together, so the camera goes
  straight to the final power-off and the last row applies. At Off there is no alarm, so the half-press stays
  available.[^fw6]
- Setting Sleep to Off also disables auto power-off, so the camera never turns itself off. The manuals say the same
  thing in their own words.[^fw1][^man1] Quick Sleep, a separate setting with shorter times, has to be off too. It is
  off by default.[^fw6][^map1]
- By the code, a quick switch off and on doesn't restart the camera. If the power switch is already back on when the power-off code
  makes its last check, the camera keeps running with memory kept.[^fw1][^inf1]
- Long gaps in an interval sequence are real power-offs, so memory is lost between those frames.[^fw1]
- The OM-5 and OM-5 II run the same sleep and power-off code, apart from one shared flag. See
  [Other cameras](#other-cameras).[^fw2]

Addresses are E-M5 III 1.7 block0 addresses (base `0x60021020`) unless a body is named. The standby and power-off
code runs from the 6 KB fast-memory library at `0x47000800`, copied from block0 at `0x61483000`.

## Settings

Settings 32 and 115 are the Sleep and Auto Power Off menu items.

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
| 3015 | wake delay after a power-off whose reason sets no time of its own, in seconds | | 0 |
| 3016 | `MODE_POWEROFF`, the off factor of the last power-off (property `0xa011`) | see [Off factor](#off-factor) | |
| 4520 | set to 1 at every start and to 0 when the off factor is written | 0, 1 | |
| 15259 | how the power switch is read (property `0x5241`). At 0 it is wake input 0. At 1 and 2 it is factor `0x1223`, with opposite polarity | 0, 1, 2 | |

*Power settings, by setting number. Values from the settings map and the code that reads them.[^fw1][^fw6][^map1]*

The settings map has guessed names for 3015 and 3016 (`?EXPOSE_AVOPEN_OFFICIAL` and `?EXPOSE_CV_STB`). Both are
wrong. A debug print names 3016 `MODE_POWEROFF`, and the power-off path uses 3015 as a wake delay.[^fw1]

## Timers

The firmware has a sleep timer and a power-off timer. Every button press or dial turn restarts them. In normal use only
the sleep timer runs. When it runs out, the camera asks to sleep, unless something is busy, such as a card write, a
connection or a movie.[^fw1]

The sleep timer object (`OlyHfwSleepTimer`) is a 44-byte singleton. It holds a "banned" count, an interval-shooting
flag, the power-off time and the sleep time, each in milliseconds, plus saved copies of both.[^fw1]

- **Sleep time** is setting 32 times 1000. Quick Sleep replaces it with setting 777. A sleep time of 0 becomes 60,001
  ms in one helper, so a zero never arms a zero-length timer.[^fw1]
- **Power-off time** is setting 115 times 60,000.[^fw1]
- Both run on the system's soft timers. Timer 0 is the power-off timer, timer 1 the sleep timer. Timer 31 serves the
  interval-shooting wait.[^fw1]

**Re-arm rule.** Every user action calls the re-arm. If Sleep is Off and Quick Sleep is off too, or if sleep is banned,
it stops both timers and does nothing more.[^fw6] Otherwise it picks one of three cases.[^fw1]

1. If bit `0x100` of the power state word is set, sleep is off and the power-off timer runs for the auto power-off
   time. What sets the bit is open.
2. Otherwise, if setting 667 is 1, sleep is off and the power-off timer runs for 5 minutes.
3. Otherwise the sleep timer runs for the sleep time and the power-off timer is off.

The third case is the normal one, and in it the power-off timer never runs while the camera is awake. Auto power-off
happens only through sleep. So with Sleep Off the camera stays on until the battery runs down.[^fw1][^inf1]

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

The sleep request reaches the menu and display layer (`SubAppStateMisc`), which runs four named steps.[^fw1]

1. **Start sleep** and **ready sleep** prepare the display layer.
2. **Execute sleep** calls the system call "start sleep".
3. **End sleep** asks why the camera woke and acts on it (see [Wake reasons](#wake-reasons)).

The system call goes to the power object (`OlyHfwPower`). Its sleep body runs "sleep for system" in a loop.
It loops again only when a Wi-Fi memory card is busy uploading.[^fw1]

**Sleep for system** registers a key listener and calls the standby system call with a time-out. The time-out comes
from a variable called `ReturnSleep`.[^fw1]

- `ReturnSleep` starts at 300,000 ms (5 minutes). The value sits in an initialised-data section that the boot copies
  from flash.[^fw4] `sdk power_info` read 300000 on our E-M5 III using XF2 test firmware.[^cam1]
- Only the debug command `sdk api` stores to it in code. The same holds on the OM-5 and OM-5 II.[^fw1][^fw2]

**The standby system call** reads the media setting, tells the storage driver, and sends message 1 with a pointer to
the time-out to the `PWR_STANDBY` task's queue (`QPWRSTANDBY`).[^fw1] The task calls the standby loop.

## Standby loop

In standby the camera parks the other two processor cores, puts main memory into self-refresh and waits for a button, a
card or the clock. A wake in that time picks up where the camera left off, with everything in memory kept. The loop runs
from the small on-chip fast memory, because main memory can't be used while it refreshes itself.[^fw1]

1. **Deadline.** It reads the seconds clock of the always-on block and adds the time-out in whole seconds. It prints
   `pwr standby enter` with that value.
2. **Stop devices.** It calls a set of driver stop functions and posts a stop message to two driver ports. On the
   E-M5 III it also stores a wake-ignore mask in a shared flag byte. The mask is 1, which ignores input 0, when setting
   15259 isn't 0.[^fw6]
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
the auto power-off time minus those 5 minutes, so auto power-off counts from the start of sleep.[^fw1] Two settings are
special.[^fw6]

- **Auto Power Off at 5 minutes** leaves 0 for the alarm. The driver mode is then 0 instead of 7, no wake inputs are
  asked for, and the off factor is 1 instead of 9.
- **Auto Power Off at Off** gives a negative time, which becomes "no alarm". The mode stays 7 with the wake inputs armed,
  and the off factor stays 9.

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

**End sleep** acts on the issue.[^fw6]

- If the power switch is Off by then, it starts an ordinary power-off, whatever the issue.
- `SLEEP_TIMEOUT` starts the deep-sleep power-off.
- `KEY` with the play key wakes into playback.
- Everything else, USB included, wakes into shooting.

## Power-off

A normal power-off waits for the Bluetooth code to finish, saves the operating time, shuts the remaining parts down and
cuts the power. If you switched it off yourself and the switch is already back on, it keeps running instead. The camera
also notes why it powered off, such as sleep, button, flat battery, interval shooting or Bluetooth standby.

Every power-off goes through one function of the power object, "start shut down". It takes a reason
(`API_SHUTDOWN_REASON`) and picks a driver mode, a timed wake and an off factor.[^fw1]

| reason | name | driver mode | timed wake |
|---:|---|---:|---|
| 1 | `BUTTON` | 1 | setting 3015 seconds |
| 2 | `DAMAGE` | 0 | setting 3015 seconds |
| 3 | `USB` | 1 | setting 3015 seconds |
| 4 | `DEEP_SLEEP` | 7, or 0 when auto power-off is 5 minutes | auto power-off time minus `ReturnSleep`, none if that is 0 or less |
| 5 | `NOBATTERY` | 4 | setting 3015 seconds |
| 6 | `FORCE` | 0 | setting 3015 seconds |
| 7 | `INTERVAL_SHOOTING` | 0 | next frame time minus 10 s |
| 10 | `POWER_SAVING_DEEP_SLEEP` | 7 | auto power-off time minus the Quick Sleep sleep time, none if that is 0 or less |
| 11 | `WRITE_BCK` | 0 | 1 second |
| 13 | `EASY_TRANS` | 1 | setting 1445 seconds (12 hours) |

*Power-off reasons and what each sets up.[^fw1][^fw6]*

Setting 3015 is 0 by default, which means no timed wake. An emergency shut-down uses driver mode 6.[^fw1]

### Off factor

Before it powers off, the power object writes the reason into setting 3016 (`MODE_POWEROFF`) as an off factor. At
every start it writes 10 there.[^fw1]

| reason | off factor |
|---|---:|
| `DAMAGE` | 10 |
| `USB` | 13 |
| `DEEP_SLEEP` | 9, or 1 when auto power-off is 5 minutes |
| `NOBATTERY` | 6 |
| `INTERVAL_SHOOTING` | 7 |
| `POWER_SAVING_DEEP_SLEEP` | 9 |
| `EASY_TRANS` | 19 |
| others | 1 |

*Off factor per power-off reason.[^fw1][^fw6]*

So off factor 9 means "powered off by the sleep path, with the wake inputs armed". An alarm is set too, unless auto
power-off is Off.

### Driver steps

The power-off driver takes the mode, the timed wake in milliseconds and a list of allowed wake inputs.[^fw1]

1. Clear the cause flags and tell the device layer "powering off".
2. If the Bluetooth code is busy (its own debug text is `ble_is_processing`), wait until it isn't, then half a second
   more, then send driver command `0x75`. The first wait has no time limit.[^fw6]
3. **Abort check, mode 1 only.** Ask which allowed wake input is already active. If one is, and it is not input 4,
   tell the devices "back on" and return its factor. The camera keeps running. The check runs twice, before and after one
   more driver call.
4. Save the operating time to flash and stop the remaining drivers.
5. If there is a timed wake of at least one second, set alarm A.
6. If setting 3016 is 9, set control bit 9. Otherwise clear it.
7. Shut the IO expander down and enable all five wake inputs. The mask in the next step decides which of them count. The
   expander is also told whether the wake list includes USB (`0x400`) and the power switch as `0x1223`. What it does
   with that isn't traced.[^fw6]
8. Build the wake mask. Modes 0 and 4 get an empty mask. Other modes get the mask from the list, with input 2 always
   added.
9. Run the final step from fast memory. Lock interrupts, send the power command 75, set control bit 1 (clean
   power-off), write the inverted wake mask to `+0x48`, put the memory PHY in low power, write the power-off key to
   `+0x44`, commit and spin.

Main memory is not put in self-refresh at power-off. Only the PHY goes to low power, and the power then goes.[^fw1]

## Wake inputs

Before the final power-off the camera arms the inputs that may start it again. At the next start it combines what woke it
with the note of why it powered off, which is how it tells a wake from sleep from a normal start.[^fw1]

| input | power-on factor | what it is |
|---:|---|---|
| 0 | `0xc` | power switch |
| 1 | `0x100` | the half-press, going by its wake kind `1ST_RELEASE`[^inf3] |
| 2 | 0 | open. Always in the wake mask |
| 3 | `0x1506` | card inserted |
| 4 | `0x1229` | open. Skipped by the abort check, so it can be active at power-off. Its wake kind is `BLE`, so probably the Bluetooth module[^inf3] |

*Wake inputs. Factor `0x1223` takes the place of `0xc` for the power switch when setting 15259 is 1 or 2.[^fw1][^fw6]*

The power-off reason decides which inputs are asked for. A sleep power-off lists the power switch, input 1 and the card,
and an ordinary power-off with the switch lists the power switch and the card. Input 2 is added to both. That fits a
half-press waking the camera from sleep but not after it has been switched off. The sleep list also holds key codes, such
as the play key, that match none of the five inputs. So once the 5 minutes are up, other buttons may not wake the
camera. We have only tried the half-press.[^fw6][^cam2][^inf3]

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
| card | 9 | `UNKNOWN` (0) |
| card | other | `SD_CARD` (12) |
| `0x100` | 9 | `1ST_RELEASE` (17) |
| `0x1229` | 9 | `BLE` (20) |
| any | 10 or 11 | `REBOOT` (5) |
| watchdog | other | `REBOOT` (5) |

*Power-on factor and last off factor to wake kind. Selected rows.[^fw1][^fw6]*

The "10 or 11" test comes before the others in the table. Every start writes 10, so it catches a run that ended without
a power-off. A damage power-off leaves 10 too.[^fw6]

The factor `0x400` maps to `CONNECT_USB`, which supports the Atlas reading of `0x400` as the USB cable. The `0x100`
factor of input 1 is therefore not USB.[^fw1][^inf1]

### Control bit 9

The power-off sets control bit 9 when the off factor is 9, which is the sleep path.[^fw1] The boot-area loader reads
bit 9 when OK is held at power-on. If it is set, the loader clears it and boots normally instead of starting the card
updater.[^ext1] So holding OK while the camera starts from a sleep power-off doesn't start a firmware
update.[^inf1]

The 9 in property `0xa011` comes from the off-factor table, which is reached through a jump table. That is why a scan
for direct writes of 9 missed it.[^fw1]

### After the auto power-off alarm

By the code, the alarm at the auto power-off time does start the camera, but only so that it can switch off again. This
is how far we followed it in E-M5 III 1.7.[^fw6]

1. The start finds "alarm" with off factor 9 and sets the wake kind to `SLEEP_DEEP`.
2. The boot code looks the wake kind up in a table. With the power switch On, `SLEEP_DEEP` gives boot service 9. With
   the switch Off it gives 17, the same as most other kinds.
3. Boot service 9 skips the start of the GUI task. Unless a check finds a problem first, such as the battery or the
   temperature, it sends the request `CAM_MISC_POWER_OFF_FORCED`.
4. The forced power-off calls the shut-down with reason 6, `FORCE`. That uses driver mode 0, which means an empty wake
   mask, and off factor 1, which clears bit 9. Setting 3015 is normally 0, so no new alarm is set.

We followed the request by its event number (`0x6000006`) from step 3 to step 4. An empty wake mask leaves out the
half-press, the card and the power switch alike.[^inf3] The OM-1 Mark II manual says to turn the camera on again with the
power switch after an automatic power-off.[^man2] If the E-M5 III does the same, something outside the mask lets the
switch through, and we haven't found it. None of this has been watched on a camera.

## Bluetooth power-off standby

The manuals' "power-off standby" keeps Bluetooth up while the camera is off, for up to 12 hours.[^man1] In the code it
is the `EASY_TRANS` reason. It powers off in mode 1 with an alarm at setting 1445 (43,200 seconds) and off factor 19.
At the next start, off factor 19 turns each wake into its `BLE_*` kind.[^fw1] Input 4 is excluded from the abort
check, which fits a Bluetooth line that stays active at power-off.[^inf1]

## Interval shooting

Long waits between interval frames use a real power-off with reason `INTERVAL_SHOOTING`. The alarm is set 10 seconds
before the next frame. The start sees "alarm after an interval power-off" and resumes the sequence.[^fw1] So RAM
state, including anything a card mod set up, is gone between those frames.

The shut-down refuses this power-off when the next frame is 20 seconds away or less, or more than a day and 10 seconds
away, and the camera then keeps running.[^fw6] What decides to ask for it at longer gaps isn't traced.

## Restart on request

**Don't try this restart.** On our E-M5 III using XF2 test firmware, a restart by this route did not come back. The
camera stayed off until the battery was taken out. We haven't tried it on stock firmware.[^cam4]

Reason 11 (`WRITE_BCK`) powers off and sets the alarm one second ahead, which looks meant to make the camera start again
by itself. Its driver mode is 0, so the power-off has no abort check and goes ahead even with the power switch on. Off
factor 1 would make the next start an `ALARM` wake. The OM-5 II program has the same case. The debug shell command
`sdk shutdown P1 P2` calls the power object's shut-down method with `P1` and the reason `P2`, so `sdk shutdown 1 11` asks
for this restart.[^fw5]

The code gives a likely reason for what we saw. Mode 0 arms none of the usual wake inputs, so if the alarm doesn't start
the camera, the power switch may not either. Whether the settings image is saved on this route is open too.[^inf1]


## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-P5 and 9 other cameras. Mostly the same on the E-PL7. [All cameras](../bodies/cameras.md).*

The OM-5 and OM-5 II programs use the same sleep object, power-off reasons, off-factor table and debug-only standby
time-out.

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

- **Sleep Off disables auto power-off.** With Quick Sleep off as well, neither timer runs, and the camera stays on until
  the battery is flat.[^fw1][^inf1]
- **Sleep keeps RAM for 5 minutes only.** A wake inside the first 5 minutes resumes with card mods and RAM state kept. A
  wake after that is a fresh start, so mods reload and RAM state is gone. A half-press woke our camera after 1 minute
  and after 6, so the wake itself doesn't tell you which one it was.[^fw1][^cam2][^inf2] We haven't tried it after the
  [auto power-off alarm](#after-the-auto-power-off-alarm).
- **Standby still drains the battery.** Memory refresh and the wake poll run for those 5 minutes. Only after them is
  the camera truly off.[^inf1]
- **A quick off-on is not a restart.** If the switch is back on before the power-off commits, the camera never powers
  off, nothing reloads, and card mods stay loaded. This is read in the code and hasn't been tried.[^fw1][^inf1]
- **Interval shooting restarts the camera between long gaps.** A mod that tracks an interval sequence has to keep its
  state on the card or in the settings store.[^fw1]
- **Power-off waits for Bluetooth.** If the Bluetooth code is busy, power-off waits for it with no time limit, then half
  a second more.[^fw6] Stopping the Wi-Fi processor can hold up power-off as well
  ([gotchas](../reference/gotchas.md)).
- **Setting 667 changes the timers.** When it is 1 the camera never sleeps and powers off after 5 minutes, unless Sleep
  and Quick Sleep are both Off. Its map name says nothing about power.[^fw1][^fw6]

## Debug console

The firmware's `sdk` console has power commands.[^fw1]

- `sdk power_info` prints `ReturnSleep`, the on factor and the off factor.
- `sdk sleep` with `dbg`, `api start`, `api stop`, `api state`, `sleep_api`, `sleep_off` or `charge_sleep`.
- `sdk api <mode> <backlight> <sleep>` sets `ReturnSleep` and the timers.

This is what the code does, not a list to try. Only `sdk power_info` is on the
[list of safe lines](../features/wifi-debug-shell.md#which-commands-are-safe).

## Camera checks

| what we did | what we saw | software on our E-M5 III |
|---|---|---|
| read `sdk power_info` | `ReturnSleep` 300000, the same as the start value in the initialised data[^cam1][^fw4] | XF2 test firmware |
| half-pressed after a 1-minute sleep | it woke at once, and the heat log card mod carried on in the same log[^cam2] | stock 1.7 with the card mod loader |
| half-pressed after a 6-minute sleep | it woke with no power switch needed, and the heat log started a new file[^cam2] | stock 1.7 with the card mod loader |
| set Sleep to Off and left it for 10 minutes | it stayed on throughout[^cam2] | stock 1.7 with the card mod loader |
| set Auto Power Off to 30 minutes and left it alone | it powered itself off, at a time we didn't log[^cam3] | XF2 test firmware |

*XF2 is the OM-5 II software, which has the same sleep code.*

The notes for the 6-minute test don't give the Auto Power Off setting. The new log file after 6 minutes fits a real
power-off with the half-press armed, then a fresh start.[^inf2] The 30-minute run can't tell the switch-off after 5
minutes of standby from the one at the alarm.

We haven't seen a console log across a sleep, which should show `pwr standby enter` and then no `pwr standby return` for
5 minutes. Nor have we watched the camera when the auto power-off alarm fires, or tried a half-press after it. Quick
Sleep and the power-off between interval frames are read in the code only.

## Open questions

- What the camera visibly does when the auto power-off alarm fires, and how the power switch starts it afterwards when
  the wake mask is empty.
- Whether Quick Sleep skips the 5 minutes of standby. Its power-off reason, `POWER_SAVING_DEEP_SLEEP`, sets the sleep
  result to "timed out" itself and subtracts the Quick Sleep time from the alarm instead of `ReturnSleep`, which suggests
  that it does.[^inf3]
- Whether the power switch starts the camera in the gap between interval frames. The wake mask is empty there too, but
  the code has a wake kind for it.[^inf3]
- What sets bit `0x100` of the power state word.
- Which of the six expiry checks matches each manual case.
- What wake input 2 is, and whether inputs 1 and 4 are what their wake kinds say.
- What setting 15259 is set to on a stock camera, and why the power switch can be read three ways.
- Charge sleep. A second entry to the sleep body waits on a semaphore instead of the standby loop. The name suggests USB charging while off.

## Further reading

- [Power and watchdog block](../hardware/power-block.md)
- [Memory and storage](../hardware/memory-and-storage.md)

## Address reference

| what | address |
|---|---|
| sleep timer singleton, busy byte | `0x61e9bc9c`, `0x61e9bc98` |
| sleep time helper, power-off time helper | `0x60874d3a`, `0x60874d2a` |
| Quick Sleep time | `0x607c3a5d` |
| soft timer set, timer 0 and 1 starters | `0x6031266c`, `0x608750ac`, `0x608750d1` |
| re-arm | `0x6087517e` |
| timer expiry handler | `0x60874dd4` |
| last-seen sleep and power-off times in ms, setting-change handler (settings 32, 115 and 3251) | `0x61e9bc94`, `0x61e9bc90`, `0x608753b2` |
| sleep pattern picker, which returns 0, 1, 2 or `0xff`. It uses setting 10044 (2 or 3), and `0xff` needs both checks | `0x60876549`, checks `0x607c9c1c` and `0x607c9cc2` |
| event name table | `0x60aa96e8` |
| power state word, getter | `0xa263baf4`, `0x6031275e` |
| sleep steps start, ready, execute, end | `0x60c769eb`, `0x60c76a13`, `0x60c76a3d`, `0x60c76a67` |
| start deep-sleep power-off, start power-off, execute power-off | `0x60c76337`, `0x60c76235`, `0x60c763fe` |
| "start sleep" system call, power object start sleep, sleep body | `0x6080c7e6`, `0x608062d9`, `0x608065da` |
| charge sleep entry, suspected-sleep wait | `0x60805993`, `0x6080640c` |
| sleep for system, judge wake issue | `0x6080643d`, `0x60806347` |
| `ReturnSleep`, its setter, debug caller | `0x61e9b548`, `0x60805858`, `0x6080b555` |
| Wi-Fi memory card busy check, probably (Eye-Fi state 4) | `0x60806c45` |
| `DevPower` singleton, gate for the USB storage mount | `0x61e99b80`, `0x61e99b7c` |
| standby system call, power-off system call, power-on factor | `0x6031231f`, `0x603123da`, `0x60312462` |
| power-on factor word | `0xa2652ccc` |
| `PWR_STANDBY` task | `0x6005f871` |
| standby loop (fast memory) | `0x470008fa` |
| park and wake CPU1, CPU2 | `0x47000829`, `0x47000880` |
| standby enter, standby exit | `0x47000caf`, `0x470008d9` |
| wake poll, key-line poll | `0x470011b7`, `0x470011a7` |
| wake-ignore mask byte (E-M5 III), its writer | `0x8ff001a0`, `0x601222a1` |
| start shut down, reason table | `0x60806051`, `0x60ad2c44` |
| wake lists: sleep, interval, restart (initialised data) | `0x61e9b564` or `0x61e9b5a8`, `0x61e9b60c` or `0x61e9b62c`, `0x61e9b608` |
| off factor writer, its table, start-up writer (sets 3016 to 10 and 4520 to 1, then saves) | `0x60805861`, `0x60ad2c10`, `0x60805810` |
| wake kind decision, wake kind variable | `0x608055f0`, `0x61e9b560` |
| boot service choice, its table (21 rows of wake kind, value with the switch Off, value with it On) | `0x60c5f5ef`, `0x60e7371c` |
| boot service variable, second check, dispatcher | `0x621de5f0`, `0x60c5f84e`, `0x60c5f26b` |
| boot system check, which sets service 3, 4, 5, 6 or 12 from battery, temperature and HDMI state | `0x60c5fa50` |
| forced power-off request, forced power-off step | `0x60c5fe98`, `0x60c76307` |
| power-off driver, Bluetooth busy check | `0x6005f203`, `0x612f9bd9` |
| abort check, wake mask builder, pointer to the factor table, the table itself (two versions) | `0x60121fa1`, `0x6012202f`, `0xa2652f40`, `0x601b7e7c` or `0x601b7ea4` |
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
[^fw6]: Read in the firmware, 2026-12-23. The address rows for the last-seen times, sleep pattern, boot system check,
    Eye-Fi check and `DevPower` are from 2026-12-06. E-M5 III 1.7 block0 only, decompiled code checked against the disassembly at the main
    branches. Not checked in the OM-5 programs.
[^inf3]: Inferred, 2026-12-23, from the code, its debug names and the wake lists.
[^fw5]: Read in the firmware, 2026-12-10. E-M5 III 1.7 shut-down entry `0x60806051` and shell command
    `0x6080b34d`; OM-5 II 1.1 entry `0x60897fba`, case table `0x60b7e16c`.
[^map1]: Settings map of the E-M5 III and OM-5, read 2026-11-30.
[^man2]: From the OM-1 Mark II manual, [Auto Power Off](https://learning.omsystem.com/OM-1MarkII/zz_html_manual/en/auto_power_off_258.html),
    read 2026-12-23. Not checked in the E-M5 III manual.
[^man1]: From the E-M5 III, OM-5 II and OM-1 instruction manuals, read 2026-11-30, in our own words.
[^fw4]: Read in the firmware, 2026-11-30. Initialised-data section at flash `0x409af000`, copied to `0x61e8b540`.
[^cam2]: Seen on our E-M5 III with the stock 1.7 firmware and the card mod loader, 2026-12-06, from notes and the heat
    log files of three power-ons.
[^cam3]: Seen on our E-M5 III using XF2 test firmware, 2026-12-09, auto power-off set to 30 minutes.
[^inf2]: Inferred 2026-12-06 from the heat log: its file number counts power-ons, and the 6-minute wake began a new
    number while the 1-minute wake did not.
[^cam4]: Seen on our E-M5 III using XF2 test firmware, 2026-12-10. We started it from our mod loader's menu, which calls the
    same shut-down method with the same reason as the shell command.
[^cam1]: Seen on our E-M5 III using XF2 test firmware, 2026-11-30, `sdk power_info` in the Wi-Fi shell.
[^ext1]: Read in a dump of our camera's boot area, 2026-11-23.

## History

- 2026-12-29: the Summary said to use the half-press once the camera has switched off. By the code that holds after the
  switch-off at 5 minutes, not after the Auto Power Off alarm.
- 2026-12-23: the restart warning rested on the code alone. It now says what happened on our camera.[^cam4]
- 2026-12-23: several points were corrected from a second reading of the 1.7 code. The wait at power-off is for Bluetooth,
  not Wi-Fi, and has no time limit. The off factor of a sleep power-off is 1 when auto power-off is 5 minutes, not when it
  is Off. Damage, no-battery and forced power-offs use setting 3015 for a timed wake like the button does. USB has no
  handler of its own at the end of sleep. Factor `0x1223` belongs to the power switch, not to Bluetooth standby. What
  we called interval step lists are lists of allowed wake inputs. Wake input 1 was listed as open and input 2 as the
  probable key line.
- The first version of this page said sleep powers off within a second, because it took `ReturnSleep` to start at 0.
  It starts at 5 minutes, and our camera on test firmware confirmed it the same day.
- Earlier power-block notes said the power-off puts main memory in self-refresh. It only puts the memory PHY in low
  power. Self-refresh happens in standby.
- The settings map's names for settings 3015 and 3016 were guesses. 3016 is `MODE_POWEROFF`.
- The maintenance notes list `0x8ff001a0` as the damage flag. That holds for the OM-5 and OM-5 II only.

