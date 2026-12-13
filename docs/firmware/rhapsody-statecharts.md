# Rhapsody statecharts

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-13.*

Much of the camera's shooting and control logic was drawn as statecharts in IBM Rhapsody and turned into C++ by its code
generator. Their structure survives in the firmware well enough to draw them as diagrams again. The compiled code keeps
the shape of Rhapsody's flat statechart output almost unchanged, so states, events, transitions, guards, timeouts and
sent events can be read back mechanically. The names are gone, though. The build has no Rhapsody animation, so states
come out as numbers and events as ids, and names have to be worked out from the class, the source files and what the
camera does.[^fw1][^inf1]

[Rhapsody and OXF](../guides/rhapsody-and-oxf.md) introduces the framework. Everything here was read from the
E-M5 III 1.7 firmware. One chart was recovered by a script and checked by hand. Nothing was tried on a camera.

## Summary

- Rhapsody's runtime framework, OXF, shows in the code, not only in strings. The OXF timeout event id -2,
  `getCurrentEvent`, `isTypeOf(id)`, `scheduleTimeout(delay, NULL)` and the termination flag are all present, and
  generated code calls them in the expected pattern.[^fw1]
- There are about 144 statecharts. 225 classes descend from `OMReactive`. 144 of them override slot 33 of the vtable,
  the `rootState_processEvent` slot, and 71 keep the base method because they have no chart of their own. Eleven
  sequence part classes share one slot-33 method, a table of event and state handlers rather than a chart. These groups
  don't yet reconcile with the 225, so the chart count is approximate.[^fw1]
- A small script rebuilt the `CmpCst_Gps` statechart from our decompiled C. The same four-state template turns up again
  in `CmpShc_ZoomRequest`.[^fw1]
- A Ghidra script is the realistic route for the rest. It would key on the OXF framework calls and could emit Mermaid,
  Graphviz, PlantUML or SCXML.[^inf1]

| item | value |
|---|---|
| verdict | feasible for structure (states, events, transitions, guards, timeouts, actions as calls). Names need inference. |
| statecharts | about 144 flat charts, plus the sequence-part handler tables |
| state-entry functions | 395 in our decompiled C, in 102 source files |
| event classes | 171 with an id in their constructor (596 vtables have the `OMEvent` vtable as parent) |
| timeouts | 38 handlers test `isTypeOf(-2)`, and `scheduleTimeout` has 141 call sites |

*What the E-M5 III 1.7 firmware holds for statechart recovery.[^fw1]*

## The generated code

In its default flat style, Rhapsody's C++ generator writes one `rootState_processEvent` with a switch on the active
state, an `IS_EVENT_TYPE_OF(id)` test for each transition, and one `<state>_entDef` per state that stores the state
number and runs the entry action. The firmware matches that line for line.[^fw1]

- **Current event.** A small getter returns the event at `this+0x68`. This is `getCurrentEvent`. Generated code
  calls it twice per test, which is why it has about 12,900 references.
- **Event test.** The pattern `if (getCurrentEvent != 0 && getCurrentEvent->isTypeOf(id))` is Rhapsody's
  `IS_EVENT_TYPE_OF`. `isTypeOf` is the virtual call at vtable offset +8 of the event.
- **State word.** Each class keeps two words, `rootState_subState` and `rootState_active`, written together by the
  state-entry functions. A shared state setter in `Com_TransitionBase.cpp` follows each store.
- **Entry.** Vtable slot 32 is `rootState_entDef`, the default transition, and slot 33 is `rootState_processEvent`.
- **Events.** An event object comes from the OXF allocator `allocEvent(size, line, "<file>.cpp")`, then its
  constructor. The base constructor stores the `OMEvent` vtable, the id as a short at +4 and the destination at +0x18.
  The derived constructor then replaces the vtable and id.
- **Sending.** The event goes out through vtable slot +4 of the target, with a small temporary object that looks like
  OXF's event-generation parameters.[^inf1] Sending to `this` goes through a helper that prints
  `*****Q OVER?!*****` when the queue is full.
- **Timeouts.** `scheduleTimeout` is called as `(delay, this, NULL)`. The NULL state name fits a build without
  animation. The handler tests `isTypeOf(-2)` and compares the current event with the saved timeout handle, as
  Rhapsody's generated timeout transitions do. `CapBea_BeautyEdit` is a clear example, with the guard
  `getSetting(0x13) != 0xff`.
- **Hierarchy.** A state handler that doesn't consume the event falls through to its parent's handler, so nested
  states can be rebuilt.
- **Termination.** One function sets bit `0x10000` in the status word at +4 of the reactive object. It sits where
  Rhapsody's termination connector would be.[^inf1]
- **Trace.** The state setter logs `"hls %d %d %d %d %d"` when the trace level is at or above `this+0x84`. A card mod
  that lowers that threshold could log every transition on the camera and check the diagrams against real
  behaviour.[^inf1]

## Shared events

Many `CmpSts` and `CmpCst` machines test the events `0x19a`, `0x19b`, `0x19d`, `0x19f`, `0x1a6` and `0x1a7`. They are
Olympus Com-level events, not the OXF timeout. The constructors of `0x19a` and `0x19d` sit next to
`StateTransitionFactory.cpp`.[^fw1] In `CmpCst_Gps`, entering state 2 posts `0x19a` to itself, so `0x19a` reads as
"step done" and `0x19b` as "failed".[^inf1]

## Example: CmpCst_Gps

The script rebuilt this chart from the decompiled C, and it was checked by hand against the C.[^fw1]

```mermaid
stateDiagram-v2
    [*] --> S3
    S3 --> S2 : ev 0x19f
    S3 --> [*] : ev 0x1a7
    S2 : entry / post 0x19a to self
    S2 --> S3 : ev 0x19b / send 0x17 to owner
    S2 --> S4 : ev 0x19a / send 0x1b to owner
    S4 --> S1 : ev 0x1a6
    S1 --> S3 : ev 0x19d / send 0x19 to owner
```

*The `CmpCst_Gps` statechart. State numbers are the firmware's own, and event ids are hexadecimal.[^fw1]*

A likely reading is idle (3), starting (2), on (4) and stopping (1), with "failed" going back to idle and `0x1a7`
ending the machine.[^inf1] The owner is the object at +0xa8, and the classes of the events sent to it live in
`app_check.cpp`. `CmpShc_ZoomRequest` uses the same template, the same events and the same state numbers.[^fw1]

## Recovering the rest

The other charts can be done the same way, by a script that works on Ghidra's p-code.

1. Name the OXF framework functions in the symbol table.
2. For each candidate class, about 144 of them, take slots 32 and 33 from its vtable.
3. Walk slot 33 in Ghidra p-code. Collect the state compares, the `isTypeOf` constants, the calls between one test and
   the next (state-entry setter for the target, event constructor for a send, `scheduleTimeout`, terminate) and the
   guard conditions. Follow the parent fall-through for hierarchy.
4. Name each event from its constructor's vtable and source file, and from the code that sends it.
5. Write JSON per class, then Mermaid or SCXML, with one index page.
6. Check a few charts on the camera with the state-setter trace.

The text-based script handles one class fully. It fails on handlers behind vtable slots and on hand-repaired C, so
step 3 should work on p-code rather than on decompiled C.[^inf1] The shooting sequencer is plain C, not Rhapsody, so
it needs a different approach ([shooting sequencer](shooting-sequencer.md)).

## Other state machines

Not every state machine in the firmware is a Rhapsody chart.

- **GUI screens.** The GUI layer has a second, separate state framework, with names such as
  `SsMenuMain_StRawSpotColor` and `SsPlayIndex_StHoldDisplay`. Its debug strings keep about 121 state names and event
  names such as `EvtKeyRightOn` and `EvtStChgJogDial`, so those diagrams could carry real names.[^fw1]
- **Shooting sequencer.** A hand-written C state table with 34 states.[^fw1]

## Prior work

We looked for tools that already do this before writing our own script.

- **Rhapsody itself.** Its reverse-engineering feature imports C and C++ as classes and files. We found nothing showing
  it can rebuild statecharts from code it didn't annotate, and the firmware has no annotations.[^web1]
- **Pattern-based state-machine mining.** A 2020 study matched a switch-case state machine pattern on normalised syntax
  trees and fully extracted 74 of 100 state machines from 147,000 lines of automotive C. Generated code is an easier
  case, because it has a single pattern.[^web1]
- **SCCharts model extraction (Kiel).** Turns legacy C into SCCharts models, with the KIELER and ELK layout tools for
  large diagrams.[^web1]
- **Ta'veren (NDSS 2026).** Recovers state machines from PLC binaries with angr and symbolic execution. That is more
  than this case needs, because the state variable and dispatcher are already known.[^web1]

## Address reference

| what | E-M5 III 1.7 |
|---|---|
| `OMReactive` vtable | `0x60bbeb48` |
| `OMReactive` base `rootState_entDef`, `rootState_processEvent` | `0x60a96348`, `0x60a96365` |
| sequence-part shared slot-33 method | `0x60a79a45` |
| `getCurrentEvent` | `0x60a9662a` |
| state setter (`Com_TransitionBase.cpp`) | `0x60a79960` |
| `OMEvent` base constructor, vtable | `0x60a942d6`, `0x60bbe3fc` |
| send temporary, build and tear-down (vtable `0x60bbe514`) | `0x60a946a4`, `0x60a946b5` |
| send to self, queue | `0x60a79526`, `0x60a95f91` |
| `scheduleTimeout` | `0x60a9645b` |
| termination flag setter | `0x60a95e1d` |
| `CapBea_BeautyEdit` timeout handler (handle at +0x3c4) | `0x608e96b0` |
| event `0x19a` constructor (vtable `0x60bb8430`), `0x19d` constructor | `0x60a7b8e3`, `0x60a7b927` |
| event `0x19f`, `0x1a6`, `0x1a7` constructors | `0x607c5e66`, `0x607c5f5e`, `0x607c5f86` |
| `CmpCst_Gps` vtable, `rootState_processEvent`, `rootState_entDef` (class id `0x5007`, state words +0xb0/+0xb4) | `0x60b8e694`, `0x609c8aaa`, `0x609c8a94` |
| `CmpShc_ZoomRequest` dispatcher | `0x60967a21` |

*Addresses in the E-M5 III 1.7 main program.[^fw1]*

## Sources and dates

[^fw1]: Read in the E-M5 III 1.7 main program and our decompiled C, 2026-12-07.
[^inf1]: Inferred from the code pattern, 2026-12-07. Not checked on a camera.
[^web1]: Rhapsody documentation and published papers, read 2026-12-07: scitepress.org/Papers/2020/97698 (pattern-based
  mining), journal.ub.tu-berlin.de/eceasst/article/view/1044 (SCCharts extraction),
  adamdoupe.com/publications/taveren-ndss2026.md (Ta'veren).

## History

- 2026-12-07: events `0x19a` and `0x19b` were first read as a timeout and an init error. They are Com-level events,
  most likely "step done" and "failed".
