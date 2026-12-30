# Wi-Fi debug shell

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

The E-M5 III has a hidden debug console, most likely left over from development. A small text file on the SD card makes
the camera start its own Wi-Fi network, and a laptop on that network can then type commands into the camera. The code
is in the stock 1.7 firmware, so nothing has to be flashed.[^fw1] One owner reports the shell working on 1.7, and another,
on stock 1.7, reports side effects of the card file.[^inf3][^inf6]

> [!WARNING]
> The network has no password, and we can't promise that it stays off once the card file is removed. We know of no
> tested way to turn it off for good. Read [Turning the network off](#turning-the-network-off) before you try this.
> Some commands can damage the camera, so type only the lines listed under
> [Which commands are safe](#which-commands-are-safe).

We learned about the shell from fishcu/oly_fw_analysis and a forum user's report of it working on an E-M5 III
1.7.[^inf3] On our own E-M5 III it ran alongside normal shooting and became our main test tool (see
[First camera test](#first-camera-test)).[^cam1][^cam3] With our [card mod loader](card-mods.md) installed, a Wi-Fi
Shell row on the "K. Mods" menu page starts the same network at the next power-on, with no file on the card.[^cam4]

## Summary

- A settings file in the card's `PARAMDT` folder sets one internal camera setting, and the camera starts its own Wi-Fi
  network with no password and a text console on network port 23.[^fw1][^cam1]
- An owner with stock 1.7 reports that the setting was still active at the next power-on without the file. We
  have no record of whether the network came back too, and no result from our own camera
  ([Turning the network off](#turning-the-network-off)).[^inf6]
- The shell answers with the prompt `USR>` and lists 58 commands. It takes one connection per power-on and cuts each
  line at 31 characters.[^cam1][^cam2]
- Some commands write flash or settings, and `flash running` erases the factory calibration, which no update file
  restores.[^fw5][^fw6] The same command name can be harmless with one word and harmful with another, so
  [the safe list](#which-commands-are-safe) gives whole lines.
- The command `take dbgmode 1` makes the camera report each step of a shot to the laptop as it happens. We used it to
  trace our [Live ND](live-nd.md) test runs, and the camera shoots normally while a laptop is connected.[^cam1][^cam3]
- A shell command (`ui key skey`) presses and releases any button through the same path the real buttons use. It has not
  been tried on the camera yet.[^fw8]

## Turning the network off

Nobody has shown that deleting the card file turns the network off for good. Until you have checked your own camera,
assume that the open network can come back whenever the camera is switched on.

- **Owner's report.** On a stock E-M5 III 1.7, the last imported setting was still active at the next power-on
  with no file on the card.[^inf6] Our note of the report doesn't say whether the network itself came up again.
- **The code.** On the PEN-F the import only changes settings in memory, and no write to flash
  was found on that path. The E-M5 III uses the same import pattern, so we expected the setting to be gone after
  power-off.[^inf1][^inf2] The report says otherwise, and we can't explain the difference. In the E-M5 III code the call
  that starts the network is queued only after an import has found a file on the card.[^fw12] That suggests the network
  would stay off without the file even if the setting survived, but this too is only a reading of the code.
- **Our camera.** Nothing on this question. We have used the card file on many runs, and none of our records
  says what happened at the next power-on without it. The one switch-off we recorded was the mod loader's menu row on a
  modified 1.7 build. With the row set to Off, the network was gone.[^cam4] The test procedure asks for a restart at that point. The row doesn't use the
  card file, so that result doesn't cover the import.
- **Not checked.** Whether pulling the battery, resetting the camera from its menu or installing firmware
  clears an imported setting. In the code, a new import replaces everything imported before it
  ([settings and menus](../firmware/settings-and-menus.md#property-hash-layout)).[^fw11] So the same file with the last
  `1` changed to `0` should keep the network off for that power-on. We can't say what happens after that, and we know of
  nobody who has tried it.[^inf7]

We know of no command that stops the network while the camera is on.[^fw2] Switching the camera off ends the session,
but it tells you nothing about the next power-on.

## Start-up from the card file

At power-on the camera looks for settings files in a folder called `PARAMDT` on the card. Each line in such a file
sets one of the camera's internal properties. One of those properties tells the camera to start a debug Wi-Fi network.
Once the camera is ready, it brings up an open network and listens for a connection on port 23, the usual port for a
plain text console.

The start-up runs in four steps on the E-M5 III 1.7.[^fw1]

1. **Card file.** At startup the parameter importer looks for `PARAMDT\CP??????.CSV` on the card. The folder and
   pattern strings are used by the DCF file search in `dcfnum.c`. Each line is `label,ID,count,value`. The label is
   ignored.
2. **Import.** A message handler runs the import step. When the import returns 0, it queues a callback.
3. **Callback.** The callback reads property 63857 (`0xf971`). If it is non-zero, the callback waits until readiness
   bit 7 is set, by polling. It then calls the two Wi-Fi start functions. The second one fills the Wi-Fi request block
   (216 bytes) and starts the debug network.
4. **More properties.** The callback then reads property 63873 (`0xf981`), the 8 KB console log switch, and bit 31 of
   property `0x7b64`.

The console log switch would be set by a line of the same form, `dbg log,0xF981,1,1`, and the stock `dbgterm` writer
can save the log. On the PEN-F, 1 fills the log once and 2 makes it circular. We haven't tried it, and the E-M5 III
values aren't checked.[^inf1]

See also: [OS and framework](../firmware/os-and-framework.md#debug-consoles).

The card mod loader's Wi-Fi Shell row doesn't use the card file or the callback. Its task waits for the same readiness
bit 7 and then calls the same two start functions.[^fw2]

The same Wi-Fi starter is reachable from a shell command with the sub-commands `init`, `start`, `info` and `auto`.
`auto` is the second start function.[^fw3]

The owner who reported the surviving setting also says that the camera cannot shoot with the shell file on the card.
Switching to shooting over Wi-Fi timed out after 30 s.[^inf6] On our camera the body shutter worked while the network
and a session were up.[^cam1] We haven't tried to reproduce the timeout.

The forum report describes an open Wi-Fi network and a debug console on port 23. It says that the phone app, OI.Share,
still connects.[^inf3] The
camera sometimes needs a brief battery pull before boot.[^inf3]

## The shell

The shell is the user shell (`Tsk_USHL`), with a table of 58 commands.[^fw3]

```
echo help lens aud cam bas pwr bc take stbd per res app usb prm flash rec file sc exp dbg ui mec fcs dbgall
sdet osd mdet face play mddyna disp tpc sdk efct buff api c3d sync usr damage spc mcon wifi qr olis mvr pos
avm iseq img movp md_sve digizoom zoom move albm syscall
```
*The 58 user shell commands, in table order.*

The PEN-F analysis traces the port-23 listener into the same shell. For the E-M5 III this is inferred.[^inf2]

### First camera test

The record of this first test doesn't name the firmware. It was probably stock 1.7, because a readout from half an hour
later calls itself the first shell run on one of our own builds.[^inf8] The card file started the network, and the
laptop joined it by DHCP. The laptop got `192.168.0.3`, the router was `192.168.0.10` and the mask /24.[^cam1]

- `nc 192.168.0.10 23` connected, with no refusal.[^cam1]
- `nc -c 192.168.0.10 23` gives the prompt `USR>`.[^cam1] The shell needs a carriage return (CR) at the end of a line.
    A line feed (LF) alone is ignored.
- `echo hello` returns `hello`.[^cam1]
- `help` lists the 58 user commands, exactly the table above.[^cam1]
- `help <command>` just reprints the command list. Per-command help has another form, not traced yet.[^cam1]

The camera accepts one connection per power-on.[^cam1] After the first `nc` session is closed, a new connection gets no
answer until a power cycle. The prompt appears only after the first Enter. So scripts must be the first and only
connection.

The user shell cuts each line at 31 characters.[^cam2] A longer line silently loses its end.

### Where we have used it

| firmware on our E-M5 III | started by | what we ran |
|---|---|---|
| not recorded, probably stock 1.7[^inf8] | card file | the first test above, `take dbginfo`, and a `take dbgmode 1` trace of normal shots[^cam1] |
| modified 1.7 builds | card file | traces of Live ND test runs[^cam3], and `file memdump`, `c3d dbgall` and `disp get` while working on the profile editor[^cam2] |
| modified 1.7 build with the mod loader | menu row | the network and shell with the row On, and no network after setting it Off[^cam4] |
| stock 1.7 with only the mod loader added | menu row | `cam dbginfo` and `pwr get_th`[^cam6] |
| XF2 test firmware (the OM-5 II 1.1 software) | card file | `cam cycle`, `cam dbginfo`, `mvr dbginfo` and `sdk power_info`[^cam5] |

*Main uses of the shell on our camera.*

Some of these lines aren't on the [safe list](#which-commands-are-safe), because we haven't checked them for side
effects.

No run is recorded outright as unmodified stock 1.7. Of the two outside reports, only one says that the camera was
stock.[^inf3][^inf6]

## Risks

The network has no password, so anyone in range can type commands into the camera while it is up. Use it only where
nobody else is in Wi-Fi range, keep the session short, and switch the camera off after.

### Which commands are safe

Type only the lines in this table, exactly as written, with nothing added. An extra word can turn a harmless command
into one that changes something.

| line | what it does | how we know |
|---|---|---|
| `help` | lists the commands | run on our camera[^cam1] |
| `echo hello` | prints `hello` | run on our camera[^cam1] |
| `take` | prints its own help | run on our camera[^cam1] |
| `take dbginfo` | prints the shooting sequencer's state | run on our camera[^cam1] |
| `take dbgmode 1` | turns on the live shooting trace, held in memory only | run on our camera[^cam1] |
| `sdk power_info` | prints the sleep, power and supply state | run on our camera using XF2 test firmware, and read in the 1.7 firmware, but not run on 1.7[^cam5][^fw12] |
| `damage get` | prints the fault history | read in the 1.7 firmware, not run on a camera[^fw12] |

*Lines that print information. `take dbgmode 1` also sets one word in memory.*

The last two are less certain, because as far as we know nobody has run them on 1.7.

**`sdk dbgall` isn't on the list.** It prints system, lens and card reports, with the [shutter
count](../hardware/shutter.md#shutter-count-and-the-other-counters) among them. We found no write to flash, the card or
the settings in the code we followed. But it isn't purely passive. If the camera has no external flash details yet, one
report briefly switches the flash-unit control on and off, and the last report hands a request to another part of the
firmware. We haven't followed either request to its end or run the command on a camera, so leave it alone.[^fw12] Its
output also includes serial numbers. Remove serial numbers before you share any output from the shell.

`file memdump` reads memory and writes it to a file on the card. It has [its own section](#dumping-ram-to-the-card).
[User shell commands](shell-commands.md) covers all 58 commands, with what each one can change.

### Never run

> [!WARNING]
> `flash running` erases the factory calibration. That data is unique to the camera, and no update file restores it.
> Never run any `flash` subcommand.

These write the camera's flash or settings.[^fw5]

- `flash` with any word. On the PEN-F even its dump can remap or rewrite blocks.
- `prm setval`, `prm setstr` and `prm clear`. `prm clear` includes a flash target. Leave the whole `prm` command alone.
- `bas load` copies a script file from the card into a flash resource. `bas del` removes it.
- `res write` and `res erase` change the resource store (fonts, sounds and lens tables).
- `mec dmgclear` and `mec dmgset` touch the damage state.
- The settings store's `size` query looks harmless, but it can replace your settings with defaults, which are saved when
  you switch off ([Gotchas](../reference/gotchas.md#menus-and-screens)).

These delete files, write the card, move parts, force the camera into another state or post commands to it.

- `file rm`, `file rmdir`, `file format` and `file chmod`.[^fw5] `file memdump` is the only `file` command we have used,
  and [its own section](#dumping-ram-to-the-card) says how.
- `mec motor`, `mec shutter` and `mec test`, which drive the shutter and mechanics.[^fw5]
- `sdk` with anything except `power_info`, and `sdk` on its own. `shutdown`, `sleep` and `charge_sleep` change
  the power state, `event` and `callback` send events into the camera's software, and `macro rec` writes the card. A
  number after `sdk` can select a command too.[^fw5][^fw12]
- `take exec`, `take ps`, `take pe` and `take func exec`, and `dbg test`, `dmyp`, `dmyw`, `nmip` and `nmiw`
  ([why](#commands-for-live-nd-and-hhhr)).[^fw4]
- `usb` and `tpc`, which control the USB connection and its mode.[^fw5]
- `stbd`, which can charge the flash tube, and `pwr chg_*`, which controls battery charging.[^fw5]
- `bc clk`, `bc rst` and `bc boot`, which act on the stabiliser chip.[^fw5]
- `cam`, `zoom exec` and `lens`, which can drive the sensor and the lens.[^fw5] That includes `lens firmup`. In the
  1.7 code it only prints the state of the last lens update, but we have no record of anyone running it
  ([more](../firmware/accessory-updates.md#failure-record)).[^fw13] The two `cam` lines in the
  [table above](#where-we-have-used-it) are the only ones we have run, and they aren't on the safe list.
- `ui key skey`, which presses buttons. Nobody we know of has tried it, and a power, cable, card or lens code fakes that
  event ([why](#key-codes)).[^inf1]
- A line that is only `:`, which opens the system shell and its commands for writing memory.[^inf1]

`olis`, `albm`, `pos save` and `spc write_*` write the card.[^fw5] We found no flash writes in `usr` or `syscall`, but
there is no reason to use them here.[^fw5] Leave alone anything else that isn't in the table above.

The `flash` command runs a NAND erase, write and read test ("PureNAND Running Start") on `0x40060000`, the first block
of the calibration store.[^fw6] The OM-5 has the same test.[^fw6]

The flash is NAND behind a controller. The firmware reads it in 2048-byte pages.[^fw6] So `file memdump` on
`0x40000000` is not a known way to read it. A flash backup needs the firmware's own read function.[^fw6]

The shell runs inside the normal firmware, so it is no help if the camera won't boot.

## How to try it

Read [Turning the network off](#turning-the-network-off) first. **The network has no password, and it may come back after
you remove the file.**

You need a spare card, a laptop and a place where nobody else is in Wi-Fi range. The laptop will probably lose its
internet connection while it's on the camera's network, so keep this page open or save it first. If you use OI.Share,
check that it connects before you start. One owner found that the camera couldn't shoot with this file on the
card,[^inf6] though ours took a photo with its own shutter button.[^cam1]

These steps use the card file on stock 1.7, with nothing flashed. With the card mod loader, follow step 2 first. Then
set the Wi-Fi Shell row in K. Mods to On, switch the camera off and on again, note the network's name and how long it
takes to appear, and go to step 4.[^cam4]

1. **Card.** Use a spare card, formatted in the camera. On a computer, create the folder `PARAMDT` at the card root
   and the file `PARAMDT\CP000001.CSV` with one line, as plain text with a Windows or Unix line ending. Check
   that the computer hasn't added `.txt` to the name.

   ```
   Wifi shell,0xF971,1,1
   ```

2. **Location.** Work at home, with nobody else in range. Unplug the laptop's network cable and turn off any
   connection sharing, so that the camera's open network isn't joined to yours.
3. **Power on** with the card in. If no new network shows within about 1 min, power off, pull the battery for about
   10 s and try again. Note the network's name and how long it took to appear, for the check in step 6.
4. **Connect.** Join the camera's open network and run `nc -c 192.168.0.10 23` on a Mac, or `nc -C 192.168.0.10 23` with the
   OpenBSD `nc` that Debian and Ubuntu package. The shell needs a carriage return at the end of each line, and that is
   what the option adds. On some other versions `-c` runs a program instead, so check yours first.[^ext1]
   `telnet 192.168.0.10 23` also worked for us, on XF2 test firmware.[^cam5] The camera was at that address on ours. If
   it doesn't answer, try the gateway address the laptop was given. Press Enter, and the prompt `USR>` appears. You get
   one connection per power-on, so if you close it, switch the camera off and on before connecting again.[^cam1]
5. **Type** `help`, then `echo hello`. The first lists the 58 commands and the second answers `hello`. We
   also saw an extra "unknown Command" after some answers, and put it down to the line ending that `nc -c` sends.[^cam2] If
   you see it with no answer, the camera didn't recognise your line. For anything more,
   use only the lines under [Which commands are safe](#which-commands-are-safe).
6. **Turn it off and check.** If you used the card file, switch off and delete `PARAMDT\CP000001.CSV`. If you used K.
   Mods, set Wi-Fi Shell to Off and switch off. While you are still out of everyone's range, switch on again and watch
   the laptop's Wi-Fi list for at least as long as the network took to appear when you turned it on. Check that OI.Share
   still connects.

If the network comes back in step 6, we have no tested way to stop it. If you used the card file, [Turning the network
off](#turning-the-network-off) has one untested idea, importing the same file with a `0`. Keep the camera switched off
when other people are in range. If it doesn't come back, that is a good sign for that one power-on, not proof for every
later one.

## Commands for Live ND and HHHR

The command we use most is the one that makes the shooting sequencer print every step as it happens. The text
arrives on the laptop, so it survives even if the camera locks up or resets. The commands below were checked for
side effects before we used them.

Read from the firmware and its block0 strings.[^fw4]

- **`take`** with no argument prints its own help: `func ...`, `dbgmode`, `dbginfo`, `exec COM` and `ev_qname NAME`.
    It also accepts `cont_dbgmode`, `ps` and `pe`.[^fw4]
- **`take dbginfo`** is print-only.[^fw4] It prints the shooting-sequencer state, the event mask and the pending
    imdfunc queue and command. Then it calls seven status printers (job, flag manager, capture counters). No writes
    were found two call levels down.
- **`take dbgmode`** with no value prints the current value. `take dbgmode 1` sets a RAM word that turns on the
    "TAKE_MAIN sequence dbg log", the `.post(%d)`, `.exec(%d)` and `.ipost(%d)` event trace.[^fw4]
    - Four readers in the state dispatcher test only bit 0. They print the state name (state table entry +4) and
        `.exec(n)`, `.ipost(n)` or `.post(n)`, plus `old -> new` on a state change.
    - The trace has no other effect, apart from the time the prints take.
    - Only the `take` command and its init write the word.
- **Do not run** `take exec`, `take ps`, `take pe` or `take func exec`. They post commands to the sequencer.
- **`dbg`**: `dbg put put|off` sets the DBG_PUT output state. `dbg info ...` prints block information.[^fw4]
- **Never run** `dbg test`, `dmyp`, `dmyw`, `nmip` or `nmiw`. They raise dummy warnings and NMIs on purpose.[^fw4]
- **System shell.** A line that is only `:` switches the session to the system shell dispatcher.[^inf1] It has
    `mdump4/2/1` and `mem_get4/2/1` (read memory), but also `mem_put*`, `nmiset`, `arm load*` and `shelloff`. It is
    not tried. Whether its output reaches the Wi-Fi session is unknown, because its `ps` writes straight to the UART.

For a Live ND run, connect, run `take dbgmode 1`, then run the armed capture.[^inf1] The event trace arrives on the
laptop, so it survives a reset or battery pull. During a hang, `take dbginfo` shows the state and event mask if the
shell task still runs.

`take dbgmode N` stores N unmasked.[^fw7] The four stock readers test bit 0 only, so the upper bits are free as
console switches for our builds. Our Live ND builds use bit 1 as the LV Simulation switch. The trace prints with the
firmware's sprintf and puts, with call frames copied from the stock trace code. The system shell's `mem_get4 <addr>`
and `mdump4 <addr> (<size>)` print through the UART path, so they are not expected to reach the Wi-Fi session.[^fw7]

## Sequencer trace

`take dbgmode 1` streams the native shooting-sequencer trace to the port-23 session as it happens.[^cam1] It shows
state names, `.exec(n)`, `.ipost(n)` or `.post(n)` per event, and ` -> NewState` on every change. A normal single shot
reads as follows.[^cam1]

```
Idle → RdyStart → RdyFcsRdy1-3 → RdyTrig2Wait → RdyFcsTake → Standby → StlRdy1 → StlRdy2 → StlTakeCave →
StlEnd1 → StlEnd2 → RdyTrig2Wait → RdyAbort → RdyEnd → Idle
```

`take dbginfo` prints the sequencer status.[^cam1] It includes a `history` line of recent events and the burst fields
`continue_mode`, `uhs_cont_speed`, `capture_count`, `stop#req` and `uhs_cam_packet_queue`.

The body shutter works normally while the debug network and session are up.[^cam1]

So a Live ND or HHHR test run can be traced on the laptop with no logging code in the build, and the trace survives a
reset or battery pull.[^inf1] It has been used on armed Live ND test runs, and a fault at capture start was found
this way. So it works on armed builds.[^cam3]

## Dumping RAM to the card

`file memdump` writes a block of the camera's memory to a file on the card. We used it to read the colour tables
behind the profile editor.

`file memdump NAME ADR LEN` writes LEN bytes of RAM to the card.[^cam2] ADR is hex and LEN is decimal. The output is
binary-safe, checked against block0 code.

The 31-character line limit matters here. Keep names short, as in `file memdump A a4423ec0 262144` (30
characters).[^cam2] A longer line silently loses the end of LEN, so `262144` became `2`. `status = 0x0000` means
success. We put the "unknown Command" after it down to the extra line ending that `nc -c` sends.[^cam2]

## Simulated button presses

Being able to press buttons from the laptop would allow a remote test rig that steps through menus without anyone
touching the camera. **Don't run these commands on your camera.** This section is a reading of the firmware. A press
sent without its release can leave a key held, and some codes fake the power, cable, card or lens signals.

The user shell's `ui` command can press and release the camera's buttons through the same path the real buttons use.
Its sub-commands are `key`, `jog`, `out`, `led`, `sound` and `help`.[^fw8] This was read in block0 and has not been
tried on the camera yet.

```mermaid
flowchart LR
  CB["Key-line callbacks"] --> IMG[("Key group bit images")]
  SKEY["ui key skey"]:::focus --> IMG
  IMG --> UIIN["UI_IN task"]
  UIIN --> Q[("App event queue")]
  Q --> HLS["HLS_EVENT task"]
  classDef focus stroke-width:3px
```
*Real presses and `ui key skey` (bold outline) meet at the bit images. Arrows show data flow. The table says who starts each.*

| from | to | what moves | path | started by | how often |
|---|---|---|---|---|---|
| key-line callbacks | bit images | key bits | group image, then bit 0 of UI_IN's event flag[^fw9] | key-line interrupt | each interrupt |
| `ui key skey` | bit images | one key bit | group image under an interrupt lock, then UI_IN's event flag[^fw8] | shell command | each command |
| bit images | UI_IN task | changed group image | UI_IN's event flag, bit 0[^fw9] | UI_IN waits on the flag | each flag set |
| UI_IN task | app event queue | press, release and change events | 12-byte message through `OlyQeWrCpu`[^fw9] | UI_IN's key decoder | each decoded change |
| app event queue | HLS_EVENT task | app events | `appevent::Wait_Event`[^fw9] | HLS_EVENT waits on the queue | each event |

*How a key press moves from the key matrix to the app.*

### Key groups

The key-matrix module (UI_IN) keeps one bit image per key group.[^fw8] Its table has 12-byte records
`{u32 entry lists, u32 image, u8 bytes, u8 bits, u8 count}` for five groups,
which are power, gio (3 bytes), adc, dial and ext.

When an image changes, the module decodes it into app events in its dispatcher.[^fw8]

- `0x2000000 | code` is a press.
- `0x2010000 | code` is a release.
- `0x2020000 | code` is a change.

The dispatcher also sends a half press first when the full press arrives alone, and posts the events.[^fw8]

### The skey command

`ui key skey <code> <state>` calls the key-set function with the code and state.[^fw8]

1. It finds the key's group and bit.
2. It copies the group image.
3. It sets or clears the bit. State 1 is pressed, and the entry's polarity byte is applied.
4. It writes the image back under an interrupt lock.
5. It sets UI_IN's event flag.

UI_IN's own task then handles it exactly like a real press. So `skey` simulates the key matrix, not a GUI event.[^fw8]
Numbers take `0x` for hex. The mode dial is the special code `0x2021901`, with the dial position as the state.

Other `ui key` sub-commands:[^fw8]

- `gkey <code>` gives the current state of a key.
- `gtbl` prints the key table.
- `debug <n>` sets the key log level, which prints every app event as it is sent. This is good for checking which code
    a real button makes.
- `pwr_fact` gives the power-on factor.
- `spkey`, `multi1` and `multi2` are special shutter callbacks. Don't use them.

### Key codes

Key names have 4 letters in the firmware's name table.[^fw8]

| name | code | key |
|---|---|---|
| Trg1 | `0x100` | half press |
| Trg2 | `0x101` | full press |
| MdDi | `0x1901` | mode dial |
| Cut1, Cut2, Cut3 | `0xb`, `0x1209`, `0x120a` | Fn and REC style buttons |
| Cut4, Cut5, Cut8 | `0x120b`, `0x1224`, `0x1227` | Fn and REC style buttons |
| Levr | `0x1223` | lever |
| Play, Menu, Eras | `0x87`, `0x89`, `0x84` | |
| Info, Ok | `0x1205`, `0x4` | |
| Up, Down, Left, Rigt | `0x5`, `0x6`, `0x7`, `0x8` | |

*Key codes from the firmware's name table. Which physical button each Cut code is needs `ui key debug` on the camera.*

Never inject Powr `0xc`, LpSw `0x121c`, UsbC `0x400`, Hdmi `0x501`, MdaC `0x1506`, LnsC `0x2202` or the other cable,
card or lens codes in the table.[^inf1] They fake power, cable, card or lens events. Each press needs its release (state
0). A press with no release stays held until a power cycle, or until a real key in the same group changes.

### Dials and touch

Dials are not keys.[^fw8] The front and rear dials go through the jog driver, which posts `0x2030000 | 0x1902` or
`0x2030000 | 0x1903`. `ui jog` only has `start`, `stop`, `count` and `debug`. So there is no stock way to turn a dial
from the shell. In menus the arrow keys do the same job. A dial turn would need a small helper in one of our builds.

The touch panel has a driver of its own, with `[TP]` strings.[^fw8] It has been traced since, and
[Small body devices](../hardware/small-devices.md#touch-panel) describes it.

### From the key line to the app

The key lines raise interrupts in a block with two pairs of channels, at `+0x00` and `+0x80`.[^fw9] The status is at
`+0x08` and `+0x88`, written back to clear. That this is a GPIO edge-interrupt block is inferred.[^inf4]

- The interrupt handler calls the callback registered for each channel.[^fw9] Registration also zeroes `+0x00` and
    `+0x04` (or `+0x80` and `+0x84`) and makes one setup call with the arguments (0, 3, 1). UI_IN registers its own
    callback for its gio lines.
- Other key sources register their own callbacks.[^fw9] Two per-channel callbacks sit in records of 56 bytes each,
    likely for the adc keys.[^inf4] The power key's callback goes through a function that takes cross-core lock 8. Its
    reader fills the power image.
- Each callback updates the group's bit image and sets bit 0 of UI_IN's event flag (a u16).[^fw9]
- The UI_IN task loop waits on that flag (bit 0, no timeout) and clears it.[^fw9] It runs the key decoder, which
    leads to the dispatcher above, and then the jog handler. A progress word goes 1 → 2 → 3 on each pass.
- App events go out through a function that allocates a 12-byte message `{u16, u32 event, u32 argument}`.[^fw9] It
    writes the message to a u16 queue with `OlyQeWrCpu`. The HLS_EVENT task reads that queue in `appevent::Wait_Event`
    (also `Wait_ExecuteEvent`). The `api_*.c` modules (api_rec, api_play, api_disp and others) use the same queue id.
- The event poster drops two event codes (`0x40d00b5` and `0x40d00b6`) while a state byte is 119 and a check with the
    value 3008 is set.[^fw9] What that state means is open.

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7 and 16 other cameras. Older form on the E-P5 and E-M10. Not on the E-M5. [All cameras](../bodies/cameras.md).*

The shell is not unique to the E-M5 III. The PEN-F has the same shell, traced in earlier community work, and older
bodies carry the commands even where the way in differs.

| camera | shell | notes |
|---|---|---|
| E-M5 III 1.7 | works | reported on 1.7 by another owner. We used it on our camera, but didn't record the firmware for the first run |
| PEN-F | same shell | traced in earlier community work |
| E-M5 II 4.1 | commands present | its Wi-Fi works differently, so the way in still has to be found |
| E-M5 (Mark I) 2.3 | commands present | no Wi-Fi at all |

*The debug shell on other Olympus bodies. The PEN-F row comes from earlier community work.[^cam1][^inf3][^inf6][^fw10]*

- **E-M5 II 4.1.** The shell commands (`skey`, `memdump`, `sdk api`) and the card updater are present.[^fw10] Wi-Fi
    runs on the MN103 itself (a BCM43362 over SDIO, with no ARM). So the property-callback entry route must be found
    again.[^inf5]
- **E-M5 (Mark I) 2.3.** The shell commands are present, and there is no Wi-Fi code at all.[^fw10]

See also: [Older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i).

## Open questions

- Whether the network comes back after the card file is removed, and what clears an imported setting
  ([Turning the network off](#turning-the-network-off)).
- The form of per-command help in the shell.
- Whether system shell output reaches the Wi-Fi session.
- The E-M5 III values of the console log switch.
- Which physical button each Cut code is.
- How a half-press app event reaches the shooting sequencer.
- What the event poster's state byte and the 3008 check mean.
- The entry route into the shell on the E-M5 II.

## Credits

We learned about the shell from fishcu's oly_fw_analysis project. A forum user reported it working on an
E-M5 III before we tried it.[^inf3]

## Further reading

- [Buttons](../guides/button-press.md) follows a button press from the key to the app, which is the path
  the remote presses use.
- [Taking a photo](../guides/taking-a-photo.md) explains the shooting sequencer whose trace the shell prints.
- [Modifying the firmware](../firmware/patching-techniques.md), sections 11, 16 and 17, covers watching runs live,
  card files and remote presses.

## Address reference

E-M5 III 1.7 block0 addresses (base `0x60021020`) unless a body is named.

| item | address |
|---|---|
| folder and pattern strings | `0x6073e6c8`, `0x6073e6d4` |
| DCF search (`dcfnum.c`) | `0x60615f6d`, called from `0x60615b1b` |
| import message handler | `sub_6005add3`, called from `0x6005d65d` |
| import step | `0x6005bddf` |
| callback queueing | `0x600691c8` |
| callback | `0x6005bafb` |
| property read | `0x6005ce6b` |
| readiness wait, poll | `0x60045d92`, `0x60051a24` |
| Wi-Fi start functions | `0x6122e9b6` (`[],4`), `0x6122e9f6` (`[a2],8`) |
| Wi-Fi request block (216 bytes) | `0xa25c3c2c` |
| console log switch read | `0x60022f9f` |
| Wi-Fi shell command handler | `0x6122ec89` |
| user shell command table | `0x601fbe38` |

*Card file start-up and the shell.*

| item | address |
|---|---|
| `flash` handler, table | `0x6005a245`, `0x601fab64` |
| "PureNAND Running Start" | `0x60059a44` |
| first calibration block | `0x40060000` |
| `flash` NAND test (OM-5) | `0x6005b70a` |
| NAND page reads | `0x60022180`, `0x60022451` |
| `file memdump` start of flash window | `0x40000000` |

*Flash risks.*

| item | address |
|---|---|
| `take` handler, help, help text | `0x602a158b`, `0x602a168b`, `0x6044fceb` |
| `take dbginfo` | `0x602a169b` |
| sequencer state (u16), event mask | `0x62107744`, `0x62107750` |
| status printers | `0x60227bb0`, `0x602a747d`, `0x602c4e43`, `0x602bbe53`, `0x602a2085`, `0x602a19a5`, `0x602aee91` |
| `dbgmode` word (u32, RAM) | `0x62107754` |
| trace strings | from `0x6044fc8d` |
| trace readers | `0x602a0ff9`, `0x602a1125`, `0x602a1256`, `0x602a13ba` |
| trace init | `0x602a0f48` |
| `dbgmode` store | `0x602a1898` |
| sprintf, puts | `0x600e054f` (`[],12`), `0x60022fbf` (`[a2,a3],28`) |
| stock trace call copied | `0x602a101d` |
| `dbg` handler | `0x61401a03` |
| DBG_PUT output state | `0xa2566018` |
| system shell toggle byte | `0xa25b8800` |
| system shell print path (UART) | `0x60055947` → `0x60056f8f` |

*Commands for test runs.*

| item | address |
|---|---|
| `ui` handler, sub-command table | `0x61408cf3`, `0x601b7bd0` |
| `ui key skey` | `0x61408f79` |
| key set, find, write back | `0x60120327`, `0x60120dea`, `0x60120cef` |
| UI_IN event flag (u16), set_flg | `0x60040dd4`, `0x60051078` |
| number parser | `0x60102915` |
| `gkey` | `0x60120227` |
| key log level byte | `0xa2652cd8` |
| key name table | `0x60251248` |
| UI_IN module | `0x6011f000` to `0x60122000` |
| key group table | `0x601b8320` |
| images power, gio, adc, dial, ext | `0xa2652f38`, `0xa2652f34`, `0xa2652f2c`, `0xa2652f2d`, `0xa2652f30` |
| dispatcher | `0x60120ad3` |
| JOG_SendEvent | `0x6011fe86` |
| touch panel strings | `0x601fa531` |

*Key injection.*

| item | address |
|---|---|
| key-line interrupt block | `0x9bd00000` |
| interrupt handler | `0x601231e0` |
| callback table, registration | `0x620b2860`, `0x601230ab` |
| setup call in registration | `0x60071fa6` |
| UI_IN gio callback, registered at | `0x60120011`, `0x6011faf1` |
| adc callbacks, records | `0x60121305`, `0x601213bd`, `0x620b27a8` + 56 × n |
| power key callback, lock function, reader | `0x60121f0d`, `0x60063d13`, `0x60063d81` |
| UI_IN task loop | `0x6011f9d8` |
| key decoder, jog handler | `0x6012092f`, `0x6011fb2d` |
| progress word | `0x620b2784` |
| event poster, message writer | `0x60046008`, `0x602e39b9` |
| app event queue id | `0x60040f24` |
| `appevent::Wait_Event`, `Wait_ExecuteEvent` | `0x602e2f49`, `0x602e32f6` |
| event drop state byte, check | `0xa25b897e`, `0x602e69f9` |

*From the key line to the app.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware, 2026-11-11.
[^fw2]: Read in the firmware, 2026-11-22.
[^fw3]: Read in the firmware.
[^fw4]: Read in the firmware and its block0 strings, 2026-11-12.
[^fw5]: Read in the firmware, 2026-11-25.
[^fw6]: Read in the firmware, 2026-11-23.
[^fw7]: Read in the firmware, 2026-11-12.
[^fw8]: Read in block0, 2026-11-17. Not tried on the camera.
[^fw9]: Read in the block0 disassembly, 2026-11-19.
[^fw10]: Read in the firmware, 2026-11-21.
[^fw11]: Read in the decompile, 2026-12-11.
[^fw12]: Read in the decompile and checked against the stock 1.7 block0 image, 2026-12-23. Static reading, not tried on
    the camera.
[^cam1]: Seen on our E-M5 III, 2026-11-12. The record of the first test doesn't name the firmware.
[^cam2]: Seen on our E-M5 III with a modified 1.7 build, 2026-11-19.
[^cam3]: Seen on our E-M5 III with modified 1.7 builds, on armed Live ND test runs since 2026-11-12, recorded 2026-11-19.
[^cam4]: Seen on our E-M5 III with a modified 1.7 build and the mod loader, 2026-11-22.
[^cam5]: Seen on our E-M5 III using XF2 test firmware, 2026-11-30. XF2 is based on the OM-5 II 1.1 software, so this is not
    a 1.7 result.
[^cam6]: Seen on our E-M5 III with stock 1.7 and our mod loader, 2026-12-06.
[^fw13]: Read in the E-M5 III 1.7 firmware, 2026-12-09. Not run on a camera.
[^inf1]: Inferred.
[^inf2]: Inferred for the E-M5 III from the PEN-F analysis.
[^inf3]: Reported by a forum user on the E-M5 III 1.7, 2026-11-01. Not checked by us.
[^inf4]: Inferred, 2026-11-19.
[^inf5]: Inferred, 2026-11-21.
[^inf6]: Reported by a stock E-M5 III 1.7 user in caduceus-ep7 issue 45, 2026-12-10 and 2026-12-11. Not checked by us.
[^ext1]: The options are in the [Debian manual page](https://manpages.debian.org/trixie/netcat-openbsd/nc.1.en.html) for OpenBSD's `nc`
    and in a [copy of the macOS one](https://scrapbox.io/nwtgck/Mac%E6%A8%99%E6%BA%96%E3%81%AEnc%E3%81%AE%E3%83%98%E3%83%AB%E3%83%97%E3%81%A8man), read 2026-12-23. We used `-c`. `-C` with the shell is untried.
[^inf8]: Inferred from the readouts of 2026-11-12.
[^inf7]: Inferred from the import and start-up code, 2026-12-23. Not tried on a camera.

## History

- 2026-12-29: we said the touch panel's driver had not been traced. It has been since.
- 2026-12-29: we said `lens firmup` writes the lens's own flash. The code we read on 9 December only prints. It stays
  off the safe list, because nobody we know of has run it.
- 2026-12-24: `sdk dbgall` was on the safe list. It can switch external flash control on and off, and we haven't traced
  all its requests, so it's off the list. The menu route also skipped the advice on where to do this.
- 2026-12-23: the page listed fewer commands to avoid than [User shell commands](shell-commands.md) does. The missing
  ones are now under [Never run](#never-run).
- 2026-12-23: the page said never to run `sdk`, while other pages used `sdk dbgall` to read the shutter count. The rule
  now names the safe lines. The page also said that the start-up callback runs without the card file. In the code it is
  queued only after an import has found one. And we had said that the trace was used on every armed Live ND run. Some
  runs were made without it.
- 2026-11-12: the first connection used nc's default LF line ending, and `help` and `echo hello` printed nothing. CR
  or CRLF line endings (`nc -c`) fixed it.

