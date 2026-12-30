# Failure patterns

<!-- human page -->
<!-- house style -->

We managed to leave [empty log files on the card](#shooting). We found three quite different reasons for it, one after another.

That's worth bearing in mind if you recognise a symptom here. These are things that went wrong on our E-M5 III
with modified firmware, including XF2 test firmware based on the OM-5 II's software. The middle column says
what went wrong in our case, as far as we could tell.

## Key points

- If you're trying to get a camera working again, start with [Recovery](../firmware/recovery.md).
  Some failures have no tested way back.
- If you're checking a build, the last column includes suggestions as well as checks we've tried. **Passing these
  checks doesn't prove a build is safe to flash.**
- We use [om-emu](https://github.com/flatpanda/om-emu) for many of the checks. The camera can still run code the
  emulator never reached. That's a particular problem with shooting.

## Start-up

Does it keep restarting? One of our builds restarted the camera **once** each time we switched it on.
After that it behaved itself. It would have been easy to file this under boot loops and look in quite the
wrong place.

| symptom | what we found | what to check |
|---|---|---|
| Boot loop, or a dead camera at power-on | The camera loads sections one after another in the background. An early hook jumped to code that hadn't loaded yet. | Check early hooks for jumps into later sections. Use the emulator's section monitor to flag any section the build touches earlier than stock. |
| Fails on some start-ups only | An early hook jumped into a section that was still loading on some starts. | Use the static check with the latest possible load. The emulator skips this part of start-up. |
| Black screen from power-on | A driver kept its working data in an unused gap inside the code area. We suspect the write tripped memory protection. We don't know exactly why the screen stayed black. | The code-write monitor watches for stores into the always-loaded code. |
| One reset at every power-on, then normal | Later Live ND builds did this even when nobody had switched Live ND on. The [most likely cause](../features/live-nd.md#power-on-restart) is a section made longer so that it ended right where another core's start-up code is kept. | Leave space before the other core's start-up code. Restoring the original section end was one of several changes, so the cause is still uncertain. The emulator starts the other cores too late to show the restart. |

*Start-up failures, suspected causes and checks.*

## Menus and screens

Both menu resets came from adding one item too many. When the reset happened was a clue to which list to look at.

| symptom | what we found | what to check |
|---|---|---|
| Reset when a menu value is chosen | The widget had a fixed number of states. Our new value took it one past the end and it read an invalid pointer. | The emulator caught this by comparing the state number with this widget's range where it's used. |
| Reset on opening the menu | A picture list was made one entry longer and overwrote the colour index table stored right after it. | The static check counts entries. The emulator caught the bad colour index with the Custom Menu letter column in focus. |
| A screen opens but draws nothing | We used the wrong kind of draw call for the layer. | Suggested check — compare screenshots in the emulator. |

*Menu and screen failures, suspected causes and checks.*

## Shooting

We include logging here because the logger itself can get in the way of a shot. One delay came from opening
a file before we'd even checked whether we wanted to write to it.

| symptom | what we found | what to check |
|---|---|---|
| Reset on the shutter press | We'd mistyped one digit in an absolute address. The simulators had the same typo. | Require evidence from the stock firmware for every absolute address in a build. |
| Frozen live view | A lock was taken inside a completion callback. That callback runs in interrupt context, where blocking is not allowed. | A kernel check for blocking calls made from an interrupt. It hasn't caught this failure, because the emulator didn't reach the code that failed. |
| Hang until the battery is pulled | Our check turned down an image-engine job. We then stopped the worker for good. The camera hung when it next needed the engine. | Test each job record against the check's rules before flashing, and return an error instead of stopping the worker. |
| Reboot when reading a buffer | Some memory blocks cannot be read by the main processor the usual way. | A suggested rule would flag reads outside the known memory windows. The emulator didn't reach this read. |
| A feature stops working after a while | Two pieces of new code used overlapping scratch memory. | We'd like a check for writes to another feature's scratch space. |
| Shutter delay | New code opened a file on every press before checking whether it was needed. | We'd count file operations per press. Keep file access off the shutter path. |
| Empty log files on the card | First we used an uncached buffer. Then the names were too long for 8.3. Finally we called the read function when we meant to write. | Write from a heap buffer, with 8.3 names and `fwrite` ([Gotchas](gotchas.md#cache-and-card-files)). |

*Shooting failures, suspected causes and checks.*

## Emulator limits

Take the frozen live view. We have a check for blocking in an interrupt. We also have a build that did just
that on the camera. Put the two together in the emulator and the check tells you nothing, because it never
gets as far as the callback.

For shooting we still rely mostly on reading the code and on static checks. On the E-M5 III, OM-5 and
OM-5 II there are three limits worth knowing about.

- We don't get real timing, a sensor or an image engine.
- The processor caches aren't modelled by default. Newer om-emu and our
  [om-emu additions](../tools/om-emu-additions.md) each offer a check for CPU 0's data cache.
- By default only the main core runs. Newer om-emu can run CPU 1 without CPU 2. Our additions can run
  either on the E-M5 III, but only after the main core has started.

For three of the checks in our additions we've been able to go back to the build that went wrong on the camera. The section monitor
caught the early jump, the code-write monitor caught a write into the program, and the serial tap caught a
message with no address. Each check passed both the corresponding fix and the stock firmware. Two menu rules also caught their respective faults and passed the fixes.
We haven't yet caught a camera failure with the cache model, heap fill or kernel checks.

## Further reading

- [Gotchas](gotchas.md) has the shorter one-line warnings.
- [om-emu additions](../tools/om-emu-additions.md) describes the emulator checks.
- [Recovery](../firmware/recovery.md) explains what to do when a build does go wrong, and which failures have no tested
  way back.

## History

- 2026-12-29: we had put the black screen down to stale code in the cache. We now suspect memory protection.
- 2026-12-29: the menu reset now names what the longer picture list overwrote, and the empty logs have all three causes.
- 2026-12-29: we had written that every emulator check failed its broken build and passed the fix. Three of our emulator
  additions did that. The two menu rules are counted separately.
- 2026-12-29: we had blamed the single restart at every power-on on the task that creates tasks for the other processor
  cores. The most likely cause is now a raised section end, and that isn't proven.
