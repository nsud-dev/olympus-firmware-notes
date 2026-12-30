# Lens and flash firmware updates

<!-- one page -->

*Last reviewed 2026-12-29.*

A lens or flash can't read a card or talk to a computer, so the camera body updates their firmware for them. The body
takes the update file, checks it, and sends it to the accessory in small pieces, over the lens mount serial link for a
lens and the hot-shoe serial link for a flash. We followed that path through the E-M5 III 1.7 body firmware, from the
file arriving to the last packet and the restart.

We read only the body side. Lens and flash images are data the body passes on without reading, and nothing here comes
from lens or flash code. Nothing was run on a camera. The addresses were read in the stock E-M5 III 1.7 main
program on 2026-12-09.

## Summary

- A computer can send the file over USB (PTP, the camera's picture transfer protocol), or the body can find it on the card in `DCOLYMP`. The card names are
  `L???????.BIN` for a lens and `F???????.BIN` for a flash. Both routes end in the same updater task.
- The update server task `FIRMUP_SRV` takes kind 8 for a lens and kind 9 for a flash. In a combined update file,
  `L` blocks go to the lens path and `F` blocks to the flash path, and the stabiliser parts have their own hand-off.
- Task `LENS_FIRM_UP` sends the image to the lens, or to an adapter or teleconverter, in 128-byte chunks over the lens
  link. The body reads each chunk back and compares it before it moves on.
- For a flash, `stb_ext_firmup.c` in task `STB_EXTERNAL` sends the image over the hot-shoe link in 128-byte chunks
  with a byte checksum, and the flash echoes each chunk back.
- Every lens step is retried up to three more times while the lens stays attached. Every flash step is tried three
  times. A failure sends ABORT to a flash. For a lens, the body keeps a failure record.
- A file with only a lens or flash block writes nothing to the camera's own program, though the camera saves a
  [record of each lens update](#failure-record).[^fw1] A combined file can update the body too. The update ends with a result
  screen, most likely OK or NG, and a wait for the power switch.

| | lens | flash (strobe) |
|---|---|---|
| card file | `DCOLYMP\L???????.BIN` | `DCOLYMP\F???????.BIN` |
| container block letter | `L` (no body code check) | `F` (no body code check) |
| updater kind | 8 `TYPE_LENS` | 9 `TYPE_STB` |
| task that sends it | `LENS_FIRM_UP` (task 21, queue `0x32`) | `STB_EXTERNAL` (task 111, queue `0x5c`, request `0x1000`) |
| link | lens serial block | hot shoe, `PER_SIO` channel 13 |
| chunk | 128 bytes plus a chunk-number byte | 128 bytes plus chunk number and checksum |
| per-chunk check | body reads the chunk back and compares | flash echoes the 128 bytes, body compares |
| who checks the identity | the lens (it can refuse with NAK) | the body (firmware type and id must match the flash) |
| failure record | property `0xfa64` (counters and two records) | trace log only |

*The two accessory update paths side by side.*

## How the file gets in

The body has three entry points. All three load the whole file into the update buffer at `0xa4423ec0` and then post
it to `FIRMUP_SRV` (queue `0x79`).

```mermaid
flowchart LR
  PC["Computer (PTP 0x9125, 0x9119, 0x9123)"] --> BUF["Update buffer 0xa4423ec0"]
  CARD["Card DCOLYMP L/F files"] --> BUF
  SDK["SDK api_firmup targets"] --> BUF
  BUF --> SRV["**FIRMUP_SRV** (kind 8, 9, or validator)"]
  SRV --> LFU["LENS_FIRM_UP"]
  SRV --> STB["STB_EXTERNAL"]
```

*How an accessory update reaches its sending task. `FIRMUP_SRV` is the subject and has the bold outline.*

### Over USB

The computer uploads the file as a PTP object. This is the same sequence as a body update.

1. `SendFirmDataInfo` (op `0x9125`, `0x612a82a8`) needs storage `0x80000001`, format `0xb001`, `0xb011` or
   `0xb021`, and a size from 1 to `0x0a754880`. It points the upload at `0xa4423ec0`.
2. `SendObjectSplit` (`0x9119`, `0x612a800c`) copies each piece to its offset. It marks the upload complete when the
   byte count reaches the size.
3. `FirmwareCheck` (`0x9121`, `0x612a80ba`) posts kind 3 to `FIRMUP_SRV`, which runs the container validator in check
   mode. Check mode writes nothing.
4. `UpdateInitiate` (`0x9123`, `0x612a81ef`) sets property `0xa011` to 1 (unless setting `0xbc8` is `0x11`), saves
   and posts app event `0x6000001`. The update then runs through `0x612a729b`, command 3 of the USB service
   `0x6129e3fb`. It posts kind 4 (`TYPE_FIRMUP_USBUP`) with the "reboot after" flag set. The link from the app event to
   that command is inferred.[^inf1]

Kind 4 runs the container validator `0x60c3aa36` in write mode. The validator sorts blocks by their magic letter.
`L` and `F` blocks are not checked against the body code `0x1370`. A server lens file is one `OL` block, so it passes
through this path whole. The format code does not choose the path. Only formats `0xb011` and `0xb021` add a step that
looks for an `A` (language) block and sets property `0x85e1`.

In the write phase the validator sends the blocks in a fixed order: BOOT, then LENS (`0x60c3b77a`), then FLASH
(`0x60c3b75f`), then BURE and LUKE to the stabiliser (`0x60c3b7ad` with kind 1 and 2), then the body parts. A lens or
flash error jumps to the end, so the body parts after it are not written. Two blocks of the same letter in one file
are refused with error `0x3321` ("TOO MANY ... FIRM FOUND").

### From the card

The update sub-app's handler `CmpCCom_CameraCommonComponent::start_usb_firmup` (event `0x18e`, `0x609eec71`, body near
`0x609ee601`) shows the update screen and then looks for accessory files.

1. `Check_FirmwareUpdate_Lens` (`0x602e5341`) searches `DCOLYMP` for `L???????.BIN`.
2. If there is none, `Check_FirmwareUpdate_Strobe` (`0x602e50d8`) searches for `F???????.BIN`.
3. `Execute_FirmwareUpdate_Lens` (`0x602e53c8`) or `Execute_FirmwareUpdate_Strobe` (`0x602e51b8`) stops the shooting
   side (`sendAndWait` on queue `0x60040f9e`), loads the file into `0xa4423ec0` and posts kind 8 or kind 9 to
   `FIRMUP_SRV` with the reboot flag. The flash path also sends request 2 to `STB_EXTERNAL` first.

The power-on card updater is different. It knows `F???????.BIN` (kind 9) but has no lens file name. This holds for
block0's `FIRMUP_CLI` table at `0x60e5f648` and for the boot-area stage 2 search list.[^fw1] So a loose
`L???????.BIN` is only picked up by the update sub-app above. What raises event `0x18e` is not traced.

### SDK targets

`api_firmup.c` (`0x602e4f96`-`0x602e5800`) has a second entry. `0x602e56e9` takes a target 0 to 3 (strobe, lens, body,
lens accessory). The CmpCCom handler maps its own target 1 to 4 (BODY, LENS, LENS_ACC, STROBE) onto it and logs
`FirmUp_Update_Firmware for ...`. It builds an 8.3 file name from a per-target letter, two 16-bit values as
`%04x%04x` and `BIN`, then loads and posts it like the card path. The letter table at `0x61e92b70` is in RAM and is
not in the image. The caller that sets the target (state at `*0x61e9d668 +0x18/+0x1c`) is not traced. The shell help
`sdk api ... blink1 blink2 firmupOK firmupNG` belongs to the same API.

## The updater task

`FIRMUP_SRV` (task 18, `0x60c3a638`) reads a 32-byte message from queue `0x79`: buffer, size, reboot flag, reply
queue and kind. For a lens or flash it runs two steps.

1. `0x60c3b692` checks the container. It descrambles the payload only when file byte `+0x15` is 1. Then
   `0x60c3a04b` compares the header words with the trailer and checks the whole-file zero word sum.
2. It hands the buffer to the accessory task and waits for the answer.
    - Kind 8 (`0x60c3b77a`) sends request 1 to `LENS_MAIN` (queue `0x31`) and waits. Then it sends {buffer, size}
      to queue `0x32` (`LENS_FIRM_UP`) and waits for the result.
    - Kind 9 (`0x60c3b75f`) sends request `0x1000` with {buffer, size} to queue `0x5c` (`STB_EXTERNAL`) and waits.

With the reboot flag set the result picks the ending. Success prints `[firmup]SUCCESS_REBOOT` and calls
`0x601fc720(4, 2)`. Failure prints `[firmup]ERROR_REBOOT` and calls `0x601fc720(4, 3)`. That routine sets the lamp,
draws update picture `0xa01` or `0xa02` through `0x612afe00` (most likely OK and NG[^inf1]) and calls `0x601fc923`. That sends request
5 to `LENS_MAIN`, waits for the power switch (`before_key`) and saves the properties. The update screen pictures are
built by `firmware_make_image` (blink1, blink2, firmupOK, firmupNG).

## Lens transfer

`LENS_FIRM_UP` (task 21, entry `0x60564d1c`) takes one message, runs the transfer and answers with a 16-bit result.
The whole exchange is a chain of lens requests. Each step's callback posts the next step. All steps use request type 9.

### Preparation

`0x60564dd7` runs first.

- It reads three counters and two record areas from property `0xfa64`, adds one to the attempt counter and saves it
  (`0x6056625a`, `0x605662db`).
- It sets the watchdog time-out to 0 (`0x6056686f`). We read 0 as "watchdog held off".[^inf1]
- `lensFirmup_startHeaderRequestForConnectedDevices` (`0x60564f13`) stops the lens status polling and takes the
  chunk count from the file header.
- It chooses the target device. Only the lens attached means device 0 and commands `0x70`-`0x77`. Only the adapter or
  teleconverter attached means device 1, `0x1000` added to each step and commands `0x60`-`0x67`. Both attached gives
  error `0x6610`. Neither attached is retried three times through a short timer (`0x60565c88`) and then gives `0x6610`.
- One special case turns off the per-chunk compare (`0x605661df`, flag `0x620a7558`). It applies to a lens with maker
  bytes `02 00`, lens ids `1001`-`1004`, hardware field `0x1000` and the extended protocol. Maker 2 is Panasonic in
  our `L_ID` reading.

The header is read with the layout the firmware dumps as `g_lens_firmup_header`: maker letter, firmware kind, id
(u16), hardware version (u16), fixed (u16), start address (u32), size (u32), minor and major version, extension
(u16), kind, flag and ten reserved bytes. These are the 32 header bytes of an `OL` file. The maker letter maps to a
maker number with `0x60565ef4`: `O` 0, `S` 1, `P` 2, `R` 3, `Q` 4. The Sigma file magic `SL` fits maker 1.

### Steps

The body first asks the lens for its details, then sends the identity and the address range from the file
header. Each 128-byte chunk follows, and the body reads every chunk back and compares it before it moves on. A
finish command ends the transfer. A failed step is tried up to three more times while the lens stays attached. The
body never compares the file's version or id with the lens. The lens is the only judge, and it can refuse the file.
The body's side is read in the firmware and the lens's side is inferred.[^fw1][^inf1]


Commands with class `0xf0` and `0x6x`/`0x7x` are not in the 130-entry command table at `0x601aad5c`, so `lens com`
cannot send them. The frame modes for these bytes are in [lens communication](../hardware/lens-communication.md).

### Failure record

The update keeps its history in property `0xfa64`.[^fw1] The slot meanings are our reading of the writer order.[^inf1]

| index | holds |
|---|---|
| 0, 1, 2 | attempts, successes, failures |
| 3 to 15 | last failure: `0x1700` (body firmware), lens hardware with the file version, lens version, maker number with lens id, serial (three words), FAT time, attempt number, failing wire command, chunk number, error class |
| 16 to 26 | first retry of the last failure: the same fields |

*Lens update log in property `0xfa64`, written by `0x60566415` and `0x6056668a`.*

The error class comes from `0x605663d8`: 1 for `0x6c26`, 2 for `0x6c21`/`0x6c22`, 3 for `0x6c24`, 4 for NAK
`0x6cf3`, 5 for a read-back mismatch `0x6609`, 6 for a cancel `0x6cf0`, and 0 for the rest. The shell command
`lens firmup` (`0x60565f0f`) only prints the RAM state of the last transfer: header, counters, the 128 read-back bytes
and the last error. We found nothing in it that starts a transfer. This is a reading of the E-M5 III 1.7 code, not a
test. We have no record of anyone running the command, so it stays on the
[list of commands not to run](../features/shell-commands.md#safety-summary).[^fw1]

## Flash transfer

`STB_EXTERNAL` (task 111, `0x6017469b`) dispatches request `0x1000` through table `0x601e4560` to `0x60174d39`. That
calls the updater in `stb_ext_firmup.c`, `0x60172573`. It uses the shoe packet buffer at `0x620f9554` and keeps the
flash's details at `0x620f98d4`. The link is the one in [flash](../hardware/flash.md#hot-shoe-link).

### Steps

The body reads the flash's details and checks the file against them. The file's firmware type and id must match
the flash, but the version is not compared, so an older version is accepted. It then starts the transfer, sends
each 128-byte chunk with a checksum, checks the flash's echo and tells the flash to write it. A failed step is tried
three times, and any failure ends with an abort command so the flash can leave its update mode. At the shoe link's
20833 bit/s a chunk takes roughly 0.13 s, so a 64 KB flash image would take about two minutes.[^inf1]


## Errors and recovery

- **The body's program isn't written by these two paths.** They send data to the accessory. The body still saves
  the lens update record in property `0xfa64`, and the body parts of a combined file are a separate step.[^fw1]
- **A combined file stops early.** In a container, a lens or flash error ends the write phase before the stabiliser
  and body parts.[^fw1]
- **The update screen tells the result.** OK or NG picture, lamp mode 2 or 3, then the camera waits for the power
  switch. With the reboot flag the camera restarts or powers off from there.
- **A flash gets ABORT.** After a failed flash step the body sends `d5` so the flash can leave its update mode.
  What the flash does then is up to its own loader.[^inf1]
- **A lens keeps a record.** The body stores counters and the last failure in `0xfa64`. What a half-written lens does
  at the next power-on is up to the lens loader and is out of scope.
- **Unplugging stops it fast.** A lens step that fails with no lens attached is not retried.

## Other cameras

- **OM-5 II 1.1.** The plain main program has the lens and flash card names (`L???????BIN`, `F???????BIN`), the
  SDK name pattern and the flash update trace, so it most likely takes the same paths. Only the strings were
  checked.[^fw2]


## Open questions

- What raises CmpCCom event `0x18e`, and who sets the SDK target at `*0x61e9d668`.
- The per-target file letters at `0x61e92b70`, which are filled at run time.
- What `LENS_MAIN` requests 1 and 5 do before and after a lens update.

## Address reference

| what | E-M5 III 1.7 |
|---|---|
| `FIRMUP_SRV` task, queue | `0x60c3a638`, `0x79` |
| container check, validator | `0x60c3b692`, `0x60c3aa36` (letters `0x60c3ad00`-`0x60c3afd3`, writes from `0x60c3affe`) |
| lens hand-off, flash hand-off, stabiliser hand-off | `0x60c3b77a`, `0x60c3b75f`, `0x60c3b7ad` |
| PTP update ops | `0x612a7708`, `0x612a77b9`, `0x612a800c`, `0x612a80ba`, `0x612a81ef`, `0x612a82a8`, start `0x612a729b` |
| CmpCCom update handler | `0x609eec71`, body near `0x609ee601` |
| card L/F search and execute | `0x602e5341`, `0x602e50d8`, `0x602e53c8`, `0x602e51b8` |
| SDK update | `0x602e56e9` |
| result screen and power wait | `0x601fc720`, `0x601fc923` |
| `LENS_FIRM_UP` task, queue | `0x60564d1c`, `0x32` |
| lens transfer start, steps | `0x60564f13`, `0x605650d9`, `0x60565220`, `0x60565368`, `0x605654b0`, `0x605655f8`, `0x605657ef`, `0x605659c1` |
| lens chunk compare, error end, success end | `0x60565b7e`, `0x60565be3`, `0x60565e0a` |
| lens wire builders, reply parser, status byte | `0x6021818d` (table `0x6022b9f0`), `0x6021844c`, `0x6021851e` |
| lens log property writers | `0x60566415`, `0x6056668a` (property `0xfa64`) |
| `STB_EXTERNAL` task, queue, request table | `0x6017469b`, `0x5c`, `0x601e4560` |
| flash updater, command builder, exchange | `0x60172573`, `0x60172cc6`, `0x60172fb5` |

*Addresses in the E-M5 III 1.7 block0.*

## Sources and dates

[^fw1]: Read in the firmware, 2026-12-09. Stock E-M5 III 1.7 main program, with objdump and our decompile. The search list
    was read in a dump of our camera's boot area.
[^fw2]: Read in the firmware, 2026-12-09. A string check of the OM-5 II 1.1 main program.
[^inf1]: Inferred, 2026-12-09, from the E-M5 III 1.7 code.


## History

- 2026-12-29: we said nothing in the body is written. That holds for its program, but the body keeps a
  lens update record.[^fw1] We also gave the reading of `lens firmup` as if it settled that the command is safe to run. It
  doesn't, because we have no record of anyone trying it.
- 2026-12-09: new page. An earlier note said `lens firmup` should never be run. It only prints state.
