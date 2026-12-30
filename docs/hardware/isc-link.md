# ARM link

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

The camera's main program runs on three MN103 cores. Wi-Fi, Bluetooth and the phone app run on a separate ARM core under
Linux. The two sides talk through a Panasonic driver called ISC ("Inter System Communication"). To send a message, one
side takes a hardware lock, copies at most 128 bytes into the other side's 240-byte ring buffer and rings a doorbell
that raises an interrupt there. Wi-Fi control and the phone app's web interface are the two protocols that matter most.

Anyone who adds a Wi-Fi feature or logs from the ARM goes through this link. Its small inboxes, its one-reader rule and
its unbounded stop wait are the traps to know before writing code on either side.

## Summary

- ISC has 48 channels and is built into both sides. Each side's inbox holds 240 bytes, and a message is at most 128
  bytes.[^fw1]
- Larger data goes through a 128 KB shared area in 4 KB pages, and the message only carries a 16-byte handle to
  it.[^fw1]
- A Wi-Fi command takes two round trips on the E-M5 III. The phone app's web requests take several, and the camera
  serves one request at a time.[^fw1]
- When it stops the ARM, the main program waits for the ARM to confirm with no time-out, so an ARM that has crashed
  hangs the camera at power-off.[^fw1][^inf1]
- The main program and the ARM programs must come from the same camera model, because the newer OM System bodies changed
  the protocol.[^fw1][^inf1]

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III, E-M1X and 10 other cameras. Not on 10 other cameras. [All cameras](../bodies/cameras.md).*

## One driver on both sides

ISC is the same driver source built twice. On the ARM it is the kernel module `iscdrv.ko` and the library `libisc.so`.
On the MN103 it is a module inside the main program. Both copies carry the same configuration words.[^fw1]

| setting | value |
|---|---|
| systems | 4. CPU0, CPU1 and CPU2 are systems 0 to 2, the ARM is system 3. |
| channels | 48 |
| control block | 1 KB of on-chip SRAM |
| shared memory | 128 KB of DRAM |
| hardware lock | lock 7, one bit per destination system |

*ISC configuration on the E-M5 III. The addresses are in the [address reference](#address-reference).*

The OM-5 and OM-5 II use the same words at the same place. The OM-1 runs the same driver on its 64-bit ARM with four
MN103 cores and its own addresses.[^fw1]

The control block starts with a check word. It is `0x1000` plus the low byte of the sum of all configuration bytes.
Both sides refuse to start when it does not match. A build that changes the configuration on one side only therefore
breaks the link on purpose.[^fw1]

## How a message travels

Each side has a small inbox in on-chip memory. The sender drops a short message into the other side's inbox and rings
a doorbell, which raises an interrupt there. The steps below follow one message through the ring, the lock and the
interrupt.

### The ring buffers

Each system owns one inbound ring of **240 bytes** in the control block. A message is a 2-byte header, which holds the
channel and the length, followed by at most **128 bytes** of payload. One full-size message fills more than half a
ring.[^fw1]

| offset in a ring | size | meaning |
|---|---|---|
| +0 | 2 | state. Bits 12 and 13 are off, starting, running or stopping. Bits 14 and 15 name the owning core. |
| +2 | 2 | ring size, always 240 |
| +4 | 2 | read position |
| +6 | 2 | write position |
| +8 | 4 | shared memory address of this system |
| +12 | 240 | the ring itself |

*Layout of one inbound ring.*

### Sending

The sender works through five steps.[^fw1]

1. Take the destination's bit in hardware lock 7.
2. Check that the ring has room for the header and payload.
3. Copy the message in, wrapping at the end of the ring, and move the write position.
4. Release the lock bit.
5. Ring the destination's doorbell.

When the ring is full, a time-out of 0 returns "full" at once. A positive time-out sleeps until the receiver frees
space. The lock itself has no time-out. It is retried until it is free.[^fw1]

### Doorbells and interrupts

Each MN103 core has a register block. The doorbells sit in those blocks.[^fw1]

| from | to | how |
|---|---|---|
| ARM | MN103 core n | write bit 14 to core n's block at +0x400 |
| MN103 core n | ARM | write bit 14 to the sender's own block at +0x480 |
| MN103 core | MN103 core | +0x408, a different interrupt |

*ISC doorbells. The block addresses are in the [address reference](#address-reference).*

On the MN103 side every core takes ARM-sourced bits on **interrupt 168** and clears them at +0x404.[^fix1] MN103-to-MN103
bells use interrupt 169. On the ARM side the three blocks are three interrupt lines in the device tree, and the ISC
module claims bit 14.[^fw1] CPU0's handler also watches other ARM bits.[^fw1]

| bit | meaning on CPU0 |
|---|---|
| 13 | the ARM has started |
| 14 | ISC message waiting |
| 15 | the ARM has stopped |
| 4 | the ARM asks for a message to be printed |

*ARM-to-CPU0 bits. CPU1 and CPU2 handle bit 14, the print bit and bit 5, whose meaning is [open](#open-questions).*

### Receiving

The ARM's interrupt moves messages from its ring into a pool of **16 message slots**, sorted per channel. The pool is
shared by all channels. When all 16 slots hold unread messages, the ring stops draining. Every channel then waits
behind the oldest unread message, even channels whose reader is idle.[^fw1]

Two more rules hold on both sides.[^fw1]

- **One reader per channel.** A second receive on a channel that already has a waiting reader fails at once with
  "busy".
- **Short buffers truncate silently.** A receive with a buffer smaller than the message gets the first part and the
  rest is lost.

### Error codes

The kernel, the library and the MN103 copy use the same codes.[^fw1]

| code | meaning |
|---|---|
| −1 | bad argument |
| −2 | ISC not started |
| −3 | channel busy, another reader is waiting |
| −4 | ring full or shared memory used up |
| −5 | no message waiting |
| −6 | interrupted or system error |
| −7 | cancelled. The main program cancels every channel before it stops the ARM. |

*ISC error codes.*

## Shared memory

Payloads larger than a message travel through the 128 KB shared area. A small allocator hands out **4 KB pages**,
about 31 of them after its own header. The handle is 16 bytes and goes inside an ISC message. Neither side's cache is
coherent with the other, so the writer cleans its cache over the buffer and the reader invalidates its own before
reading.[^fw1]

The phone app's web interface takes 16 KB per HTTP request and Wi-Fi control takes 4 KB per command or event.[^fw1]

The ARM sees the same DRAM at a lower address, which is the MN103 address with the top two bits cleared. That rule is
for DRAM only. The control block and the register blocks have the same address in both views.[^fw1]

## Start and stop

The main program powers the ARM up when wireless or the shooting system asks for it, and waits for the ARM's first
message as a sign that Linux is running. A CPU1 task owns the ARM's power and keeps track of those two users. It starts
the ARM in six steps.[^fw1]

1. Build the control block and the shared memory header.
2. Start ISC on all three MN103 cores and wait until each reports ready.
3. Switch the ARM's power and clock domain on and release its reset.
4. Wait for the ARM's first message on channel 27, with a 10 s alarm. The ARM supervisor `sccore` sends it as soon as
   it runs, so this message is the "Linux is up" handshake.
5. Mark the ARM as running and start the task that prints ARM log lines.
6. For wireless, send "1" on channel 26. `sccore` then starts the Wi-Fi scripts.

Stopping runs the other way.[^fw1]

1. Cancel all 48 channels, so every waiting reader returns −7.
2. Ring bit 15 to the ARM.
3. Wait for the ARM to answer with its own bit 15. **This wait has no time-out.**
4. Stop ISC on the three cores, hold the ARM in reset and switch its domain off.

When wireless no longer needs the ARM, the task always stops it. If the shooting system has also asked for it, the task
then loads and starts it again. When the shooting system lets go first, the ARM stays on for wireless.[^fw2] `sccore` also knows a "Wi-Fi stop" command on channel 26, but the
E-M5 III main program never sends it.[^fw1] The OM-5 II main program has the same unbounded wait. An ARM that has
crashed never answers bit 15, so the camera hangs at power-off until the battery comes out.[^inf1]

## Channels

Each ARM program has its own channels. Wi-Fi control uses five, the phone app's web interface four, Bluetooth two and
the High Res Shot helper two. Every ARM program talks to **CPU1**, except the High Res helper, which answers **CPU0**.[^fw1]

| channel | ARM program | messages | purpose |
|---|---|---|---|
| 1, 2 | `remocon` | 32 B each way | Wi-Fi remote live view |
| 3, 4 | `isc_socket` | 64 B | network socket calls made by the main program |
| 5, 6, 8 | `file`, `sd_reader`, `isc_file` | 32 B | file access for the phone app and card logs |
| 11, 12, 13, 16 | `isc_cgi` | 16 to 32 B handles | the phone app's web interface |
| 14, 15 | all programs, `sccore` | 128 B log lines, 32 B shell lines | ARM log lines and the root shell |
| 17 to 21 | `isc_olnet` | 16 to 32 B handles | Wi-Fi control and Wi-Fi events |
| 24, 25 | `wifi_upnp`, `wifi_mdns` | 128 B | device discovery |
| 26, 27 | `sccore` | 128 B | Wi-Fi start and the start-up handshake |
| 28, 29 | `blebridge` | 56 B | Bluetooth LE |
| 30, 31 | `hhhr` | 48 B request, 112 B reply | High Res alignment maths |
| 37 | test | timing | the console's ISC timing test |

*E-M5 III channel map. The main program's task for each channel is in the [address reference](#address-reference).*

Channels 0, 7, 9, 10, 22, 23, 32 to 36 and 38 to 47 are unused on both the E-M5 III and the OM-5 II.[^fw1]

`isc_file` runs up to four web server processes. `file`, `sd_reader` and `isc_file` share a named semaphore, so only
one of them uses the file channels at a time.[^fw1]

## Wi-Fi control

`isc_olnet` drives the Wi-Fi chip for the main program. Every exchange carries a shared memory handle, never the data
itself.[^fw1]

A command from the main program takes two round trips on the E-M5 III.

1. Take a 4 KB page and send its handle on channel 17. The ARM cleans its cache over the page and answers on 19.
2. Write the command into the page. It holds a command number, a length and up to 288 bytes of data. Then send the
   handle on channel 20.
3. The ARM runs the command and answers on 19 with the result. A scan or a station list also writes about 1.4 KB of
   results into the page.

An event from the ARM mirrors this. The ARM takes a page and asks on 18, the main program answers on 19, the ARM sends
the handle on 21, and the main program answers on 19 again. The main program turns events into screen messages, for
example "connected", "disconnected" and "scan results".[^fw1]

| command | E-M5 III number | OM-5, OM-5 II and OM-1 number |
|---|---|---|
| configure, open, start, close, stop, scan, scan results | 2 to 8 | 2 to 8 |
| WPS, MAC address, IP address, station list, access point info | 101 to 105 | 101 to 105 |
| IP renew, throughput test, signal strength, throughput | 301 to 304 | 301 to 304 |
| manufacturing command | **997** | 305 |
| heartbeat | none | **997** |
| limit change | 998 | 998 |

*Wi-Fi commands `isc_olnet` accepts, by body.*

The OM-5 family dropped the first round trip. Its main program sends the handle straight on channel 20, and events
come on 21 with 24-byte messages.[^fw1]

The OM-5 II's heartbeat only asks the Wi-Fi tool for its version. Its hang check reads the kernel log for messages of
the older Wi-Fi driver, and its action is empty in 1.1.[^fw1]

## Phone app web interface

The phone app talks HTTP to a small web server on the ARM. The server hands each request to `isc_cgi`, which passes
it to the main program.[^fw1]

1. `isc_cgi` takes a 16 KB page and asks on channel 12. The main program answers on 16.
2. It writes the request into the page. That is the address, up to 12 KB of body per chunk and the phone's IP address.
   Then it sends the handle on 11 and waits for an answer on 13. A longer body repeats this in chunks.
3. The main program asks on 12, writes up to about 12 KB of reply into the page and sends the handle on 11. `isc_cgi`
   passes the chunk to the phone and answers on 13, until the reply is complete.

On the main side one CPU1 task receives requests, another runs the handlers and a third sends replies. They share one
handle, so the camera serves **one request at a time**, and a handler may take up to 10 s per chunk. `isc_cgi` waits
for each reply with no time-out.[^fw1]

## Log and shell channels

Each ARM program can log through ISC. A shared debug word selects the target. One bit sends lines over ISC on channel
14 and waits for an empty answer on 15. Another bit sends them to syslog. By default nothing goes over ISC.[^fw1]

The `sccore` shell task waits on channel 15 for the whole session. So a program that logs over ISC gets "busy" when it
waits for its answer, and the main program's empty answer reaches that shell task instead. The task does not
clear its buffer, so it would likely run its previous command again.[^inf1] Use syslog, not the ISC bit, when logging
is needed.

The OM-5 family uses 14 and 15 differently. There the main program sends 16-byte shell commands on 14, and the ARM
programs have no ISC log.[^fw1]

## Differences between bodies

The OM-5, OM-5 II and OM-1 use the same driver, but their Wi-Fi protocol changed. An ARM program from one body should
not be paired with the main program of another.

- **The E-M5 III and OM-5 family protocols differ.** The extra round trip, the message sizes on 14, 15 and 21 to 27,
  and the command numbers all changed.[^fw1]
- **Command 997 means different things.** It is the manufacturing command on the E-M5 III and the heartbeat on the
  OM-5 family. A newer main program talking to an E-M5 III `isc_olnet` would send manufacturing commands every time
  it checks the link. So the main program and the ARM programs must come from the same body.[^inf1]
- **Message sizes in the upnp and mdns channels** shrank from 128 to 24 bytes, and `sccore`'s from 128 to 4.[^fw1]

## Gotchas

The link is mapped end to end, and its pitfalls are known. These are the ones that bite code on either side.

- **One reader per channel.** A second reader gets "busy" at once.
- **A full slot pool blocks every channel.** Sixteen unread messages on any channels stop all delivery.
- **The rings are small.** One full-size message fills more than half a ring, so most senders use time-out 0 and must
  handle "full".
- **Short buffers truncate silently.**
- **Send time-outs count kernel ticks, not milliseconds.** The tick rate of the E-M5 III's kernel is not known, so a
  time-out of 100 is 100 ms or 1 s.[^inf1]
- **The address rule is for DRAM only.** SRAM and registers keep their MN103 address on the ARM.
- **Stopping the ARM waits for ever.** A crashed ARM hangs the camera at power-off.
- **The configuration check word must match** on both sides.

## Open questions

- The kernel tick rate on the E-M5 III's ARM.
- What ARM bits 0, 5 and 12 carry on CPU0, and what bit 5 carries on CPU1 and CPU2.
- How the ARM's kernel answers the stop doorbell.
- The OM-5 family's use of channels 14 and 15 in detail.

## Further reading

- [ARM co-processor](arm-coprocessor.md) covers the ARM itself and its programs.

## Address reference

E-M5 III 1.7 block0 addresses (MN103 view) unless the ARM view is named. The OM-5 II's library calls sit at the same
addresses as the E-M5 III's.

| item | address |
|---|---|
| control block (both views) | `0x8ff00c00` |
| shared memory | `0x62fe0000` (MN103), `0x22fe0000` (ARM) |
| hardware lock 7 byte | `0x8fe00038` |
| register blocks CPU0, CPU1, CPU2 | `0x99200000`, `0x99300000`, `0x99b00000` |
| configuration words (flash copy, run-time copy) | `0x6002f034`, `0x61a01ff4` |
| ISC module | `0x61205800`–`0x61208000` |
| send, receive, page alloc, free, attach, detach, write back | `0x60051295`, `0x600512a3`, `0x600512b7`, `0x600512c1`, `0x600512cb`, `0x600512d5`, `0x600512df` |
| core send, receive, dispatcher | `0x61205800`, `0x6120581c`, `0x61206cfe` |
| lock and send | `0x6120597e`, `0x61205d27` |
| start, stop, allocator | `0x61206394`, `0x612065e5`, `0x61207151` |
| control block set-up | `0x61207df3` |
| interrupt 168 installer, CPU0, CPU1 and CPU2 handlers | `0x60058634`, `0x600584ee`, `0x6005859a`, `0x600585e7` |
| ARM power task, start worker, stop worker, start alarm | `0x6005978d`, `0x60058e21`, `0x60058f93`, `0x60058e07` |
| ARM started and running flags | `0xa2624f08`, `0xa2624f09` |
| ARM reset and power registers | `0x98800140`, `0x9880014c`, `0x98800160` (release), `0x988001c8`, `0x988001dc`, `0x988001e4` (hold) |
| Wi-Fi command sender, event receiver | `0x61211a18`, `0x612211f8` |
| web interface receive, send, handler tasks | `0x61211992`, `0x6121199d`, `0x612119a8` |
| socket API tasks | `0x61211e88`, `0x61211ef4` |
| file task | `0x60636e6f` |
| remote live view task | `0x6122b670` |
| upnp, mdns peers | `0x6123199f`, `0x612193a3` |
| Bluetooth task | `0x612f9953` |
| ARM log task, console shell | `0x60057065`, `0x600570bd` |
| ISC timing test | `0x614008bd` |
| OM-5 II core send, receive, stop wait | `0x60843000`, `0x6084301c`, `0x6005a8cb` |

*ISC addresses.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware, 2026-11-30. E-M5 III 1.7, checked against OM-5 1.2, OM-5 II 1.1 and OM-1 1.9.
[^fw2]: Read in the firmware, 2026-12-29. E-M5 III 1.7, the task that owns the ARM's power.
[^inf1]: Inferred, 2026-11-30. Not traced or tested on the camera.
[^fix1]: Correction, 2026-12-29. This was given earlier as interrupt 171, which is the ARM watchdog.

## History

- 2026-12-29: we said turning Wi-Fi off powers the ARM down completely. It starts again if the shooting system has asked
  for it.
- 2026-12-29: we counted three round trips for a Wi-Fi command. It takes two. We also put the ARM's view of DRAM 2 GB
  lower, but the two addresses we list for the shared memory are 1 GB apart.
- 2026-12-29: we left out bit 5, which CPU1 and CPU2 also handle.
- 2026-12-29: the ARM's doorbells were given as interrupt 171. They arrive on 168, and the installer is `0x60058634`.
  Interrupt 171 is the ARM watchdog.
- 2026-11-30: the High Res helper's time-out was given as 100 ms. It is 100 kernel ticks, and the tick rate is not
  known.

