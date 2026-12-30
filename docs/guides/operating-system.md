# Operating system

<!-- house style -->

*New to these guides? Read [Before you start](before-you-start.md) first.*

During a high-speed burst on the E-M5 III (firmware 1.7), the frame-completion handler runs in interrupt context and,
for each frame after the first, posts events to the shooting sequencer. The sequencer task is blocked on an event flag.
When the pending-event bit is set, the task takes the event and runs the handler for its current shooting state.

## Key points

- Each MN103 core runs its own μITRON kernel, and a CPU-qualified id names the core that owns the requested object.
- The CPU0 kernel schedules 144 tasks from a static table, and nearly all of them spend their time waiting on a flag
  or queue.
- An interrupt handler runs on the core that receives the interrupt and can notify a task through an interrupt-safe
  call. The task runs later under the scheduler.
- Generated OXF components and the hand-written shooting sequencer follow the same pattern. A task waits for an event,
  then runs the handler for its current state.

The interrupt entry path and CPU0's time slicing at priority 55 are mapped. The idle task's behaviour remains open,
as does the link from a compiled OXF active object to its queue and kernel task.

## 1. Overview

μITRON is a Japanese specification for small real-time kernels, written by the TRON project and used in a great many
cameras, printers and appliances. It is a specification, not one product. Each vendor writes or licenses its own
kernel to it. Which kernel Olympus used isn't known. Its error codes match version 4.0 of the specification.

A μITRON kernel offers a fixed menu of **objects**, and the camera has all the usual ones:

- **Tasks**: threads with an assigned priority and their own stack.
- **Semaphores** and **mutexes**: counting locks and ownership locks.
- **Event flags**: a word of bits a task can wait on ("wake me when bit 0 or bit 3 is set").
- **Data queues**, **mailboxes** and **message buffers**: three ways to hand data from one task to another.
- **Memory pools**: fixed-size and variable-size blocks a task can borrow and return.
- **Cyclic handlers** and **alarm handlers**: short functions the kernel calls on a period or once after a delay.

System calls interpret each **id** within the object type they operate on (`wai_sem(5)`: wait on semaphore 5).
Calls that can be made from an interrupt handler have their own `i`-prefixed versions (`iloc_cpu` instead of
`loc_cpu`). The usual style is to create the objects once at start-up from a configuration table, which is what this
firmware does for its tasks (section 3).

The scheduler picks from ready tasks by priority. In μITRON a **lower number means more urgent**, so a task that
becomes ready can pre-empt a less urgent one. On CPU0 the kernel tick rotates the priority-55 ready queue, giving
tasks at that priority 1 ms time slices.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| object types (`od` command list: tsk stk sem flg dtq mbx mtx cnd mbf mpf mpl cyc alm, plus `1`/`2` per CPU) | strings 0x600771c4 | [code] |
| μITRON 4.0 error legend (E_RLWAI, E_DLT, E_CLS, E_WBLK, ...), printed by `oserr` | 0x61443c20 | [code] |
| kernel call names in error messages (`wai_sem`, `sig_sem`, `tslp_tsk`, `act_tsk`, `get_tim`, `loc_cpu`/`iloc_cpu`) | strings | [code] |
| CPU0 priority-55 rotation | kernel tick calls `irot_rdq(55)` | [code] |

*Kernel object types, error codes and call names found in the firmware.*

Sources: [OS and framework](../firmware/os-and-framework.md#kernel-objects-and-the-static-task-table),
[kernel timer tick](../hardware/interrupts-timers-dma.md#timers).
</details>

## 2. Olympus's layer

Application code rarely calls the kernel directly. Olympus wrapped it in a small API whose names are two-letter
abbreviations: `OlyTaSt` (task start), `OlySmWt` and `OlySmSi` (semaphore wait and signal), `OlyEvSt`, `OlyEvWt` and
`OlyEvCl` (event flag set, wait and clear), `OlyQeRd` and `OlyQeWr` (queue read and write), and a `Dl` (delete) for
each. The eight identified `...Cpu` wrappers take an id that also names the owning core (section 7).

The ids are 16-bit constants kept in one block, so a call usually loads an id from a fixed address. Two pieces of code
that load the same constant use the same object.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| `OlyEvStCpu` / `OlyEvWtCpu` / `OlyEvClCpu` | 0x60051078 / 0x60051143 / 0x6005123a | [code] |
| `OlyQeRdCpu` / `OlyQeWrCpu` | 0x600513d2 / 0x600514a2 | [code] |
| `OlySmWtCpu` / `OlySmSiCpu` | 0x60051679 / 0x6005174e | [code] |
| `OlyTaStCpu` | 0x6005185f | [code] |
| meanings of the two-letter verbs | from the names | [inferred] |
| object ids (u16 constants) | around 0x60040b00-0x60041300, e.g. 0x60040dc0, 0x60040f9e | [code] |

*The Olympus layer's entry points and the block of object ids.*

Sources: [OS and framework](../firmware/os-and-framework.md#kernel-objects-and-the-static-task-table),
[useful routines](../hardware/mn103-cpu.md).
</details>

## 3. Task table

The CPU0 kernel has a table of 144 tasks. Each 28-byte record holds the task id, entry function, priority, stack size
and other start-up settings. The boot code starts tasks by id as it brings the camera up
([boot](boot.md#4-the-operating-system-and-the-first-tasks)).

The shooting sequencer runs at priority 25. When it becomes ready, it can pre-empt the many tasks at priority 55.
CPUCONN runs at priority 15 on all three cores. The function of CPU0’s priority-1 task remains open. The table gives
each task a small stack of 1 to 4 KB. The table has no names. Names such as PER_WDT and STB_SEQ come from log strings
printed next to the code that starts each task.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| static task table (main core) | 0x60038b5c, 144 records of 28 bytes. 0x60038b68 is the first entry field (corrected 2026-11-25) | [code] |
| id N = record N | checked: 25 → 0x600741c0 (PER_WDT), 142 → 0x6019c924 (Tsk_USHL), 143 → 0x6005f871 | [code] |
| +16 from the entry field | next record’s id (corrected 2026-11-25) | [code] |
| sequencer task | 0x602a0f90, record 117, priority 25, 4 KB | [code] |
| system shell task S_SHELL | 0x600570bd, record 141, priority 65, 4 KB | [code] |
| priority 1 task | 0x60052147 (record 1), role open | [code] |
| CPUCONN, priority 15 | 0x6005365e (CPU0 record 139, entry shared by all cores) | [code] 2026-11-25 |
| total stack | 0x67e88 bytes | [code] |

*The main core's task table and some of its records.*

Sources: [OS and framework](../firmware/os-and-framework.md#kernel-objects-and-the-static-task-table),
[CPU1 and CPU2](../hardware/cpu1-cpu2.md#task-tables).
</details>

## 4. Task states

Almost every task is a loop that waits, handles one thing and waits again. A waiting task uses no processor time, which
is why 144 tasks are practical.

The CPU0 watchdog task (PER_WDT) blocks on a queue and kicks the watchdog every 3 seconds. The shooting sequencer
blocks on an event flag without a timeout. Once the kernel schedules it again, the sequencer checks the returned
bits. If the pending-event bit is set, the task takes the event and looks up the handler for its current shooting
state. A second bit means there's a message in the sequencer's queue, and the task reads that and looks it up in the
same way. If the state has no handler for the event, the sequencer logs it and prints its recent event history.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| sequencer wait | `OlyEvWtCpu` (0x60051143) called at 0x602a0fc4 in `dispatchSequencerEvent`, flag id u16 at 0x60040dc0, wait pattern 0x62107750, timeout −1 | [code] |
| take pending event | 0x60227f32 | [code] |
| state table / current state | 0x6044f9e4 (20-byte records) / 0x62107744 | [code] |
| watchdog task wait | `OlyQeRdCpu`, queue id u16 at 0x60040f9e | [code] |
| watchdog kick period | 3 s | [code] |

*Where the sequencer and the watchdog task wait.*

Sources: [OS and framework](../firmware/os-and-framework.md#kernel-objects-and-the-static-task-table),
[shooting sequencer](../firmware/shooting-sequencer.md#how-the-stluhs-burst-streams-frames),
[recovery](../firmware/recovery.md).
</details>

## 5. Interrupts

Code runs in one of two contexts. **Task context** is ordinary code on a task's stack, and it may wait. **Interrupt
context** is code a hardware interrupt runs on top of whatever was running. It must return quickly without waiting,
because nothing else on that core runs until it does. A handler can set an event flag or post to a queue through an
interrupt-safe kernel call. The task that gets the notification does the slow work later, where waiting is allowed.

The high-speed burst completion routine is one example. For frames after the first, it posts sequencer events for the
frame entry and record while still in interrupt context. The sequencer task later handles the events in task context.
The Olympus wrappers call a check for interrupt context, and appear to use it to pick the interrupt-safe kernel call.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| "am I in an interrupt?" check | 0x600386ae, returns 0 in task context; 163 call sites | [code] |
| Olympus layer branching on it | e.g. 0x6005370e (reached from `OlyTaStCpu`) | [code]; purpose [inferred] |
| current task id | 0x600317b4 | [code] |
| interrupt vectors | written to 0x8000-0x801c at boot, handlers 0x60030020-0x60030080 | [code] (see [boot](boot.md#2-the-first-instructions)) |
| burst frame completion runs in an interrupt | StlUhs completion | [camera] |
| frame-entry and record event posts | StlUhs completion, frames 2 and later | [code] |

*The interrupt check, the current task id and the interrupt vectors.*

Sources: [useful routines](../hardware/mn103-cpu.md), [interrupt entry](../hardware/interrupts-timers-dma.md#cpu-side-vectors-groups-and-entry),
[shooting sequencer](../firmware/shooting-sequencer.md#how-the-stluhs-burst-streams-frames),
[patching techniques](../firmware/patching-techniques.md).
</details>

## 6. Rhapsody OXF

[Rhapsody](rhapsody-and-oxf.md) generates much of the application C++ from state diagrams. Its runtime, the Object
eXecution Framework (OXF), uses a μITRON adapter for threads, queues and timers.

In the OXF framework design, an active object pairs a queue with a task. That task takes events off the queue and
dispatches them to the reactive objects it owns. Each reactive object holds its current state and handles one event at a
time. For example, the live-view component `CapThr_ThroughImage` has a generated statechart and separate handler tables for triggers such
as Start and Pause. The compiled active object's layout and its connection to a specific queue and task remain open.

The hand-written shooting sequencer also dispatches by state. When the generated capture component
`CapTak_Take` requests a shot, the C recording interface posts to the sequencer's queue. The queue is tied to the
event flag the sequencer is waiting on, so [the message wakes
it](../firmware/cpp-shooting-layer.md#how-a-take-picture-reaches-the-c-sequencer). It handles the request later on its
own task.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| OXF OS adapter | string `base_framework/include/rhapsody/oxf/itronos.h` | [code] |
| counter in each reactive object | overflow and underflow messages | [code] |
| live-view state machine | `CapThr_ThroughImage`, state word 0x61e9cd1c, handler tables 0x60b30808-0x60b30f38 | [code] |

*The OXF adapter and the live-view state machine.*

Sources: [OS and framework](../firmware/os-and-framework.md#the-framework-rhapsody-oxf),
[Rhapsody and OXF](rhapsody-and-oxf.md),
[C++ shooting layer](../firmware/cpp-shooting-layer.md#how-a-take-picture-reaches-the-c-sequencer).
</details>

## 7. Kernels per core

CPU0, CPU1 and CPU2 each run a μITRON kernel with their own tasks and objects. An id holds its core in the top bits and
the object's index below them (id = core × 4096 + index), so task 4120 is task 24 on CPU1. Each core uses its core
number to find its kernel data through a shared pointer table.

During start-up CPU0 starts task 24 on CPU1 and task 21 on CPU2. The other cores have static tables
of 73 and 29 tasks respectively. Their task groups include CPU1's image-engine workers and CPU2's movie recorder.
When a task uses `OlyEvStCpu` to set a flag owned by another core, that core's CPUCONN task runs the
operation and returns the result. [Core communication](cores.md) explains that handoff.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| core number | (0x8050) | [code] |
| per-core kernel object | 0x8ff00004 + 4 × core | [code] |
| shared block (lock word, UART state) | 0x8ff00000-0x8ff000bc | [code] |
| cross-core task starts in stage 1 | ids 4120, 8213 (0x60045894, 0x600458af) | [code] |

*The core number, the per-core kernel data and the cross-core task starts.*

Sources: [OS and framework](../firmware/os-and-framework.md#kernel-objects-and-the-static-task-table),
[CPU1 and CPU2](../hardware/cpu1-cpu2.md#how-they-talk-to-cpu0).
</details>

## 8. Live inspection

The system shell exposes kernel state. Its `ps` command writes the task list and task states directly to the
serial port, and `od` inspects kernel objects. The separate user shell carries camera commands, including a
sequencer trace, and can run over Wi-Fi. Forwarding commands from that Wi-Fi session to the system shell remains
unverified.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| system shell S_SHELL, command dispatcher | 0x600570bd, 0x60055d99 | [code] |
| `ps` and the task-id list it walks | 0x6005991e, 0x60038b5c | [code] |
| task query | 0x60034bab | [code] |
| user shell Tsk_USHL, 58-command table | 0x6019c924, 0x601fbe38 | [code] |
| user shell over Wi-Fi | camera connection and sequencer trace | [camera] (2026-11-12) |

*The two shells and their commands.*

Sources: [debug consoles](../firmware/os-and-framework.md#debug-consoles), [Wi-Fi debug shell](../features/wifi-debug-shell.md).
</details>

## Patching notes

An interrupt-context completion routine needs calls that return without blocking. A hook running there also
needs to know which core owns the kernel object it touches. Task hooks share the task's stack. Work done in a
priority-25 sequencer handler can delay ready tasks at priority 55 on CPU0.

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P5, TG-7 and E-M1 II. [All cameras](../bodies/cameras.md).*

| step | E-M5 III 1.7 | OM-5 1.2 | E-M1 III 1.6 | OM-5 II 1.1 | OM-1 1.9 | PEN-F 3.1 |
|---|---|---|---|---|---|---|
| μITRON 4.0 error legend and `od` object list (3 CPUs) | yes | **confirmed** | **confirmed** | **confirmed** | **confirmed** | **confirmed** |
| `Oly*Cpu` API names | yes | **confirmed** | **confirmed** | **confirmed** | **confirmed** | **confirmed** |
| 28-byte task records, first entry field | 0x60038b68 | pattern at 0x60038b68 | pattern at 0x60038b68 | pattern at 0x60038b68 | pattern at block0 offset 0x180b0 | pattern at 0x600396d0 |
| S_SHELL and Tsk_USHL shells | yes (Wi-Fi shell used on camera) | **confirmed** (strings) | **confirmed** (strings) | **confirmed** (strings) | **confirmed** (strings) | **confirmed** (strings) |
| OXF runtime names (`omreactive.cpp`) | found in strings | not found | not found | not found | found in strings | found in strings |
| sequencer task waits on an event flag | yes | not checked | not checked | not checked | not checked | not checked |
| task id N = record N | yes | not checked | not checked | not checked | not checked | not checked |

*Firmware desk checks by camera. String-only matches are marked in the table.*

"Not found" means the string search found nothing. The framework may still be there under other strings.
[OS and framework](../firmware/os-and-framework.md#kernel-objects-and-the-static-task-table).

## History

- 2026-12-30: The table of other cameras compared the E-M5 III's table base with the first entry field on the others.
- 2026-12-30: We took the counter messages for a limit on a pool of objects. The code checks a count inside each object.

## Further reading

- [OS and framework](../firmware/os-and-framework.md), the reference notes on the kernel, the task table and the
  shells.
- [Core communication](cores.md), the guide to how the cores and the ARM talk.
- [Rhapsody and OXF](rhapsody-and-oxf.md), the background on the generated code.
- [Patching techniques](../firmware/patching-techniques.md), the technical reference for hooks.
