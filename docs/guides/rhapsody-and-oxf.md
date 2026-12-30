# Rhapsody and OXF

<!-- house style -->

If you wanted to find out how the E-M5 III takes a picture, `CapTak_Take::takePicture` would seem a fairly
reasonable place to start.

It is, too, provided you're prepared to leave it again fairly soon. By the time you get to the C recording
interface, what you've got is a request for a picture. To see what happens to it you have to pick up the trail
at the other end of a queue, in the shooting sequencer's task.

There's quite a lot of this in the camera. One useful thing about the way Olympus wrote the application is that
once you know where to look in one class, you've a fair idea where to look in the next few hundred.

## Key points

- Much of the camera's application code looks like C++ generated from UML diagrams in IBM Rhapsody.
- The generated code runs on a small runtime library, the Object eXecution Framework (OXF), which here sits on the
  camera's μITRON kernel.
- The lower layers, such as the shooting sequencer, recording and the SD driver, appear to be hand-written C.
- In generated code the behaviour lives in event handlers and state-entry methods, and work moves through event queues.

About 144 classes appear to have statecharts of their own. Then there are all those `Notify…Observer` names.
If you're reading the code in the hope of finding out how something works, you can spend a surprising amount
of time looking at classes whose entire contribution is to pass the news on.

## Rhapsody

Rhapsody lets engineers draw how a system should behave and then generates the code from the drawing. It is a
model-driven development tool for embedded and real-time software, and the model is written in UML or SysML. Class
diagrams give the structure. The behaviour comes from **statecharts**, which are hierarchical state machines with events,
guards and actions. From those, Rhapsody can generate C, C++, Java or Ada.

[I-Logix introduced Rhapsody in 1997](https://www.edn.com/i-logix-introduces-rhapsody-object-oriented-analysis-design-and-implementation-tool/).
[Telelogic bought I-Logix in 2006](https://www.diva-portal.org/smash/get/diva2%3A18477/FULLTEXT01.pdf)
and [IBM bought Telelogic in 2008](https://www.ibm.com/annualreport/assets/past-reports/2008-ibm-annual-report.pdf).
You'll now find it under the name IBM Engineering Rhapsody.

## OXF

Suppose the diagram says to wait 500 ms in a particular state. Who keeps the time? And how does the object
get to hear that its half second is up?

That's where **OXF** comes in. It can arrange for a timeout to arrive as an event, much as any other message
would. A few names turn up often enough to be worth knowing.

- **Reactive objects** (`OMReactive`) can have a statechart. Each one has a current state and handles one
  event at a time, finishing it before starting the next (run to completion).
- **Active objects** or threads (`OMThread`) are an event queue plus a task. The task takes events off the queue and
  dispatches them to the reactive objects it owns.
- **Events and timeouts** (`OMEvent`, `OMTimeout`) are small objects posted to a queue. A timeout is an event the
  framework posts after a delay.
- **Containers** (`OMList`, `OMUList`, ...) are simple lists and maps that generated code uses for associations.
- **An OS adapter** is one layer that maps threads, queues, semaphores and timers onto the real operating system.
  Porting OXF to a new RTOS means writing this layer.

## In the E-M5 III

We don't have to guess which library Olympus used. In the E-M5 III 1.7 main program we can read the full path
to the adapter header, `base_framework/include/rhapsody/oxf/itronos.h`.
That's how we place OXF on top of μITRON. The strings also name `omreactive.cpp` and `omthread.cpp`.

We can see the framework calls and the layout of the statecharts. We still haven't matched a compiled active
object to its particular queue and task ([Operating system](operating-system.md#6-rhapsody-oxf)).

- The messages "too many active" and "underflow" sound as though we might have run out of objects. Follow
  the two routines that print them and you'll find both are checking a counter in a single reactive object.
  One catches an attempt to count past 65,535, the other an attempt to count below zero.
- We get the odd state name for free. The playback code has `draw_folder_frames_entdef` in a log string,
  an example of a `<state>_entdef` entry method. Most names have to be worked out.
- The capture classes include `CapTak_Take` and `CapThr_ThroughImage`. Many of the `Cmp*` components follow
  the same pattern. Live view (`CapThr_ThroughImage`) is a singleton with a generated statechart **and** a
  separate state word with tables of {state, handler} pairs.
- There are about 300 `*Observer` names for notifications such as "take complete" and "AF locked".
  Most of these little classes seem to have just one function. The one we followed,
  `CapTak_NotifyTakeComplateObserver`, posts an event to the object it reports to.
- Can we get the drawings back? We've managed to reconstruct a chart from its states, events and timeouts.
  [Rhapsody statecharts](../firmware/rhapsody-statecharts.md) shows how far we got.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| OXF headers and OS adapter | `base_framework/include/rhapsody/oxf/itronos.h` | [code] |
| runtime sources | `omreactive.cpp`, `omthread.cpp`, named in strings | [code] |
| per-object counter messages | "too many active", "underflow" | [code] |
| `<state>_entdef` naming | e.g. `draw_folder_frames_entdef` | [code] |
| live-view singleton, state word and handler tables | `CapThr_ThroughImage` | [code] |
| about 300 `*Observer` names | e.g. `CapTak_NotifyTakeComplateObserver` | [code] |
| about 144 statecharts | classes overriding `rootState_processEvent` | [code] |

*Evidence for the OXF findings above.*

Sources: [OS and framework](../firmware/os-and-framework.md#the-framework-rhapsody-oxf),
[Rhapsody statecharts](../firmware/rhapsody-statecharts.md).
</details>

## Code outside Rhapsody

The lower layers look rather different. Here we find the shooting sequencer
(`takepic.c` and its stock 34-state table), recording (`rec_*.c`), file numbering (`dcf*.c`), the SD driver, and the
image-engine drivers.

The usual picture is that generated C++ decides what the camera should do now, and calls hand-written C to take this
exposure or write this file. We infer that split from module names and code style.

## Reading the code

Take live view. You could start at the constructor of `CapThr_ThroughImage` and work your way through the
class. If all you want to know is what happens when live view pauses, it's quicker to look for the state word
and the table of handlers. Which state are we in? Which handler gets the event in that state? If it changes
state, have a look at the exit and entry actions as well.

Sometimes the table is a switch. Either way, that gets you past most of the constructors, `getInstance`
singletons, factories and observers.

And the photograph? Follow `CapTak_Take::takePicture` as far as `api_rec.c`. On the take-picture route the
C interface sends message type 11 to queue ID `0x60`. The sequencer treats it as event 11.
It's a C message, separate from the events OXF delivers. That's where a call graph stops being much help. The next bit
to read is the shooting sequencer's handler for event 11 in the state it's in when it takes the message off
the queue. The sequencer has a state table of its own, even though this part is written in C.

The [C++ shooting layer](../firmware/cpp-shooting-layer.md) has the class tree and follows that request.

## Further reading

- [OS and framework](../firmware/os-and-framework.md#the-framework-rhapsody-oxf), the reference notes on OXF in this
  firmware.
- [Operating system](operating-system.md), the guide to the μITRON kernel that OXF runs on.
- [C++ shooting layer](../firmware/cpp-shooting-layer.md), the generated classes that take a picture.
- [Rhapsody statecharts](../firmware/rhapsody-statecharts.md), how the state machines are read back as diagrams.

## History

- 2026-12-29: we took two counter checks inside a reactive object for evidence of a fixed pool of objects.
