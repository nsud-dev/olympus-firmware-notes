# Core communication

<!-- house style -->

*New to these guides? Read [Before you start](before-you-start.md) and [Operating system](operating-system.md) first.*

When CPU0 submits an image-engine job on the E-M5 III running firmware 1.7, it puts a function and argument into
an uncached call ring and rings CPU1's doorbell. CPU1's interrupt handler drains the ring and runs the posted
function. CPU1's DSP workers handle image-engine jobs and submit them to the engine.

## Key points

- CPU0, CPU1 and CPU2 each run their own μITRON kernel and use uncached RAM or a separate shared area for shared data.
- A lock bit protects a shared update. A doorbell interrupt tells the receiving core when it has work to pick up.
- A task setting a remote flag through `OlyEvStCpu` waits for the owning core's CPUCONN task to reply. A function
  posted to the call ring runs in the receiving interrupt. A CPUCALL function runs later on a task.
- The ARM runs Linux and exchanges messages with the MN103 cores through ISC, which has its own doorbells and shared
  memory.

The task tables and the main request paths are mapped. The contents of the messages behind doorbell bit 2 and the
precise scheduling effect of the separate kernel kick remain open.

## 1. Core roles

CPU0 runs the user interface, shooting sequencer, autofocus control, lens and stabiliser links, and the main still
record pipeline. CPU1 and CPU2 have their own task tables. The division of movie and autofocus work between
the cores is partly inferred.

- CPU1 runs the image-engine job workers, the camera side of the wireless link, graphics, the movie file writer
  and encoder framework, and some autofocus image work. Its ARM power manager starts and stops the Linux helper.
- CPU2 runs the movie recorder, still-record helpers for white balance and review images, motion and scene
  detection, and movie audio.
- At start-up CPU1 and CPU2 load the main program's sections from flash while CPU0 continues booting.

Each MN103 core also runs its own system and user shells. The ARM runs the Linux services for Wi-Fi, Bluetooth and
the handheld high-res helper.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| core number of the running core | (0x8050) | [code] |
| task tables CPU1 / CPU2 | 0x6003c460 (73 tasks) / 0x6003d544 (29 tasks), names 0x6143ccee / 0x6143d4e6 | [code] 2026-11-25 |
| names like `MOV_ENC_VIDEO_CPU1`, `IMGPRO_MDL_CPU2` | other kernel objects, not tasks (corrected 2026-11-25) | [code] |
| what each task does | [CPU1 and CPU2](../hardware/cpu1-cpu2.md) | [code] names, roles [inferred] |
| ARM programs and their channels | [ARM co-processor](../hardware/arm-coprocessor.md) | [code] |

*The task tables of CPU1 and CPU2, and where each core's roles are recorded.*

Sources: [CPU1 and CPU2](../hardware/cpu1-cpu2.md), [Chip overview](../hardware/soc-overview.md#communication-between-cores).
</details>

## 2. Shared memory

The three MN103 cores see the same RAM through cached and uncached addresses, as described in the
[MN103 primer](mn103-primer.md#7-the-address-space). Each core has its own write-back cache. A cached write can
still be in the writer's cache when another core reads RAM. The call rings use the uncached view so both sides
access the same RAM without going through their caches.

A shared block holds the kernel pointer table and the serial port state. Each kernel owns its data, and another core can
find that data through the shared table. The same area also holds other shared objects, such as a live-view frame pool.
Where more than one core can change a structure, the cores guard it with lock bits (section 3).

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| kernel pointer and UART block | 0x8ff00000-0x8ff000bc; per-core kernel pointer at 0x8ff00004 + 4 × core; UART state 0x8ff0005c | [code] |
| nearby live-view pool object | 0x8ff001d4 | [camera] |
| cached / uncached views | 0x6xxxxxxx / 0xaxxxxxxx | [camera] |

*The shared block and the two views of RAM.*

Sources: [OS and framework](../firmware/os-and-framework.md#task-table-route), [memory map](../hardware/memory-map.md), [caches](../hardware/caches.md).
</details>

## 3. Lock bits

A core can mask interrupts to keep its own handlers out of an update. The other cores can still run, so the
firmware uses shared lock bits to guard shared updates.

A core tries to take a lock with `bset`, which sets the bit and reports its previous value. If the bit was clear,
the caller proceeds and later clears it with `bclr`. If the bit was already set, a try-once caller returns and
a spinning caller retries. The design relies on the test and set being atomic across cores. The kernel and ISC
lock paths also mask interrupts on the core taking the lock. A spinning caller can remain stuck if the owner
fails to release the bit.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| lock area | 0x8fe00000-0x8fe0003f: lock n = bit n&7 of byte 0x8fe00000 + 8 × (n>>3) | [code] |
| try / release primitives | 0x600587d6 / 0x600587e0 | [code] |
| lock manager (mode 0 try once, 255 spin) / release | 0x600587e6 / 0x6005892d | [code] |
| kernel lock (bits 1 and 2) | 0x6003870f / 0x6003871c, used by 0x600368fa, 0x60031ade, 0x60031b67 | [code] |
| ISC's own copy | 0x61206b6d | [code] |
| `bset` atomic across cores | the design depends on it | [inferred] |

*The lock area and the routines that take and release locks.*

Sources: [Chip overview](../hardware/soc-overview.md#communication-between-cores).
</details>

## 4. Doorbells

Shared memory and locks let cores share data, but a core still needs a way to tell another "look now" without making
it check memory over and over. For that, each MN103 core has a small register block. Writing a bit to it raises an
interrupt on that core. This is a **doorbell**.

CPU0 installs a handler for interrupt 169 on each MN103 core at start-up. The receiving core's handler reads
the set bits, acknowledges them, and takes the action associated with each bit:

| bit | meaning |
|---|---|
| 0 | a remote kernel call is waiting: wakes this core's request server (CPUCONN) |
| 1 | a reply to this core's remote kernel call has arrived: wakes the caller |
| 2 | scan the other cores’ outgoing message slots |
| 3, 4, 5 | a cross-core call is waiting from CPU0, CPU1 or CPU2 (section 6) |

*What the receiving core does with each MN103 doorbell bit.*

The kernels also have a separate kick on interrupt 170. It appears to ask the receiving kernel to reconsider
which task is ready to run. The ARM uses different doorbell bits and arrives on interrupt 168 on the MN103 side.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| doorbell blocks | CPU0 0x99200400, CPU1 0x99300400, CPU2 0x99b00400 | [code] |
| raise / acknowledge | write the bit to +0x08 / +0x0c | [code] |
| handlers on CPU0 / CPU1 / CPU2 | 0x60053f11 / 0x60054012 / 0x60054116 | [code] 2026-11-25 |
| CPU0 installer | 0x600535f7 | [code] 2026-11-25 |
| bit-2 message slot scan | 0x60054218 | [code] 2026-11-25 |
| kernel kick to another core | write 1 to +0x10; routines 0x600300a1, 0x600300c3, 0x600300e5, named in the three kernel configs (0x60041528, 0x600416b4, 0x60041840) | [code]; purpose [inferred] |
| fault request | +0x00 (0x60058333) | [code] |
| ARM bells, interrupt 168 | installer 0x60058634, handlers 0x600584ee / 0x6005859a / 0x600585e7 | [code] 2026-12-29 |
| unexpected inter-core interrupt message | 0x60054fa8 | [code] |

*The doorbell register blocks, their offsets and the handlers.*

Sources: [CPU1 and CPU2](../hardware/cpu1-cpu2.md#doorbell-bits),
[interrupts, timers and DMA](../hardware/interrupts-timers-dma.md), [ARM link](../hardware/isc-link.md).
</details>

## 5. Kernel calls across cores

An object id tells the [Olympus wrapper](operating-system.md#7-kernels-per-core) which core owns the object.
When a CPU0 task uses the event-flag wrapper to set a flag on CPU1, the wrapper writes a request into a shared
slot, rings CPU1's doorbell on bit 0 and waits. CPU1's interrupt handler wakes its CPUCONN task. CPUCONN runs the
kernel operation on CPU1, writes the result to the slot and rings CPU0 on bit 1. CPU0's interrupt handler then
signals the waiting caller.

Underneath, the kernel's own `set_flg` can reach another core's flag directly. It takes the core from the id, takes the
kernel lock and updates that core's kernel data. The task-level wrapper `OlyEvStCpu` does not take this shortcut for a
remote flag. It uses the request-and-reply path above.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| example: set event flag, any core | `set_flg` 0x60035b26: id → core (id >> 12), core's kernel data via 0x8ff00004 + 4 × core | [code] |
| kernel lock taken around it | 0x60038721 (mask interrupts, then lock bits) | [code] |
| remote event-flag wrapper path | CPUCONN op 3, proxy 0x600538fd | [code] 2026-11-25 |

*Direct kernel access and the wrapper’s CPUCONN request path.*

Sources: [OS and framework](../firmware/os-and-framework.md#kernel-objects-and-the-static-task-table),
[CPU1 and CPU2](../hardware/cpu1-cpu2.md#remote-kernel-calls-cpuconn).
</details>

## 6. Remote function calls

Each sender and target pair has its own 32-slot ring, including a ring from each core to itself. The sender masks its
local interrupts, checks for space, writes the function and argument to the uncached ring, and moves its write index
before ringing the target. A full ring makes the post return an error. The target's interrupt handler drains the
sender's ring and calls each function with its argument. Those functions run in interrupt context and must return
without blocking.

For work that may wait, the task-level call service saves the function and argument in a separate slot. It posts
a short ring callback that sends the slot reference to the target's CPUCALL queue. The interrupt handler runs
that callback. The target's CPUCALL task takes the reference from its queue and runs the saved function in task
context. A same-core request through this task-level service calls the function directly.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| post a call | 0x6005730b(d0 target, a0 function, a1 argument) | [code] |
| ring post read-back | reads the shared block before ringing the target | [code]; ensuring writes have landed [inferred] |
| image-engine job route | `ipjob_route` ring sites 0x603185eb / 0x60318688 / 0x60318884 | [code] 2026-11-25 |
| descriptor table | 0x60077700 (3 × 3 × 16 bytes: write index, read index, ring base, doorbell bit) | [code] |
| rings | 0xa2623fdc-0xa26248f2 with indexes, 32 × 8 bytes each (end corrected 2026-11-25 from 0xa26249f4) | [code] |
| doorbell address table | 0x60077790: 0x99200408, 0x99300408, 0x99b00408 | [code] |
| drain the ring from CPU0 / CPU1 / CPU2 | 0x600573ee / 0x60057442 / 0x60057496 (from the doorbell handler) | [code] |
| task-level call slots | 0xa26248f4-0xa2624f00, six 32-slot tables feeding `T_DTQn_0` | [code] 2026-11-25 |
| CPUCALL entry and same-core branch | 0x600576e2 | [code] 2026-11-25 |
| ring callbacks that enqueue CPUCALL work | 0x6005780a / 0x60057838 / 0x60057866 | [code] 2026-11-25 |
| CPUCALL task entries on CPU1 / CPU2 | 0x60057917 / 0x6005799a | [code] 2026-11-25 |
| `syscall` shell command | 0x60057a1d | [code] |

*The remote-call rings and the slots used for task-level calls.*

Sources: [CPU1 and CPU2](../hardware/cpu1-cpu2.md#task-level-call-service-cpucall),
[interrupt-level call ring](../hardware/cpu1-cpu2.md#interrupt-level-call-ring),
[Chip overview](../hardware/soc-overview.md#communication-between-cores).
</details>

## 7. ARM mailbox

A CPU1 power-manager task starts the ARM when a service needs it. The task waits for the ARM supervisor's first
message before marking Linux ready. The two sides use a hardware mailbox called **ISC** (Inter System Communication).
The 48 channels carry messages for services such as Wi-Fi, Bluetooth and handheld high-res shooting.

The sender locks the destination's inbound ring, writes the message, releases the lock and rings the ISC doorbell. Each
inbound ring holds 240 bytes and a message carries a 2-byte header and up to 128 bytes of payload. For larger transfers,
a message can refer to data in a 128 KB area mapped by both sides. On the ARM, the interrupt handler moves incoming
messages into slots organised by channel. The receiving service reads its channel.

> [!WARNING]
> Check that the ARM is ready before sending to it. ISC's lock acquisition has no timeout.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| ISC channels, control blocks | 48 channels, 0x8ff00c00 | [code] |
| shared memory | 0x62fe0000 (MN103) = 0x22fe0000 (ARM), 128 KB | [code] |
| ISC send / receive (blocking) | 0x61205800 / 0x6120581c | [code] |
| ARM started flag | byte 0xa2624f09 (getter 0x60059129) | [code] |
| ARM power manager | task TSK_CA9PWR_MNGR, loop 0x6005978d, runs on CPU1 (`SYS_CA9_PWR_MNG`, id 0x101c) | [code] |
| crash after a send with the ARM stopped | an HHHR test on our camera, 2026-11-05 | [camera]; cause [inferred] |

*The ISC mailbox, the shared memory with the ARM and the ARM power manager.*

Sources: [ARM link](../hardware/isc-link.md), [ARM co-processor](../hardware/arm-coprocessor.md), [HHHR](../features/hhhr.md), [gotchas](../reference/gotchas.md).
</details>

## Patching notes

The current core number identifies the local kernel. A hook touching another core's objects needs to use the
path appropriate to its context. A ring callback runs in an interrupt, while CPUCALL runs on a task. The system
shell's `syscall` command displays the call rings.

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P5 and 7 other cameras. [All cameras](../bodies/cameras.md).*

| step | E-M5 III 1.7 | OM-5 1.2 | E-M1 III 1.6 | OM-5 II 1.1 | OM-1 1.9 | PEN-F 3.1 |
|---|---|---|---|---|---|---|
| three MN103 cores | yes | **confirmed** (CPU2 strings) | **confirmed** | **confirmed** | **different**: four cores (CPU3) | **confirmed** (CPU2 strings) |
| lock bits at 0x8fe00000 | yes | **confirmed** | **confirmed** | **confirmed** | **different**: not at this address | **confirmed** |
| doorbell table 0x99200408 / 0x99300408 / 0x99b00408 | 0x60077790 | **confirmed** 0x6007a7b8 | **confirmed** 0x6007d3a4 | **confirmed** 0x6007b0cc | **different**: not found | **different**: not found |
| cross-core call service (`sys_callrequest`) | yes | **confirmed** (strings) | **confirmed** (strings) | **confirmed** (strings) | **confirmed** (strings) | not found in strings |
| ISC mailbox to the ARM | yes | **confirmed** | **confirmed** | not checked | not checked | not checked |

*Firmware desk checks by camera. String-only matches are marked in the table.*

"Confirmed (strings)" means the names are there. The code behind them wasn't compared.
[Chip overview](../hardware/soc-overview.md#communication-between-cores),
[ARM co-processor](../hardware/arm-coprocessor.md).

## Further reading

- [Chip overview](../hardware/soc-overview.md#communication-between-cores), the reference
  notes on communication between cores.
- [CPU1 and CPU2](../hardware/cpu1-cpu2.md), what the other two cores run.
- [ARM co-processor](../hardware/arm-coprocessor.md), the ARM side and its programs.
- [Operating system](operating-system.md), the guide to the kernel each core runs.

## History

- 2026-12-29: the ARM's doorbells were given as interrupt 171. They arrive on 168, and 171 is the ARM watchdog.

