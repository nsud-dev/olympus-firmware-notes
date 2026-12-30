# Heat and battery limits

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

A camera that records 4K video or runs subject detection turns a lot of electrical power into heat, in a small sealed
body. The E-M5 III protects itself with a small watchdog of its own. It checks the image sensor and the battery every
2 seconds, warns when they get hot, and switches the camera off at a set limit. The same few numbers also
decide when the battery icon steps down.

This matters for anyone who adds work to the camera, because added work becomes heat and battery drain. It also explains
some everyday behaviour, such as why a warm camera uses dark-frame noise reduction more often, and why the battery icon
never goes back up after a burst.

Most of this comes from the E-M5 III 1.7 firmware, checked against the OM-5 1.2 and OM-5 II 1.1. Addresses are
E-M5 III 1.7 block0 addresses (base `0x60021020`) unless a body is named. The A/D converter and the battery charger are
on [small body devices](small-devices.md). The sensor temperature comes from the
[IS controller](is-controller.md).

## Summary

- The heat monitor knows five readings but judges only two, the image sensor and the battery pack. The main processor,
  which holds the image engine, has no limit of its own.[^fw1]
- At 56 °C the sensor temperature only gets noted, at 71 °C the camera warns, and at 73 °C it shuts down. The warning
  already stops movies and refuses photos.[^fw1][^fw2]
- The heat monitor runs as a separate task. By the code, a [debug command](#shell-commands) can turn
  protection off until the next power-on. Its normal
  limits are rebuilt from the firmware's defaults at every power-on. A settings file on the card might override them, and how
  long an import lasts is unresolved.[^fw5][^inf3][^ext3]
- The battery level only steps down. It comes from the battery voltage at set check points, judged against thresholds
  that depend on the activity, the lens and the pack temperature. There is no fuel gauge.[^fw2]
- The OM-5 and OM-5 II use exactly the E-M5 III's limits. The E-M1X, E-M1 III and OM-1 line use their own, and the OM-3
  judges a sixth temperature.[^fw3][^fw4]

## Limits

The sensor limits are the numbers most readers want. The camera acts on a new level only when two checks in a row
agree, so a change takes 2 to 4 seconds to show.[^fw1]

| level | image sensor | what happens |
|---|---|---|
| attention | 56 °C | nothing visible, but the camera notes it |
| warning | 71 °C | a temperature icon, any movie stops, photos are refused |
| lock | 73 °C | a "temperature too high" message, then the camera turns itself off |

*Image sensor limits of the E-M5 III, and what the camera does at each level.[^fw1][^fw2][^ext1]*

Photos work again once the sensor is below 71 °C, but the camera stays in a cooling state until the sensor is below
56 °C. The battery pack has its own three limits on a different scale. By our estimate they are near 53, 60 and
61 °C.[^fw2][^inf1]

## Overview

Two separate pieces of firmware do the work. The heat monitor is a small task that reads the temperatures and keeps a
state from normal to shutdown. The battery judge, part of the power task, turns the battery voltage into the level on
screen. Other parts of the camera only read their results.

```mermaid
flowchart TD
  ISC["IS controller chip<br/>(imager temperature)"] -- "every 2 s, Blurring Correction (bc) request 51" --> CT["ccdtemp task<br/>(heat monitor)"]
  ADC["A/D converter<br/>(pack thermistor, battery voltage)"] -- "cached by the power task" --> CT
  ADC -- "battery voltage" --> BJ["battery judge<br/>(power task)"]
  CT -- "state 0 to 4" --> RC["release check"]
  CT -- "event 0x040c0001" --> SEQ["shooting sequence<br/>(movie end, power-off)"]
  CT -- "flag" --> EXP["exposure module"]
  classDef focus stroke-width:3px
  class CT,BJ focus
```

*How temperatures and the battery voltage reach the camera's decisions. The heat monitor and the battery judge, the
subject of this page, have bold outlines.[^fw1][^fw2]*

| from | to | what moves | path | started by | how often |
|---|---|---|---|---|---|
| IS controller chip | heat monitor | imager temperature, 12-bit | stabiliser (bc) module request 51 (`0x33`) | heat monitor | every 2 s[^fw1] |
| A/D converter | power task | pack thermistor (channel 4), reference (channel 6) | cached words | power task | at start and at power-task check points[^fw2] |
| power task | heat monitor | cached pack thermistor | RAM word | heat monitor | every 2 s[^fw2] |
| heat monitor | shooting sequence | new state | event `0x040c0001` | heat monitor | on a state change[^fw1] |
| heat monitor | release check, exposure | state | getter | reader | per shot or exposure request[^fw2] |

*Interfaces of the heat monitor.*

## Heat monitor

The heat monitor wakes every 2 seconds, reads its temperatures, turns each into a level and keeps the worst one. The
details below follow one check from start to end.

### Task and timing

- The task initialises its module, then loops. It sleeps for the period in its work struct, runs one check and
  repeats.[^fw1]
- One check sets the next period to 2,000 ms. A failed read from the IS controller drops it to 100 ms for a quick
  retry. So the limits are checked every 2 s.[^fw1]
- The task also takes commands through a function table, for one check now and for starting or stopping periodic
  checks.[^fw1]

### Areas

The monitor knows five readings, which it calls areas. Only two are switched on. The others are read by nothing while
the camera runs.

Each area has an 8-byte record, with the raw value at `+4` and the level at `+6`.[^fw1]

| area | shell name | source | read check | judged | lock / warn / attention (raw) | in °C |
|---:|---|---|---|---|---|---|
| 0 | CAM | A/D channel 7, mean of 4 of 5 samples, corrected to the reference | invalid above 1007 | no | 0 / 0 / 0 | |
| 1 | BAT | the power task's cached A/D channel 4 (pack thermistor), plus 512 minus the channel 6 reference | invalid at 0 | yes | 229 / 234 / 275 | about 61 / 60 / 53 (estimate) |
| 2 | ACC | IS controller, bc module request 36 (`0x24`), value >> 4, offset by area 3. In 1.7 the request only returns an error status and sends nothing[^fix2] | | no | 0 / 0 / 0 | |
| 3 | (none) | A/D channel 6 >> 2 (the reference), 184 if it reads 16 or less | | no | 0 / 0 / 0 | |
| 4 | ALEX | IS controller, bc module request 51 (`0x33`), which sends the hardware status read (`bc com` 5, wire `0x0a`), 12-bit[^fix2] | invalid above 3934 | yes | 712 / 730 / 1050 | 73 / 71 / 56 |

*Areas of the heat monitor. Names come from the shell's print order.[^fw1] The BAT estimate is explained under
[Pack temperature](#pack-temperature).*

- The enable mask at work struct `+0x34` is `0x1212`. Bit n turns on reading area n, and bit n+8 turns on judging it.
  Only bits 1, 4, 9 and 12 are set. It is an immediate in the start-up code, not a setting.[^fw1][^fw2]
- The sensor sits on the moving IS stage, so ALEX is most likely the sensor board's thermistor, read by the IS
  controller.[^inf1]
- BAT is not a fresh reading. The check copies the power task's cached thermistor word, so BAT can lag the pack.[^fw2]
- The limits are property `0x3722`, 15 u16 values (lock, warn and attention per area). It sits in a registry that has
  no flash bank, so it is rebuilt from the program default at every power-on and no factory value replaces it. The
  shell command `ccdtemp get-prm` prints the live values.[^fw1][^fw5]

### Levels

- Each judged area gets a level. It is 3 when raw ≤ lock, 2 when raw ≤ warn, 1 when raw ≤ attention, and 0 otherwise.
  Lower raw means hotter, as with any NTC thermistor.[^fw1]
- The highest level of all judged areas wins. That area's value becomes the "thermal temperature".[^fw1]
- A new level counts only when two checks in a row agree. So a change takes 2 to 4 s to act.[^fw1]
- The AD-to-°C table has 166 entries {°C, AD}, one per degree, from −40 °C (AD 3925) to 125 °C (AD 223). The lookup is
  a binary search. Imager and CAM values are converted, BAT values are not.[^fw1]

## States

The camera does not jump straight from a level to an action. A small state machine sits in between. It adds a cooling
state, so a camera that has just been hot does not bounce in and out of the warning, and it remembers the state across
power-off.

The level drives a five-state machine. Its table has `0x24` bytes per current state. They hold four event words used at
power-on, four used after that, and four next-state bytes indexed by level.[^fw1]

| level | from state 0 (normal) or 1 (attention) | from state 2, 3 or 4 |
|---:|---|---|
| 0 | → 0 | → 0, event |
| 1 | → 1, silent | → 2 (cooling, still above attention), silent |
| 2 | → 3 (warning), event | → 3, event only from state 4 |
| 3 | → 4 (lock), event | → 4, event only from state 2 or 3 |

*State moves. "Event" means event `0x040c0001` posted with the new state.[^fw1]*

- Entering state 4 prints " Thermal Shutdown " on the debug console.[^fw1]
- The state and the last thermal value are saved as properties `0x2271` and `0x2262`.[^fw2]
- **Power-on.** Start-up copies the saved state aside and sets the live state to 0. The first check uses the saved state
  as its starting point and the power-on event words. So a camera that shut down hot and is still hot locks again on
  the first check. One that has cooled to attention level starts in cooling (state 2) with an event. Until that first
  check the state reads 0.[^fw2][^inf1]
- Attention is silent. Code sees it only by asking for the state.[^fw1]

### Readers of the state

- **Release check.** State 3 or 4 refuses the shot with the error "ErrRelCcd". States 0 to 2 pass.[^fw2]
- **Exposure input.** A flag set to 1 at state 3 and to 0 at state 0, and left as it is in states 1, 2 and 4. So the
  flag stays on through cooling until the imager is below 56 °C. It goes into every still-exposure request and on to
  the program-line input. Which program-line choice it changes is not traced.[^fw2][^fw5]
- **Status post.** A status message (code `0xc0022`) called from the C++ layer.[^fw2]

## Effects on the camera

A state change reaches the rest of the camera as an event. The visible effects are the ones the manual describes,
plus a quieter one on noise reduction.

- Event `0x040c0001` is handled by the shooting sequence in every state, with one handler each for standby, ready,
  picture taking, sequential shooting, movie ready, recording and end. The handlers log the event and pass it to a
  method of the current state. The movie recorder checks it six times on its way from recording to end, so a heat
  event ends a movie recording.[^fw1][^inf1]
- The C++ shell print `getTemperatureState` knows four values. They are UNKNOWN, SAFE, WARNING and LOCK.[^fw1]
- The manual says a temperature warning icon appears, and that noise or coloured fog can show in movies. If the
  temperature keeps rising, the camera shows "Internal camera temperature is too high. Please wait for cooling before
  camera use" and turns itself off.[^ext1]
- So warning (state 3) means the icon, the end of any movie and no stills. Lock (state 4) means the message and a
  power-off with shutdown reason DAMAGE.[^fw2][^inf1]

### Auto noise reduction

When noise reduction is on Auto, the camera takes a dark frame after long exposures to remove hot pixels. A warm sensor
makes more hot pixels, so from 40 °C the firmware starts the dark frame at shorter shutter times, by up to four times at
high ISO.

The auto noise-reduction decision picks one of two tables by the image sensor's temperature, one below 40 °C and one from
40 °C. Each gives the shutter time from which a dark frame is taken, per sensitivity step.[^fw2][^fix1]

| sensor | ISO 100 to 200 | ISO 400 | ISO 800 | ISO 1600 | higher |
|---|---|---|---|---|---|
| below 40 °C | 4 s | 4 s | 2 s | 2 s | 1 s |
| 40 °C or more | 4 s | 2 s | 1 s | 1/2 s | 1/4 s |

*Shutter time from which auto noise reduction takes a dark frame. ISO steps assume Sv 5 = ISO 100.[^fw2][^inf1]*

The manual says the same in general terms.[^ext1] The still take, Live Composite, Live Time and Live Bulb, high-speed burst and photo-in-movie paths read
the same temperature too, most likely for dark and defect correction.[^fw2][^inf1]

### Temperature window

A second watch posts event `0x041d0001` when the sensor's temperature leaves a window, and then clears the window.[^fix1] The
shooting sequence handles it as "StateCompositeTemp". Its one caller, the shared still-take handler, sets the window to
±15 °C around the temperature at the start of the take when a take flag is set. So a long composite or bulb take reacts
when the sensor drifts more than 15 °C.[^fw2][^inf1]

## Shell commands

The camera's built-in debug shell has a `ccdtemp` command set for the heat monitor. Two of its
commands only print, as read in the code. The rest change what the monitor does, and some are dangerous.

The `ccdtemp` shell has these commands.[^fw1]

| command | what it does | print only? |
|---|---|---|
| `all-st` | prints the five raw values, state, imager and thermal values, flags and events | yes |
| `get-prm` | prints properties `0x2271`, `0x2262` and the 15 live limits | yes |
| `oneshot` | runs one full check now | no, changes the timing |
| `int-start`, `int-end` | start or stop periodic checks | no |
| `attn1`, `warn`, `lock` | set a judged area to its limit − 1 and run the state machine twice | no, never run |
| `st-test2 ad area` | injects a raw value and runs the state machine | no, never run |
| `set-prm`, `init` | write `0x2271` and `0x2262`, or the power-on flag | no |

*The heat monitor's shell commands. "Yes" means that the code only prints, not that we call the command safe.*

> [!WARNING]
> `ccdtemp int-end` turns heat protection off until the next power-on, and `ccdtemp lock` forces a thermal shutdown.
> Only `all-st` and `get-prm` print without changing the monitor, as read in the code. Neither is on the
> [list of safe shell lines](../features/wifi-debug-shell.md#which-commands-are-safe).

## Who can change heat protection

People reasonably ask whether a mod, a setting or a fault could leave the camera unprotected. A change to the
firmware itself could do it for good. We found no other lasting way, but we don't know how long a card settings import
lasts. The table lists every lever we found and how long each change should last.

| what | where it lives | who can change it | how long |
|---|---|---|---|
| limits (property `0x3722`) | RAM, rebuilt from the program default at power-on | no firmware code writes it. The card settings import can most likely override it, because the property lookup checks the import's override table first | not settled. The import only changes memory in the code we read, but one owner reports an import still active after a power cycle |
| which areas are judged (mask `0x1212`) | an immediate in the start-up code | only a change to the firmware itself | permanent |
| periodic checks | the heat monitor task | `ccdtemp int-end` in the debug shell | until power-off |
| saved state (property `0x2271`) | user settings, saved at power-off | the heat monitor, and `ccdtemp set-prm` | across power-off |

*What can or might change heat protection, and how long each change should last.[^fw5][^inf3]*

- **The card settings import.** This is the same stock mechanism that starts the Wi-Fi debug shell from a file in the
  `PARAMDT` folder. The lookup that the heat monitor uses to read its limits consults the import's override table
  before the normal one. So a settings file could most likely change the limits. Whether the importer accepts this
  property was not traced.[^fw5][^inf3] Nor can we promise that the change would end at power-off. In the code we read,
  the import only changes memory, but the owner of a stock E-M5 III 1.7 reports that their last import was still active
  after a power cycle with no file on the card.[^ext3] We can't explain that, and our note doesn't say which setting it
  was. Don't use an import to change the limits. See [Wi-Fi debug shell](../features/wifi-debug-shell.md).
- **A saved lock can't keep a cool camera off.** From the lock state, a level-0 reading leads straight back to normal,
  with no event. So a camera that shut down hot and has cooled starts normally.[^fw2][^fw5]
- **Task priority.** The heat monitor and the watchdog task `PER_WDT` both run at priority 55, and the watchdog task
  kicks every 3 s against a time-out of about 10 s. In this kernel a lower number is more urgent, and a task keeps the
  processor until it waits. A task at priority 55 or more urgent that never waits stops both. The watchdog then resets
  the camera. A task that hangs while waiting stops neither, so heat checks go on in a frozen camera. Tasks at 56 and
  below can't delay the check at all.[^fw5][^inf3] See [Power and watchdog block](power-block.md#watchdog).

## Mods and heat protection

We checked our own work against all of the above on 6 December 2026. Nothing we had built touched the heat monitor
or the battery code, and a test we added then is meant to stop any build that would.[^fw7]

- **Test firmware.** The XF2 test firmware we checked changes 155 places in the main program. None of them is in the heat monitor code, its tables, its limits, its RAM or the battery code. None of
  our added code calls into them.[^fw7]
- **Card mods.** Only our heat and battery logger reads the heat monitor's RAM. It never writes it and never uses the
  shell commands. No card mod has a hook in the heat monitor or the battery code.[^fw7]
- **Task priorities.** Every task our card mods start runs at priority 55 or 60. None is more urgent than the heat
  monitor. Our rule is that a mod task must wait (sleep or block) regularly and never spin.[^fw7]
- **Automated guard.** A test now fails any build, card mod, patch site or script that changes, calls into or writes to
  the heat and power code or state listed on this page. See
  [Testing](../reference/testing.md#protected-paths).[^fw7]
- The old Live ND builds (no longer developed) wrapped the auto noise-reduction decision, so no dark frame was taken
  while Live ND was armed. That affects image quality only, not heat protection.[^fw7]
- **Subject detection** runs on the image engine inside the main chip. The main chip has no limit of its own, so
  detection can only trip a limit through the heat it adds to the imager or the pack. That is what our planned measurement
  sessions will log.[^fw1][^inf1]

## Battery level

The battery has no chip that counts charge. The camera measures the battery voltage and compares it with thresholds.
The thresholds depend on what the camera is doing, on the attached lens and on how warm the pack is. A cold pack gets
lower thresholds, because its voltage sags more. Within one power-on the level never goes back up, even if the voltage
recovers after a burst.

### Readings

- The battery voltage is A/D channel 1. The judge uses `vbat8`, channel 1 shifted right by 2.[^fw2]
- The pack thermistor (channel 4) and the reference (channel 6) are cached by the power task. It also keeps
  `mag` = (thermistor >> 2) × 100 / (reference >> 2).[^fw2]
- **Pack temperature band.** `mag` above 143 is band 0, 117 to 143 band 1, 77 to 116 band 2, and 76 or less band 3. A
  higher `mag` is a colder pack.[^fw2]
- A second check treats `mag` 180 or more as too cold, most likely to stop USB charging.[^fw2][^inf1]

### Pack temperature

The reference reads about 512 of 1023, so `mag` ≈ 200 × V(thermistor) / V(supply). If the pack has a 10 kΩ NTC (B ≈
3435) with an equal pull-up, the band edges come out at about 1 °C, 17 °C and 38 °C. The manual's charging window is 0
to 40 °C, which fits the outer two. Under the same model the `ccdtemp` BAT limits are about 53 °C (attention), 60 °C
(warning) and 61 °C (lock). This is a model, not a measurement. One reading at a known room temperature after a long
rest would fix the scale.[^inf1]

### Judge

- **Mode.** The interval state (0 to 5) picks a base from a six-entry table {0, 0, 12, 13, 14, 8}. A property and a
  lens condition can set base 4 or 8 instead. For bases up to 8 a lens class byte from the lens information adds 0 to 3.
  So the attached lens changes the thresholds.[^fw2]
- The `pwr` shell's interval commands post 1 (record), 2 (playback), 4 (PC), 5 (movie) and 0 (end). Most likely these
  are the interval states, which would make playback mode 12, PC 14 and movie 8.[^fw2][^inf1]
- **Thresholds.** A pointer table, copied to RAM at boot, points at 15 modes × 11 events in block0. Each entry is a byte
  pair per temperature band. The first byte is the "full" threshold and the second the "empty" one. Unused events are
  null, and the judge then reports an error.[^fw2]
- **Steps.** `vbat8` at or above the first byte gives 100. Below it, at or above the second byte gives 5 (blinking
  red), and anything lower gives 1 (empty). For a few mode and event pairs, such as recording and movie, two more
  thresholds split 100 into 100, 60 and 30.[^fw2]
- **Ratchet.** A new level is stored only if it is lower than the current one, or the current one is 0. A change posts
  event `0x040a0081`, and `0x040a0071` when the level reaches 1.[^fw2]
- Example for mode 0, event 0, bands 0 to 3. Full is at `vbat8` 154, 156, 162 and 162, and empty at 148, 147, 148 and
  147. The thresholds that split 100 run from 191 to 195. A cold pack gets lower thresholds.[^fw2]
- "Battery Empty" ends in the shutdown path with reason NOBATTERY.[^fw2]
- The `pwr` shell also has `th_chk`, `th_chk_auto`, `get_th`, `jdg_batt_tmp` and level printouts.[^fw2]

## Power use

The firmware sees only two things about power: the battery voltage and the pack temperature. There is no current
sensor, no fuel gauge chip and no power microcontroller on this body. So the firmware cannot say how much power the
display, the sensor, the image engine or the stabiliser draws. A power profile has to be measured on the camera.[^fw1][^fw2]

- **Battery.** BLS-50, 7.2 V nominal and 1210 mAh, about 8.7 Wh.[^ext2]
- **Voltage scale.** `vbat8` is the battery channel of the A/D converter, divided by four. If the thresholds that split
  "full" (191 to 195) sit near a full 8.4 V pack, one step is about 43 mV, and the empty thresholds (147 to 148) are
  about 6.4 V. This is an estimate. One reading with a known pack voltage would fix it.[^fw2][^inf3]
- **Load allowance.** The thresholds for one mode differ by up to 28 steps between check points (start of record,
  after AF, before a card write and so on). The firmware judges the voltage under the load of the moment, so a heavy
  load does not read as a flat battery.[^fw2][^inf1]
- **Measuring.** Our logger records the voltage, the pack and imager temperatures and the heat state every 10 s. It has
  run on our E-M5 III, but the sessions that compare a feature on and off have not been done yet.[^cam2] The voltage
  slope per minute against a baseline session gives the relative cost of a feature. The level on screen is no use for
  this, because it only steps down.[^fw2][^inf1]
- **Subject detection's share.** In the 4 December test on our E-M5 III with test firmware, a bird detection pass took
  13.1 ms on the image engine and the tracker search took 6.2 ms. These times include picture conversion. The E-M1X's own job for the same task takes 59 ms. Engine time per pass
  is a proxy for its energy, not a measurement.[^cam1][^inf3]

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P7 and E-M10 IV. [All cameras](../bodies/cameras.md).*

We found the limits property in every body we checked from the E-M5 II on. The values differ. The bigger
E-M1X and E-M1 III give their first notice later but shut down at about the same point. The OM-1 line runs a little
hotter.

The limits property and the °C table were searched for in block 0 of 12 bodies' last firmware. The limits turned up
in 11, all but the first E-M5. Imager limits are converted with each body's own table.[^fw4]

| body | values | °C table | BAT lock / warn / attention (raw) | imager lock / warn / attention (raw) | imager in °C |
|---|---:|---|---|---|---|
| E-M5 II 4.1 | 15 | 10-bit | 66 / 69 / 78 | 60 / 63 / 73 | other scale |
| PEN-F 3.1 | 15 | 10-bit | 61 / 65 / 74 | 0 / 0 / 0 | imager not judged |
| E-M1 II 3.7 | 15 | 10-bit | 64 / 65 / 68 | 850 / 860 / 1004 | other scale |
| E-M1X 2.4 | 15 | 12-bit | 64 / 65 / 68 | 728 / 737 / 820 | 72 / 71 / 66 |
| E-M1 III 1.6 | 15 | 12-bit | 69 / 70 / 80 | 742 / 751 / 977 | 71 / 70 / 59 |
| E-M5 III 1.7, OM-5 1.2, OM-5 II 1.1 | 15 | 12-bit | 229 / 234 / 275 | 712 / 730 / 1050 | 73 / 71 / 56 |
| OM-1 1.9, OM-1 II 1.3 | 15 | 12-bit, new curve | 1208 / 1219 / 1394 | 685 / 693 / 841 | 74 / 73 / 65 |
| OM-3 1.1 | 18 | OM-1 curve | 1208 / 1219 / 1394 | 685 / 693 / 841 | 74 / 73 / 65, plus a sixth area at 78 / 78 / 71 |

*Default heat limits per body, lower raw = hotter. Areas are read in the E-M5 III order.[^fw4]*

- **The E-M5 III gives the earliest imager attention of the 12-bit bodies (56 °C).** The OM-5 and OM-5 II keep its
  numbers unchanged. The E-M1X and E-M1 III reach attention 10 °C and 3 °C later, but lock at about the same 71 to
  73 °C. The OM-1 line locks at 74 °C on its own thermistor curve.[^fw4]
- **OM-1 and OM-1 II.** The heat monitor code of the OM-1 1.9 and the OM-1 II 1.3 is the same instruction for
  instruction, with only the addresses moved. The limits, the °C table and the state table are byte-identical. So any
  change OM System made to the OM-1 II's heat handling is not in how the firmware judges temperatures. Changes to heat
  paths in the body can't be seen in firmware.[^fw6][^inf3]
- The OM-1 II adds a temperature check for the gyro offset calibration (`tempchk`). It corrects drift, and has no part
  in heat protection.[^fw6]
- **The OM-3 judges a sixth area.** Its source is not traced. Its pack limits match the OM-1 line, which uses the same
  battery type.[^fw4][^inf2]
- **The E-M5 II, PEN-F and E-M1 II use a 10-bit table**, even in the E-M1 II's 2022 build. Their imager values are on
  another scale and are not converted here. The PEN-F judges no imager area by default.[^fw4][^inf2]
- The enable mask was checked in the E-M5 III, E-M1 III, OM-5 and OM-5 II only. All four use `0x1212`.[^fw2]

## Notes for mods

- Added image-engine work heats the main chip, which has no limit of its own. The heat reaches the imager through the
  board and body, so expect a slow rise of the imager temperature rather than a sudden trip.[^inf1]
- The limit that matters is the imager warning at 71 °C, because it stops movies and blocks the shutter. 4K movie with
  extra processing is the worst case.[^inf1]
- Battery cost shows as a lower voltage at the same activity event, and as an earlier "Battery Empty". The battery
  level itself is a poor measure, because it only steps down at check points.[^inf1]
- For a log, read the work struct and area records, or use `ccdtemp all-st`. Don't call the state machine.[^inf1]

## Open questions

- The pack thermistor scale in °C, and `vbat8` in volts. One known-temperature, known-voltage reading would settle both.
- How often the power task refreshes the cached thermistor that BAT uses.
- Which program-line choice the exposure heat flag changes.
- The per-state methods that react to event `0x040c0001`, and whether live view changes at the warning state.
- How `getTemperatureState`'s four values map to the five states.
- The source of the OM-3's sixth area, and which areas the other bodies judge.
- How much each part draws (display, sensor, image engine, stabiliser). The firmware can't show it, so it needs a
  camera measurement.
- Whether the card settings import accepts the limits property.

## Address reference

| what | E-M5 III 1.7 | OM-5 II 1.1 |
|---|---|---|
| heat monitor task, start-up, mask write | `0x60064be2`, `0x60064b63`, `0x60064e27` | mask code `0x6006a841` |
| check, level, pick, debounce, state step | `0x600650be`, `0x600653c2`, `0x60065042`, `0x60064ef8`, `0x6006544f` | |
| A/D read, °C lookup | `0x60064f82`, `0x6006559b` | |
| command table | `0x600c027c` | |
| limits property `0x3722` registry entry | `0x600822ec` | `0x600893b4` |
| AD-to-°C table, state table | `0x600c02c0`, `0x600c0558` | `0x600d6630`, `0x600d68c8` |
| work struct, area records | `0xa263bc10`, `0xa263bc18` | |
| live state, saved state, restore | `0xa263bbfe`, `0xa263bc0a`, `0x600654ef` | |
| state getter, imager °C getter and its word, thermal °C word | `0x60064de2`, `0x60064dc6`, `0xa263bbfa`, `0xa263bbf6` | |
| save state and value | `0x60064cc6`, `0x60064ceb` | |
| window set, window check, window caller | `0x60064deb`, `0x60065619`, `0x602b85a4` | |
| heat monitor shell | `0x61402bc6` | strings `0x61663b07` |
| cached pack thermistor, read | `0xa263ba9c`, `0x6005e06a` | |
| BAT copy, BAT offset fix | `0x6005dff2`, `0x60065646` | |
| battery judge, threshold fill, pointer table (RAM), arrays | `0x6005dc58`, `0x6005dcba`, `0x61a02390`, `0x600bd17c` | |
| battery steps, ratchet, mode, pack band | `0x6005ded2`, `0x6005df72`, `0x6005dbd5`, `0x6005e01f` | band code `0x60060e7a` |
| release check, exposure heat flag, flag word | `0x6019ac9d`, `0x6043d7db`, `0x6217076c` | |
| still-exposure request builder, program-line input | `0x6043a95e`, `0x6041e8de` | |
| auto noise-reduction decision | `0x602bb83e` | |
| sequence heat handlers | `0x6098332e` to `0x6098360e` | |
| C++ temperature state print | `0x60812f05` | |
| registry without a flash bank that holds `0x3722` | `0x60079310` | |
| property lookup, settings-import override table, its flag | `0x6005be20`, `0xa262d85c`, `0xa2625858` | |
| task table, heat monitor record, `PER_WDT` record | `0x60038b5c`, record 23, record 25 | heat monitor task `0x6006a555`, entry field of its record at `0x60038dec` |
| `pwr` shell texts | `0x61444094` to `0x61444653` | `get_th` `0x61662e38` |

*Addresses used on this page.*

| body | limits registry (file offset in block 0) | °C table (file offset) |
|---|---|---|
| E-M1X 2.4 | `0x0006b4bc` | `0x000acce8` |
| E-M1 III 1.6 | `0x00069b00` | `0x000acc64` |
| OM-5 1.2 | `0x00066e2c` | `0x000ab340` |
| OM-1 1.9 | `0x000847f8` | `0x000f786c` |
| OM-3 1.1 | `0x00082744` | `0x001029dc` |

*Where the cross-body values sit, as offsets into each body's unpacked block 0.[^fw4]*

| what | OM-1 1.9 | OM-1 II 1.3 |
|---|---|---|
| mask write `0x1212` | `0x600705c6` | `0x60072048` |
| state table | `0x60118b24` | `0x6011c354` |
| limits registry entry | `0x600a5818` | `0x600a8224` |

*OM-1 and OM-1 II heat monitor anchors, block0 addresses.[^fw6]*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the E-M5 III 1.7 firmware, 2026-11-29.
[^fw2]: Read in the E-M5 III 1.7 firmware, 2026-11-30.
[^fw3]: Compared with the OM-5 1.2 and OM-5 II 1.1 firmware, 2026-11-29 and 2026-11-30.
[^fw4]: Searched for by pattern in block 0 of the last firmware of 12 bodies, 2026-12-06. The 11 with the limits run from the
    E-M5 II to the OM-5 II. The first E-M5 has no match.
[^fw5]: Traced in the E-M5 III 1.7 firmware, 2026-12-06.
[^fw6]: Compared in the OM-1 1.9 and OM-1 II 1.3 firmware, 2026-12-06. The heat monitor code was disassembled from
    both and compared with addresses masked out.
[^fw7]: Checked 2026-12-06 against the current test firmware (byte compare with the program it is built from) and every
    card-mod source in our repository.
[^cam1]: Measured on our E-M5 III using XF2 test firmware, 2026-12-04.
[^cam2]: Seen on our E-M5 III, 2026-12-06. The logger ran as a card mod during the sleep checks.
[^ext2]: E-M5 Mark III instruction manual, specifications of the BLS-50 battery.
[^ext1]: E-M5 Mark III instruction manual (OM Digital Solutions), sections on the temperature warning and noise reduction.
[^ext3]: [Owner’s report and source](../firmware/settings-and-menus.md#property-hash-layout), stock E-M5 III 1.7, 2026-12-11. We haven’t reproduced the report or seen it tested with heat limits.
[^inf1]: Inferred, 2026-11-30.
[^inf2]: Inferred, 2026-12-06.
[^inf3]: Inferred, 2026-12-06.
[^fix2]: Read in the E-M5 III 1.7 main program, 2026-12-29. Request numbers are the main program's own. They aren't `bc com`
    ids or wire bytes.
[^fix1]: Corrected 2026-12-29 from the E-M5 III 1.7 code. The older reading is in [History](#history).

## History

- 2026-12-29: we said auto noise reduction and the temperature window follow the "thermal temperature", which can come from
  the battery pack. In the 1.7 code both use the imager temperature reported by the IS controller. The task table address was that of the
  first record's entry field, 12 bytes after the start of the table. The limits were said to be in 12 bodies. We searched 12
  and found them in 11. Requests 36 and 51 were called IS controller commands, but they are the main program's own numbers.
- 2026-12-29: we said the debug ways to change the limits last only until power-off, and that nothing short of new
  firmware could change them for good. An owner's report of an import that outlasted a power cycle leaves that open. We
  also called two `ccdtemp` commands safe. They only print, as read in the code, but they aren't on the shell page's
  safe list.
- The heat monitor was first described with five watched sensors. Only two are judged.
- The limits were first thought to be replaceable by a factory value. They live in a registry with no flash bank and
  return to the program default at every power-on.

