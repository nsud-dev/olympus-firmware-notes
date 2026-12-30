# Gotchas

<!-- house style -->
<!-- catalogue -->

*Last reviewed 2026-12-29.*

These are the mistakes that cost us a firmware flash, a battery pull or a day of work, written down so nobody repeats
them. Read them before designing a build, and add to the list whenever something goes wrong or a belief turns out to be
false.

Each section covers one area. A bullet starts with the rule we follow now, then gives what the camera did and why. If
something has just gone wrong, start with [What did the camera do?](#what-did-the-camera-do). Near the end are the beliefs
we held and later corrected, and the dead ends not worth retrying. Addresses are in the
[Address reference](#address-reference).

## Summary

- Every address is checked. A pool table address with a one-digit typo reset the camera on the shutter press across 4
  flashes, and the simulators had copied the same typo.[^cam4]
- A hook can run before its section is ready. It needs a guard.[^cam6]
- Some test builds restarted once at every power-on. We think we left too little space between a section end and memory
  another core uses. Leave at least one cache line free, preferably 4 KB.[^cam10]
- The main pool is two blocks, and a linear stride wrote 32 MB outside a frame slot. Buffer pools share memory by mode,
  so the unused tail of a slot is not free RAM.[^cam5][^fw12]
- The emulator is not a boot test. For the E-M5 III, OM-5 and OM-5 II, om-emu skips the real start-up chain and puts a
  stand-in where the shooting state machine would run. We check the start-up path separately, without running
  it.[^fw6][^fw5]
- 26 corrected beliefs and the approaches we dropped are listed with the reason, so nobody repeats them without a new
  idea.

*Other cameras: Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-P7, E-M10 IV and TG-7. [All cameras](../bodies/cameras.md).*

## What did the camera do?

These are failures we met, with the place to read about each. The same symptom can have other causes.

| what happened | where to look |
|---|---|
| black screen after a new build | [writes into the loaded program](#cache-and-card-files) |
| restarts over and over at power-on | [sections that aren't ready](#start-up-and-sections), [a request file left on the card](#start-up-and-sections) |
| one restart at every power-on | [a section end raised too far](#start-up-and-sections) |
| reset on the shutter press | [a wrong address](#addresses) |
| reset when MENU is pressed | [picture lists made longer](#menus-and-screens) |
| reset after changing code in memory | [writing through the cache](#cache-and-card-files), [state kept in the program](#memory-and-buffers) |
| freeze the next time the engine is needed | [a refused image-engine record](#image-engine) |
| reset or hang around starting or stopping Wi-Fi | [the ARM co-processor](#arm-co-processor) |
| empty log files | [how to write card logs](#cache-and-card-files) |
| works in the emulator, fails on the camera | [what an emulator pass covers](#testing-and-tools), [memory that isn't zero](#memory-and-buffers) |

*Failures we met and the section that covers each.*

## Addresses

Most early failures came from a wrong number, not a wrong idea. A one-digit typo or a misnamed function looks
plausible in a listing, so every address is checked against the stock firmware.

- **Check every address against the stock firmware, and never copy one from notes into a simulator.** A pool table address
  with a one-digit typo reset the camera on the shutter press across 4 flashes. The typo had been copied into the
  simulators too, so they agreed with it.[^cam4]
    - The same typo in `drive_stub` made Pro Capture H reset the camera. Pro Capture H works once it is
      fixed.[^cam4]
- **Check what a function is before calling it.** An early card logger called fread, thinking it was fwrite, so every
  log came out empty. See [Cache and card files](#cache-and-card-files).[^cam2]
- **Serial "channel" numbers are logical.** Callers of the serial driver pass logical channels 1 to 13. A map turns
  them into the 8 ports. The audio page took logical 3 as port 3, but it is port 1. Read the map before naming a
  port.[^fw10]

## Start-up and sections

The main program loads in ten sections. Later sections load in the background, so a hook can reach one before it is
ready.

- **Boot guards on every out-of-section hook.** Hooks that jumped into background-loaded sections before they were
  ready gave intermittent dead-at-power-on and live-view-then-reset loops.[^cam6]
- **Keep at least a cache line between any section end or our region and memory other CPUs use.** Better is 4 KB, and 12
  KB is camera-proven. Our later Live ND test builds raised the section 10 end to the first byte of the CPU 1/2 code
  buffer, and the camera then reset once at every power-on. The reset was gone in a build with the stock end, which also
  had our settings page switched off and other changes, so the raised end is the likely cause.[^cam10]
- **A section can be loaded and still not be ready.** Sections are read in order, 1 to 10, but 7 to 10 become ready
  together at the end. Never jump from a boot path in sections 1 to 6 into sections 7 to 10 without a ready-bit guard. The boot loader's access monitor traps the early access, and one test build boot-looped
  this way. om-emu and our first static check both missed it.[^cam14]
- **Keep the rescue card's update folder clean.** The boot-area updater that runs when OK is held acts on more than the
  usual update file. It writes some other names straight to flash, and among several update files it picks the highest
  number. The rescue card should hold the one stock file and nothing else in that folder.
- **Old notes gave the boot-area loader the wrong addresses.** Its first stage runs in two parts at different
  addresses, and the earlier listing used one link address for everything. Use the
  [recovery notes](../firmware/recovery.md#address-reference) for current addresses.
- **Consume a request file before risky work.** A request file left on the card fired its trigger at start-up, then
  crashed, and the camera boot-looped.[^cam2]
- **Check settings before opening a file on the shutter path.** A hook did `fopen` on every shutter press before
  checking settings. Check settings first or use a once-per-boot latch, and watch for shutter delay.[^cam3]
- **Unloaded gaps between sections hold leftover RAM on the camera, not the file's `0xff`.** Emulators that map the
  whole file hide this.[^ext3]

> [!WARNING]
> A card update writes block0 last (LUKE, PIC, RESCOM, OSD, then USR), and erases each in full first.[^fw6] A power
> cut in the last phase can leave the main program incomplete. The boot-area updater doesn't need block0, but recovery
> from that has never been tested.[^fw23] Use a full battery and never interrupt a solid lamp.

## Memory and buffers

Image buffers share memory between modes, and the camera's memory map has holes the CPU must not read. These rules
keep our code inside the memory it was given.

- **`add -N` then `bhi` is not a down-counter.** On MN10300 `add` sets the carry on unsigned overflow, so `add -4,d1`
  sets it whenever d1 >= 4 and `bhi` (C = 0 and Z = 0) falls through at once. Use `sub 4,d1` / `bhi`, or a count with
  `bne`. Our Doom loader's bss clear did this and left C images with stale variables.[^cam-lad]
- **Never trust borrowed pool memory to be zero, and test with junk in it.** om-emu's RAM starts at zero, the camera's
  pool slots hold old frames. Clear what you use, and test with the memory filled with junk. We use a local om-emu patch
  for that, which isn't published.[^cam-lad]
- **Ask the pool for an address.** The main pool is two blocks, with ids 9 to 20 in the second block. We computed a
  linear stride and wrote 32 MB outside a frame slot. Use the vtable of the actual object.[^cam5]
- **CPU samples only below `0xc0000000`.** The second main-pool block isn't CPU-readable the way we read it, and
  reading it rebooted the camera.[^cam5]
- **Keep console peek ranges below `0xc0000000`.** One of our peek builds allowed addresses up to `0xdeffffff`. That
  range includes the ARM Linux RAM and the second main-pool block whose CPU reads rebooted the camera. Its scripts only
  read pool `0x0700`, so there was no harm so far. Don't type other addresses there.[^cam8]
- **The unused tail of a pool slot is not free RAM.** Buffer pools share memory by mode. Pool `0x0700` (live-view raw)
  overlaps pools `0x0800`, `0x1400`, `0x0900`, `0x4c00` and `0x4e00`. Write only into buffers taken from a
  pool.[^fw12]
- **Range-check program destinations.** A flash copy with its destination outside the program range reset the camera
  after allocation.[^cam2]
- **The physical-pool allocator is not a general malloc.** It has fixed classes of at most 128, 2,048 and 16,384 B.
  Larger requests print `scheap_phyalloc: Size Over` and return 0. Our first console build asked for 18,576 B and
  would have exited at once. The native tee-open takes 16,384 B from it and writes through the result without a null
  check.[^fw5]
- **The flash is not memory-mapped.** The flash ranges are names the NAND driver takes, not addresses the CPU can
  read. The access monitor guards that range after start-up, so a direct load resets the camera. Read flash only
  through the native copy helper.[^fw10]
    - The write guard's last window covers the bad-block spare pool and table copies. Never write at or above
      `0x47c00000`.[^fw10]
- **Check a checksum after any flash-to-RAM load.** The native copy helper always returns 0 (`clr d0`), so its return
  value says nothing.[^fw5]
- **Bank 6's last 32 bytes are a trailer, not free flash.**[^fw5]
- **The area after section 10 in the decoded block0 is `0xff` padding the loader never copies.** RAM after the
  section 10 end has no code references.[^fw5]
- **Don't raise AE bracketing above 7 frames without enlarging its buffers.** The bracket info back end writes count ×
  6-byte EV entries with no bound check. Its GUI caller has 7-entry (42 B) buffers, so more frames corrupt the stack.
  Focus stacking has the same pattern in its 9-slot combine and DevRec arrays.[^fw5]
- **Keep patch state out of the loaded program image.** On an E-P7, a build that stored a byte into section 3 code RAM
  through the cached alias restarted on first use. On an OM-5 II, a build with state in sections 2 and 6 froze, reset,
  then looped at every start. Both were fixed by moving state to the heap. Stock firmware makes no such stores. Prefer
  the heap or a fixed RAM block outside the sections, and never store before the section is ready.[^ext1]
- **The HELO test module corrupts other mods' memory.** HELO (MOD00) writes a pattern word into every 4 KB page of the
  whole mod window 2 s after it starts and never restores it, other mods' code included. It is a test module only,
  never part of an everyday card set.[^cam16]
- **Align data passed to stock code.** A u32 field needs 4 bytes and a string 2 bytes. The MN103 traps misaligned word
  and halfword access, but GNU/GDB-based simulators (including our eqsim) don't, so don't trust a simulator for
  alignment. The lesson comes from a camera restart on entering a patched screen, from a PEN-F HSL patch in
  fishcu/oly_fw_analysis, which had a u32 struct at a 2-byte boundary.[^inf1] Our equivalence checker now stops a run
  at the first misaligned access, so a misaligned C version shows up as a difference instead of passing.

## Cache and card files

Card logs are our main window into a test, and code in RAM is guarded by memory protection. Both fail quietly when
written the wrong way.

- **Write card logs with 8.3 names, from a heap buffer, with fwrite.** The early card logs were all 0 bytes, for three
  reasons in turn. The first log was written from an uncached buffer. Then the names were long, but firmware paths
  are 8.3 only. Then the logger called fread instead of fwrite.[^cam2]
- **Write code through the uncached view.** Writing firmware code in RAM through the cached address resets the camera,
  because of memory protection. OMKit installs its hooks through the uncached alias, byte by byte, first byte last,
  each inside one 16-byte line.[^ext2] This also applies to data words kept in a code section. Write them through
  the uncached view, then flush the cache.
    - Two checks flag any store into the always-loaded code. om-emu patch 0010 `OM_CODEWRITE` does it at run time and
      preflash C1 does it statically. One of our test images hit exactly this and gave a black screen.[^emu1]

- **Avoid the bare data-cache invalidate on OM-5 II 1.1 and its XF2 port.** The call at `0x608442e6` discards dirty
  cache lines and can lose other pending writes. OMKit reports that it also sets bit 0 of the CPU's bus buffer register
  (`0x98100000 + 0x400 * CPU`), and that the camera reset during a test on CPU 1. We haven't reproduced that reset.
  Use the clean and invalidate at `0x60844232` instead. Our mod checker refuses the bare call at `0x608442e6` and at its stock
  E-M5 III 1.7 twin `0x61206a60`.[^omk-cache]

- **Make no card writes after a USB mass-storage session until power-off.** The camera still reports the card as
  mounted after the PC session. A camera write then puts back the old FAT, which corrupts the directory.[^inf3]
- **A firmware "w" open doesn't truncate.** Rewriting a file with shorter content left the tail of the old file
  behind on our E-M5 III. Remove the file first, or have readers stop at an end marker.[^cam15]

## Hook code

A hook runs inside native code, so a wrong byte in its encoding or its frame breaks the firmware around it. These are
the toolchain and calling-convention traps we met.

- **Every `nc`/`nj` must resolve, and only PCREL relocations are allowed.** An inline comment on an `nj` line left a
  jump unresolved, and `link` silently ignored a SYM_DIFF relocation. The result was a jump-to-self at a hook
  entry.[^fw2]
- **Resolve local branches before taking bytes from an object file.** The mn10300 assembler keeps same-section
  branches as PC-relative relocations, for linker relaxation. `objcopy -O binary` on the object then gives a zero
  displacement, which is a branch to itself. Link or resolve the object, and check that `objdump -r` lists
  nothing.[^fw13]
- **`call` and `calls` overwrite mdr.** Both write the return address to mdr. A stub that makes its own call and then
  jumps on to a native handler must save mdr before that call and restore it. The handler's `ret` and `retf` paths
  use mdr. Simulators must model it too.[^fw13]
- **Give non-leaf functions room in the `call` frame.** With `call f,[d2,d3,a2,a3],16`, an inner call's return
  address lands on a saved register, so the caller gets a3 back as its return address. Use 32 for functions that
  call others. 16 is fine for leaves.[^emu2]
- **Short "functions" just before a function are its prologue entry.** Two to six bytes of `movm` or `add -N,sp`
  before a body are a second entry for indirect callers. Direct callers use a frame-carrying `call` to the body. They
  are not thunks.[^fw8]
- **Don't take over the native console tee.** Its writer reads the ring pointer again for every byte and takes no
  lock. Clearing the pointer while a write is running can store through a null pointer, whatever order the clear
  uses. Format your own output instead.[^fw5]
- **Save locals from `(4,sp)`.** A call writes its return address at `(0,sp)`, which corrupted locals in one
  design.[^fw3]
- **The debug console isn't only reachable from the UART.** Its line executors can be called from our code.[^fw5]
- **Arm Live Time hooks only in S and M, not B.** Hooks active in B mode shut the camera off when armed.[^cam6]

## Image engine

The image engine runs small programs for the main processor. A record our own check refuses, or a program loaded
over the wrong memory, can freeze or reset the camera.

> [!WARNING]
> Our Live ND port's record check, the bridge, can refuse a job 11 record, for example for its capacity. Our code
> then stops the engine's worker, and the camera hangs the next time it needs the engine, until the battery is pulled.
> [Safe submission](../hardware/image-engine.md#safe-submission) lists the checks.[^cam4]

- **Release and refill rows per frame without the "row done" notify.** A "row done" notify for frames we didn't
  develop rebooted the camera about 2 s after the press.[^cam5]
- **No anti-shock while a log is pending.** An anti-shock single shot while a log dump was pending froze the camera.
  The root cause is unknown.[^cam5]
- **The Live ND bridge admits only job 11 with an ND record.** Other jobs need their own controller, never a
  bypass.[^fw5]
- **OM-5 image-engine request packets are 8 bytes bigger than the E-M5 III's.** They are 84 B against 76 B, with the
  payload slot at +71 against +63. So donor setters can't go straight into the E-M5 III programming tables. Use an
  indirect shadow payload as Live ND job 11 does.[^fw5]
- **Check what a porting tool produced before trusting it.** Our first Live ND code came from the E-M1 III, moved over by a
  tool that placed 42 short jump stubs (`0xd0` bytes) on top of the start of the read-only data. That left 181 references
  to data and RAM `0xd0` too low. The code had two more faults. The E-M5 III's image-engine task never passes on ND event
  bits `0x10` to `0x80`, and a failed finish never reported that it was done, which hangs the shooting sequencer. We had
  only used those builds with Live ND switched off, and a reviewed version of the tool fixed the shift.[^fw1]
- **Donor jobs loaded over job 9's RAM break High Res Shot, not normal photos.** Job 9 is the 8-frame High Res
  compose. A normal photo is developed by the fixed image pipe (`0x9f000000`) and runs no image-engine job.[^fw21]
- **Know which camera jobs share your engine slot.** In the OM-5 II program, the S-AF job and the Live ND job use slot
  0, the same slot our network uses. The jobs queue up and run one at a time, so a long pass there can delay focusing but
  doesn't overwrite the camera's job. The task that handles live-view frames can also put jobs 1 and 10 on slot
  0.[^fw22] We haven't measured how often.
- **Read the live-view raw frame with the right row length.** It is 1456 × 1088 with a 1664-byte row. Read with twice
  that row length, it still looks plausible, but each row then holds two sensor rows of different colours.

## Live view

Live view is easy to hook in the wrong place, because its numbering and its processor differ from what the main
shooting code suggests.

- **The live-view frame event has a different number on each body.** The frame is event 13 in the E-M5 III's live-view
  task and event 9 in the OM-5 II program. Map an event number again for each body before hooking it.
- **Live view runs on the third core.** The live-view task is the movie-recorder task on CPU2, not on the main core.
  Code called from its per-frame routine runs there.
- **The live-view detection picture doesn't need Face Priority.** With Face Priority off from power-on and plain C-AF,
  a mod reading the detection job's 480 × 480 picture gets 41 to 47 of them a second, and turning Face Priority off
  mid-session doesn't stop it.[^cam-fp2] An earlier run that saw no picture most likely had the AF mode on C-AF with
  tracking, which runs live view in another frame mode chosen from other settings.[^inf-fp] Face Priority On still
  limits the AF mode to plain C-AF.[^cam-fp]

## ARM co-processor

The ARM co-processor runs Linux and talks to the main processor over a small message link, ISC. Starting,
stopping or messaging it at the wrong time hangs or resets the camera.

- **Check the CA9-started byte before any ISC call.** ISC calls take hardware locks that retry forever, and a
  "timeout" argument doesn't bound them. Start the CA9 only through its manager, because the worker is core-1
  only.[^fw5]
- **Power the ARM by posting to the CA9 manager queue with owner Take.** Request word 1 is on and 0 is off. Never post
  `0x00010000` (Wi-Fi off), because it stops the ARM even when other users need it. Don't call the start and stop
  workers directly, because the start blocks until Linux boots.[^fw5]
- **Convert addresses between the MN103 and ARM views with the native helpers.** The MN103-to-ARM helper masks with
  `0x3fffffff` and covers MN103 addresses `0xa0000000` to `0xdfffffff` only. The inverse maps ARM addresses below
  `0x20000000` to the `0xc...` view and the rest to the `0x8...` view. A helper that just adds `0x80000000` works
  only for `0xa...` and `0xb...` addresses, so never pass it pool bank 2 at `0xc4000000`.[^fw15]
- **ISC allows one reader per channel, and its inboxes are tiny.** A second reader on a channel gets "busy" (−3) at
  once. Each side's inbox is 240 bytes and a message is at most 128 bytes, so senders with time-out 0 must handle
  "full" (−4). Sixteen unread messages on the ARM stop delivery on every channel. Short receive buffers truncate
  silently. Send time-outs count kernel ticks, not milliseconds.[^fw20]
- **Never pair one body's main program with another body's ARM programs.** The E-M5 III and the OM-5 family speak
  different ISC protocols, and Wi-Fi command 997 is a factory radio command on one and a heartbeat on the other.[^fw20]
- **Stopping the ARM waits for ever for its answer.** On the E-M5 III and the OM-5 II the stop worker has no time-out,
  so an ARM that has crashed hangs power-off.[^fw20]
- **Mod channels.** ISC channels 0, 7, 9, 10, 22, 23, 32 to 36 and 38 to 47 are unused on the E-M5 III and the OM-5 II.
  Don't log over ISC channel 14 on the E-M5 III ARM, because `sccore`'s shell already reads channel 15.[^fw20]
- **Don't start the ARM mid-shot.** When a build posted Take on at state 34, the camera reset. The cause is open. Keep
  the ARM Linux RAM, which is reloaded from flash on every start, free of HHHR buffers.[^cam7]
- **Don't stop the ARM mid-shot either.** When a build posted Take off in the silent-single shot hook, the camera reset
  too. Post Take on and off only at an Idle (0) or Standby (11) state change. The ARM running during body-button shots
  is fine. A later build confirmed that start and stop at Idle are safe.[^cam7]

## Menus and screens

The menus and screens are built from fixed-size lists that the firmware sized for itself. Extending them past those
sizes resets the camera, and the emulator does not always show it.

- **Don't extend fixed-size picture lists or counts the firmware sized itself.** In the first mod loader versions,
  MENU reset the camera anywhere, with or without a card, although the om-emu tests passed.[^cam10]
    - The build extended the Custom Menu letter-cell picture lists. It wrote entry 22 into the 16 zero bytes after
      each list and raised 32 widget template counts from 21 to 22.
    - The Wi-Fi shell captured an NMI on CPU0 in the list copy routine. The same build without those edits works.
    - A new menu letter now uses the stand-in glyph.
    - For a crash, capture the NMI dump over the Wi-Fi shell (`nc ... | tee`) before bisecting.
- **GUI picture widgets (class `0x8003`) take at most 8 picture states.** The widget caches one picture pointer per
  state at object +172 for 8 states, so state 8 and up reads a wild pointer and resets the camera. om-emu reads zero
  there and hides it. A side-bar editor test hit it with +2 on a 12-state digit widget.[^cam9]

> [!WARNING]
> Don't run the settings-store `size` shell sub-command (it prints "b/c/m %08d/%08d"). It measures each store by
> running the default rebuilder on the live image. The user settings become defaults, and the next power-off saves
> that.[^fw8]

## Webcam

Reviewing our own streaming code turned up three mistakes. The rules keep them from coming back.

- **Don't treat LST and IOC as errors in the DEPEVT status check.** They are set when a transfer completes normally. The
  second webcam test's check would probably have stopped the stream after one good frame. The fix was to test only the
  bus error bit (`and 1` instead of `and 15`).[^fw4]
- **End the transfer on reset and disconnect.** The second test's code skipped EndTransfer, unlike stock.[^fw4] With that
  fixed, the picture survived a replug.[^cam1]
- **Keep a pacing gate below the timer period.** A 34,000 µs gate equal to the 34 ms timer period can skip a tick that
  comes slightly early.[^fw4] That fits the 21.6 fps we [measured instead of about 29](../features/webcam.md#timing).

## Testing and tools

The emulator and our checks catch many mistakes before a flash, but each covers only part of the camera. Knowing what
a pass does not cover matters as much as the pass.

- **om-emu is not a boot test.** On the E-M5 III, OM-5 and OM-5 II it never runs the boot stub, the section loader or
  USRSTART2-5, because its lab ends the init task. A build that breaks the start chain or the card updater's start can
  pass every om-emu script. We use two checks of our own for this. One compares a build's changes with the
  code that start-up and the card updater can reach. The other gives the update file to the camera's own validator in the
  emulator.[^fw6]
- **An om-emu pass covers only the interface, menus and settings.** On these three bodies it stands in for the shooting
  state machine, burst, the image engine, block2 and the ARM, and by default CPU1-3. Hooks there are never reached, such
  as the Live ND sites and the HHHR hook in our port. Check whether your hook ran at all before you count a
  pass.[^fw5] [What om-emu can do](../tools/om-emu.md#what-it-does-now) has the current list, with the parts you can turn
  on.
- **Delete the result file before each om-emu run.** A run that crashes while opening the session writes no result, so
  a script that reads a fixed path sees the last pass instead.[^fw5]
- **Check every build without running it before it is packed for flashing.** Our pre-flash check caught a hook that could
  run before its section was ready, and found Live ND guards overlapping an HHHR guard. om-emu alone passed a build with a
  hook into never-loaded code, because it doesn't run that path.[^fw6] [Testing](testing.md#pre-flash-check) says how
  this check differs from the public one.
- **Disassemble the stabiliser program (LUKE) as plain `mn10300`, not `am33-2`.** Its maths extension ops (`udf`)
  share encodings with AM33 instructions, so `-m am33-2` shows `fadd`, `mcst48` and similar instructions it never
  uses. The same pass showed that LUKE has no handler for the target-position drive (`bc` id 11), which earlier notes
  listed as a route to star tracking.[^fw9]
- **Don't read image-engine registers from mod code.** The slot status word `E+0x200000` is read by the driver only
  inside its worker. Read from our loop it raised an address error that froze live view at half-press and at a
  screen switch. Learn completion from your own job callback instead.[^cam-addec2]
- **`.word` is 16 bits in the MN10300 assembler.** GNU as for mn10300 emits two bytes for `.word`, so a table of
  32-bit values written with it is silently cut and shifted. Use `.long` (or `.4byte`) for words and `.hword` for
  halves. A Python replay of the decode code caught this before any flash.[^tool-word]
- **One photo is not a result.** We once mistook motion blur for a successful merge and had to retract it.[^fix1]

## Donor bodies

Newer bodies are the source of our ports, but their firmware carries text and code that the body never uses. These
rules keep us from porting something that isn't there.

- **The OM-5 does not switch to a "Live ND buffer layout" at run time.** Its preview ring pools are built at every
  boot like all pools, and are simply used only while the preview runs. The pool-map "flag `0x100`" is the lock-tag
  word at pool +16, not a layout flag. Adding pools the OM-5 way would put new code in boot-time static init. If that
  goes wrong the camera may not start. The boot area's updater might still work, but we have never tested
  [recovery](../firmware/recovery.md) from this failure. Make pools lazily at preview start instead.[^fw7][^fw23]
- **A menu string is not a feature.** OM-5 II GUI strings and MODE_* keys list features the body does not offer (Human,
  Birds and Dogs & Cats subjects, ND32/64/128, Live GND imaging). They are shared OM-series UI text. Likewise the
  MDET_DL subject-detect code in the E-M1 III, OM-5 and OM-5 II is dead code. Only the E-M1X and OM-1 family ship it.
  Confirm a feature with reachable code or an om-emu menu run before calling it a donor.[^fw5]

## Corrected beliefs

Things we thought were true, and what turned out to be the case.

| belief | truth |
|---|---|
| Hidden USB Mode value 1 = tether | HID PC-remote (PID `0x132`) |
| camecon re-enable gives a webcam | it answered every command with "not supported", and there are no live-view ops. On stock-based firmware a webcam mode has to be ported |
| HHHR / Live ND / Star AF are menu-hidden like focus stacking | compiled out, ports needed (though the Live ND plumbing is present but off) |
| E-M5 III is TruePic IX | TruePic VIII (but not distinguishable as silicon from firmware) |
| E-M1 III → E-M5 III match ≈ 50% | 81-83% once LZ4 sections are expanded |
| E-M1 III is the donor | OM-5 1.2 (memory map fits 1 GB)[^pol2] |
| The OM-5 lengthens frames by capping fps | the OM-5 sends kind `0x400` + fps 0 from DigitalNd. A photo = ≤16 frames at the set Tv |
| `0x606320f2` is fwrite | it's fread. fwrite is `0x60631fe8` |
| iseq name table is {name,id} | {u32 id, char *name} |
| Prop 36537 is the hidden Live ND switch | a develop/gradation setting. Don't use it |
| The only card updater is in block0 (FIRMUP_CLI) | the boot area has [its own](../firmware/recovery.md#stage-2), which an OK-held start can run without block0[^fw23] |
| OM-5 II does ND64/128 | strings only. The merge stops at 16 frames (ND16). Extending the step selector adds ND32/64 to the menu, but the 16-frame merge limit stays, so the blur is at most ND16's ([Live ND](../features/live-nd.md#nd32-and-above))[^inf2] |
| One test photo showed a merge | motion blur, retracted[^fix1] |
| Bundled binutils has `ld` | as/objdump/objcopy only |
| `0x6017f475` / `0x6019faf0` are our hooks | stock bytes decoded at the wrong offset |
| Selector 1 / Pop Art needed for allocation | only for the old typed-arena route |
| Allocation refusals were a code bug | selector 2 = HIGH_ISO from auto ISO in a dark room. Test at fixed ISO 200 |
| ND32 via longer burst frames[^pol1] | the OM-5 merges ≤16 frames at the set Tv. ND32 has no donor code and needs our own two-pass design |
| Route source = ctx byte 24949 (prop 38497) | doubtful. 24948/24949 look like bracketing info |
| `0x603fceb1`.. switch = readout setup per route | metadata tags (kinds 104/109) and the bracketing map |
| Main-pool address lookup is linear | two-block class, ids 9-20 in the second block |
| OB/WB are set at capture prep | filled later, at the metadata step |
| Job 9 is raw development in 8 strips | job 9 is the High Res Shot 8-frame compose. Normal photos use the image pipe, no image-engine job[^fw21] |
| E-M5 III has no Live ND code at all | the OM-5 plumbing is compiled in, switched off |
| Webcam Photo Booth reopen bug is in the camera | the Mac's log points to the computer, because the host never calls startStream on reopen. The same fault after a sleep was not traced |
| The HHHR ARM reference frame maps request +4, and every pool keeps its bitmap at +64 | frame 0 maps +0 (the Y image), and 40 base-class pools keep it at +4. Caught by another tool's build[^fw5] |

*Beliefs we held and later corrected.*

## Dead ends

Approaches we tried or considered and dropped, with the reason. Please don't redo them without a new idea.

- Forcing debug flags (`fcs seq set2 6`, `mode_digital_nd`) to switch features on. The engines are compiled out.
- Auto-closure porting of Live ND shooting helpers. It pulled in other subsystems, so we matched by hand instead.
- Webcam live frames while USB-connected, in the port to stock-based firmware. The camera [probably leaves shooting
  mode](../features/webcam.md#why-live-view-failed).
- Flashing another model's update file. We ruled this out without trying it on the camera. See
  [Whole-image swaps](../bodies/comparison.md#whole-image-swaps).
- A full OM-5 II UI transplant.
- Porting the [OM-1 deep-learning detector](../features/af-detect.md#subject-detection-hardware) to the E-M5 III.
  It needs CPU3 and the DML block, both absent on the E-M5 III. The [E-M1X detector](../features/subject-detection.md#e-m1x)
  runs as an image-engine job, which we [tested on our E-M5 III using XF2 test firmware](../features/subject-detection-older-bodies.md#benchmark).
- Merging raw frames on the CPU. A byte-wise merge took 0.46 s per 128-row band (about 14 s per frame), so we chose
  image-engine job 11.[^cam4]
- Porting the OM-5 capture command struct. It is 19 words against the native 16 (an extra pointer at +28). Use the
  native StlUhs instead.[^fw11]
- Frame-rate caps on the AE selector or request. They are a wrong model of the OM-5, which asks the sensor for longer
  frames instead.[^fw11]

## Further reading

- [Recovery](../firmware/recovery.md) explains what to do when a build does go wrong.
- [Modifying the firmware](../firmware/patching-techniques.md) has the build rules these lessons led to.

## Address reference

E-M5 III 1.7 block0 addresses (base `0x60021020`) unless noted. Rows marked "our port" or "our build" are in our test
firmware and are blank in stock 1.7.

| item | address |
|---|---|
| pool table, real address | `0x6053e158` |
| pool table, the typo | `0x60539158` |
| fread | `0x606320f2` |
| fwrite | `0x60631fe8` |
| stock bytes once taken for our hooks | `0x6017f475`, `0x6019faf0` |
| serial channel map | `0x600c2580` |
| serial port 3, port 1 | `0x98600000`, `0x98200000` |

*Addresses and names.*

| item | address |
|---|---|
| section 10 end as raised by the Live ND test builds | `0x61483000` |
| CPU 1/2 code buffer | `0xa1483000` |
| section 10 end in the decoded block0 | `0x61478000` |
| RAM with no code references | `0x61485000` to `0x61a00000` |
| main pool, second block (ids 9-20) | `0xc4000000` |
| upper limit for CPU reads | `0xc0000000` |
| ARM Linux RAM | `0xc0000000` to `0xc2aa0000` |
| peek build's upper limit | `0xdeffffff` |
| pool `0x0700` | `0xaa91d340` |
| program destination range | `0xa0000000` to `0xbfffffff` |
| physical-pool allocator | `0x600232c5` |
| native tee-open | `0x6010189a` |
| flash names (not CPU addresses) | `0x40000000` to `0x47ffffff`, and from `0x80000000` |
| native flash copy helper | `0x60022180` (`clr d0` at `0x6002234f`) |
| write guard's last window | `0x47b80000` to `0x48000000` |
| bank 6 trailer | `0x45d5ffe0` to `0x45d60000` |
| bracket info back end | `0x60308658` |
| its GUI caller | `0x607d289c` |

*Start-up, memory and flash.*

| item | address |
|---|---|
| Live ND image-engine bridge (our port) | `0x607ac076` |
| ISC dispatcher, send | `0x61206cfe`, `0x61205800` |
| ISC lock retries | `0x61206b95`, `0x6120597e` |
| CA9-started byte, its getter | `0xa2624f09`, `0x60059129` |
| CA9 start worker (core 1 only) | `0x60058e21` |
| CA9 manager queue u16 | `0x60041252` |
| letter-cell list copy routine | `0x60c944b6` (NMI at PC `0x60c94831`) |
| picture widget state cache | `0x60cc9888` |
| settings-store `size` handler (near) | `0x6005b81a` |
| default rebuilder call, into | `0x6005ca77` -> `0x6005c805`, into `0x623d1000` |
| webcam DEPEVT check byte (our build) | `0x613bb640` |
| stock EndTransfer path | `0x60c348fb` |
| shooting state machine | `0x602b...` |
| HHHR hook | `0x602a13b4` |
| HHHR guard (our port) | `0x600d079e` |
| readout switch once misread | `0x603fceb1` |
| metadata step (OB/WB) | `0x6040c7f5` |
| MN103 to ARM, ARM to MN103 helpers | `0x600590c9`, `0x600590f3` |
| console tee writer, ring pointer | `0x60022f61`, `0xa264dea8` |
| firmware file open used for writes | `0x60631f63` |

*Image engine, ARM, menus, webcam and tests.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^cam1]: Seen on our E-M5 III in the webcam tests, 2026-10-20.
[^cam2]: Seen on our E-M5 III using test firmware, 2026-10-24. Our test firmware is based on the stock 1.7 software.
[^cam3]: Seen on our E-M5 III using test firmware, 2026-10-26. Our test firmware is based on the stock 1.7 software.
[^cam4]: Seen on our E-M5 III using test firmware, 2026-10-29. Our test firmware is based on the stock 1.7 software.
[^cam5]: Seen on our E-M5 III using test firmware, 2026-10-30. Our test firmware is based on the stock 1.7 software.
[^cam6]: Seen on our E-M5 III using test firmware, 2026-11-04. Our test firmware is based on the stock 1.7 software.
[^cam7]: Seen on our E-M5 III using test firmware and read in the firmware, 2026-11-06. Our test firmware is based on the stock 1.7 software.
[^cam8]: Read in the firmware and seen on our E-M5 III, 2026-11-12.
[^cam9]: Read in the firmware and seen on our E-M5 III in a side-bar editor test, 2026-11-20.
[^cam10]: Seen on our E-M5 III using test firmware, until 2026-11-22. Our test firmware is based on the stock 1.7 software.
[^ext1]: Reported by other projects from their owners' cameras, 2026-11-18. caduceus-ep7 `docs/SD_V2_CRASH.md` (E-P7) and caduceus-om5 `research/OM5II-IMAGE-STORE-FAULT-2026-11-11.md` (OM-5 II).
[^ext3]: Reported by the camera-stuff project from its GX1/GX2 probe (`research/NOTES.md`), 2026-11-07, not our camera.
[^ext2]: Reported by the OMKit project from an OM-5 II, not our camera. Its `docs/architecture.md` §6, read 2026-11-21.
[^cam14]: Seen on our E-M5 III using test firmware, 2026-11-19. Our test firmware is based on the stock 1.7 software.
[^cam15]: Seen on our E-M5 III using test firmware, 2026-11-22. Our test firmware is based on the stock 1.7 software.
[^emu1]: om-emu and preflash checks, 2026-11-23.
[^emu2]: Seen in om-emu, 2026-11-22.
[^fw1]: Read in our port code, 2026-10-21.
[^fw2]: Read in our build tools, 2026-10-29 and 2026-10-30.
[^fw3]: Read in the firmware, 2026-10-31.
[^fw4]: Read in our webcam code, 2026-10-20.
[^fw5]: Read in the firmware, 2026-11-05.
[^fw6]: Read in the firmware and our tools, 2026-11-07.
[^fw7]: Read in the firmware, 2026-11-15.
[^fw8]: Read in the firmware, 2026-11-18.
[^fw9]: Read in the firmware, 2026-11-23.
[^fw10]: Read in the firmware, 2026-11-25.
[^fw11]: Read in the firmware.
[^fw12]: Read in the firmware, 2026-11-12.
[^fw13]: Read in our build tools and the MN10300 toolchain, 2026-11-05.
[^fw15]: Read in the firmware, 2026-11-06.
[^fw20]: Read in the firmware, 2026-11-30 ([ARM link](../hardware/isc-link.md)). E-M5 III 1.7, OM-5 1.2, OM-5 II 1.1.
[^fw21]: Read in the firmware, 2026-11-30 ([still develop](../firmware/still-develop.md)). The name High Res Shot is inferred.
[^fw22]: Read in the firmware, OM-5 II 1.1, 2026-11-30 and 2026-12-23: the callers of jobs 1, 10, 12 and 18, the slot
    they use and the slot's queue. The focusing delay is inferred.
[^fw23]: Read from a flash backup of one E-M5 III, 2026-11-23 and 2026-11-30.
[^inf1]: Inferred for the E-M5 III, 2026-11-11, from a camera restart in fishcu/oly_fw_analysis.
[^inf2]: Reported by another project, 2026-11-18. The 16-frame limit was read in the OM-5 II firmware by this project, 2026-12-11. Not tested on a camera.
[^inf3]: Seen by atx's fenykl project on an E-PL3, 2026-10-19. Inferred for the E-M5 III. See our fenykl notes.
[^pol1]: Decision 2026-10-31.
[^pol2]: The OM-5 1.2 has been the donor since 2026-10-22.
[^fix1]: A retracted reading. See [History](#history).
[^cam-lad]: Seen on our E-M5 III in our Doom tests, 2026-12-04.
[^cam-addec2]: Seen on our E-M5 III using XF2 test firmware, 2026-12-09.
[^tool-word]: Found in our detector's decode tables, 2026-12-09.
[^cam16]: Seen on our E-M5 III using XF2 test firmware, 2026-12-04.
[^cam-fp2]: Seen on our E-M5 III using XF2 test firmware, 2026-12-10.
[^inf-fp]: Inferred from the firmware, 2026-12-10.
[^cam-fp]: Seen on our E-M5 III using XF2 test firmware, 2026-12-09.

[^omk-cache]: Reported by the OMKit project in its OM-5 II memory notes, 2026-12-16, including the camera reset.
    We haven't reproduced the reset ourselves. Our mod checker rule followed from their report.


## History

- 2026-12-29: we wrote that section 7 is read second. Sections are read in number order.
- 2026-12-29: we wrote that a power cut while block0 is written leaves no updater, and that the only card updater is in
  block0. Both came from before we read the boot area, which has its own. Recovery from that power cut is still untested.
  We also wrote that a fault in boot-time static init can't be recovered from the card. That was too firm, because
  nobody has tested it.
- 2026-12-23: we wrote that live view puts only autofocus jobs and the Live ND preview on the engine. Its frame task can
  also run jobs 1 and 10.[^fw22]
- 2026-12-10: the live-view detection picture was thought to need Face Priority On. It doesn't, and the earlier
  run was most likely on C-AF with tracking.
- 2026-11-22: the MENU reset in the first mod loader versions was first put down to the cache. The picture-list edits
  caused it.
- 2026-11-05: an earlier note called the ~5 MB zero run `0x61483b31` to `0x61858fe0` likely zero-init data, not free,
  and listed using the zero runs in block0 as free space as a dead end. The area after section 10 is `0xff` padding
  the loader never copies.
- One test photo was read as a successful merge. It was motion blur, and the reading was retracted.


