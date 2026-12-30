# Frame pools and memory

<!-- house style -->

*New to these guides? Read [Before you start](before-you-start.md) and [MN103 primer](mn103-primer.md) first.*

When you take a full-size photo on the E-M5 III running firmware 1.7, the raw frame lands in a slot
in the main still pool. The slot is room for one raw frame. Its id tells the firmware which pool to ask for
the frame's address and which slot to release after the frame's users are done.

## Key points

- The CPU has cached and uncached views of the lower part of RAM, and the buffer map and DRAM setup suggest a camera
  in the 1 GB class.
- The small-object heap hands out fixed-size blocks for requests up to 16 KiB, while frame pools provide large buffers.
- Pools overlap. A pool tracks only its own slots, so a slot that is free in one pool can still be in use through
  another. Which pools are in use together is still open.
- The main still pool splits its slots across two blocks, so the firmware asks the pool object for an address.

## 1. The address space

The MN103 cores see one 32-bit address space. These are the parts that matter.

| range | what |
|---|---|
| 0x40000000, 128 MiB | flash driver addresses for firmware and settings |
| 0x60000000 upwards | RAM, **cached** view of the low region, used for the program and core data |
| 0xa0000000-0xdfffffff | RAM, **uncached** window used for image buffers and shared tables |
| 0x8xxxxxxx / 0x9xxxxxxx | hardware registers and small shared areas (locks, doorbells) |

*The main parts of the address space.*

In the low RAM region, an address starting with `0x6` and the corresponding one starting with `0xa` name the same bytes.
A cached CPU read can use a copy held by the core. An uncached read goes to memory. The distinction matters when a core
shares data with another core or with hardware that reads and writes RAM directly. A cached copy can be stale if another
actor has updated the bytes in RAM. So the firmware usually reads data that only the CPU touches through the cached
view, and reaches buffers that hardware also uses through the uncached view.

The image buffer map and the boot area's DDR3 controller setup both fit roughly 1 GB of RAM. Nobody has read the RAM
chips. One limit of the CPU's view is known from a test. A CPU read at the start of the main still pool's second block
reset the camera, while the image engine used that block without trouble. The tested Live ND path leaves that block to
the image engine. Why the CPU read fails is still open.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| cached / uncached views of the same RAM | 0x6xxxxxxx / 0xaxxxxxxx | [camera] |
| image buffer span | 0xa3f25540-0xdf02e000 | [code] |
| 1 GB of RAM | buffer map and DDR3 controller setup | [inferred] |
| CPU read at 0xc4000000 resets the camera | E-M5 III using test firmware based on stock 1.7 | [camera] 2026-10-30 |
| RAM regions in detail | [memory map](../hardware/memory-map.md#ram-regions-worth-knowing-e-m5-iii) | [code] |

*The address space in the firmware.*

Sources: [memory map](../hardware/memory-map.md), [DRAM setup](../hardware/memory-and-storage.md#dram-controller-emc), [gotchas](../reference/gotchas.md), [MN103 CPU: address aliases](../hardware/mn103-cpu.md#address-aliases-cached-and-uncached).
</details>

## 2. Three kinds of memory

A task that needs a short message and a capture sequencer that needs a raw frame use different parts of RAM.

| kind | for | how big |
|---|---|---|
| static | the program's own variables, objects created at start-up | fixed when the firmware was built |
| the heap | small objects made while running: messages, records, file buffers | requests up to 16 KiB, about 786 kB of blocks |
| frame pools | image data: raw frames, developed images, display layers | sizes vary by pool, about 32.8 MB per main still slot |

*The three kinds of memory and what each is for.*

The small-object heap is too small for a raw frame. The camera sets aside large areas in advance, including the memory
described by the frame pools.

## 3. The heap

The heap is a supply of fixed-size blocks. The allocator picks one of three classes based on the requested size.

| class | for requests up to | blocks |
|---|---|---|
| small | 128 bytes | 178 |
| middle | 2 KiB | 21 |
| large | 16 KiB | 43 |

*The heap's three block classes.*

Asking for 200 bytes takes a block from the 2 KiB request class. The physical block is larger because it includes
a header. A request over 16 KiB fails. When a caller frees a block, the allocator uses its address to find the class
it came from.

All three cores share this heap. During allocation the caller masks local interrupts and takes a [cross-core
lock](cores.md#3-lock-bits) to protect the shared allocation state. A fourth class of small blocks sits outside the
general allocator. Who uses it, and how full the heap gets in normal use, are still open.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| malloc / free | 0x600232c5 / 0x600232f7 | [code] |
| class choice, lock, interrupts | 0x600235a4, lock 10 | [code] |
| class tables | bases 0x60027044, counts 0x60027054, block sizes 0x60027084 (0xc0, 0x840 and 0x4040 bytes including headers) | [code] |
| areas | small 0xa1ab0fc0, middle 0xa1e80800, large 0xa1cbb540 (all uncached) | [code] |
| a fourth class of 100 small blocks at 0xa26c9500 | outside the general allocator | [code], use open |
| how full it gets in use | not measured | open |

*The heap in the firmware.*

Sources: [memory map: the small-object heap](../hardware/memory-map.md#the-small-object-heap-scheap).
</details>

## 4. Frame pools

A **pool** groups equal-sized buffers, or slots, for a kind of image such as a raw still, a live-view frame or a display
layer. Follow one buffer through its life.

The caller asks for a slot with a key, the pool's class number times 256 (class in the high byte). The class number
selects the pool from a dispatch table. A bare class number as the key has 0 in the high byte, so it quietly asks the
main still pool (class 0) instead. The pool marks a slot taken and returns an id, the key plus the one-based slot index,
so id `0x0701` is slot 1 of class `0x07`. The caller then hands that id back to the pool interface, which asks the pool
object for the buffer's address. For consecutive slots the address is base + (index − 1) × slot size. The main still
pool has a gap and uses its own method (section 6).

The caller can use the address for as long as it holds a reference to the slot. When a second user needs the same frame,
a second reference is added. Each user releases its own reference when done, and the slot becomes available again after
the last release. A reference reserves the slot only within its own pool (section 5).

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| key and returned id | key = class << 8, id = (class << 8) OR index | [camera] |
| address for ordinary consecutive slots | base + (index − 1) × slot size | [code] |
| pool table | 0x6053e158, 87 entries (8 bytes per class) | [camera] |
| take / release / add a reference | 0x603f70f5 / 0x603f71fe / 0x603f7350 | [camera] |
| address of an id | 0x603f73e2 | [camera] |
| geometry query | 0x603f77c4 (pool method at vtable +32) | [camera] |
| pool object | +8 base, +12 slot size, +20 free count, +24 count, +64 bitmap | [camera] |

*The pool interface in the firmware.*

Sources: [memory map: frame pools](../hardware/memory-map.md#frame-pools).
</details>

## 5. Shared pool memory

At boot, constructors build 64 pool objects. The separate dispatch table has 87 class entries, including unused
ones. Adding the configured slot sizes across the objects gives about 4.4 GB because much of the same RAM appears
in several layouts. A slot id and its reference count track ownership within its pool. They do not establish that
the same bytes are free in an overlapping pool.

The pools are best read as alternative layouts of the same memory. Still capture, movie recording and special modes can
each use their own set. The constructor list gives each pool's location, slot size and slot count. Which overlapping
pools are in use at the same time is still open.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| pool constructors | run at every boot from the init array 0x6056bca8 (first entry 0x603f657f) | [code] |
| full pool list, E-M5 III and OM-5 | read from the constructor calls; summary on the [memory map](../hardware/memory-map.md#image-buffer-pool-map) | [code] |
| 64 constructed pools, ~4.4 GB of configured slots | same list | [code] |
| which pools are live in which mode | not traced | open |

*Pool construction in the firmware.*

Sources: [memory map: pool map](../hardware/memory-map.md#image-buffer-pool-map).
</details>

## 6. The main still pool

The main still pool is class 0. It has 20 slots of about 32.8 MB each, enough for one raw still per slot. A burst
or a multi-frame feature can hold several slots at once.

Slots 1 to 8 sit in one block and slots 9 to 20 sit in another. The pool's address method accounts for the gap
between blocks. In an early Live ND test, calculating the address as if the blocks were consecutive wrote about
32 MB outside a frame slot.
So code holding a main-pool id asks the pool for the address instead of computing base + n × size.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| main pool | class 0, 20 × 0x1f47600 bytes; own address method 0x603f9cb7 | [camera] |
| two blocks | slots 1-8 from 0xb0000000, 9-20 from 0xc4000000 (last ends 0xdb758800) | [camera] |
| linear address calculation wrote outside a slot | early Live ND test | [camera] 2026-10-30 |

*The main still pool in the firmware.*

Sources: [taking a photo](taking-a-photo.md), [gotchas](../reference/gotchas.md), [memory map: frame pools](../hardware/memory-map.md#frame-pools).
</details>

## 7. Other pools

Other pools hold frames for live view, display and processing.

| pool | what | known from |
|---|---|---|
| live-view raw | 4 slots of about 16.7 MB each. Normal live view alternates the first two ([Live view](live-view.md)) | camera |
| second live-view-sized pool | 4 slots overlapping the start of the main pool's second block. Its user is unknown | code |
| display and on-screen layers | full-HD display buffers and pools for on-screen display (OSD) layers | code |
| face detection | 11 VGA images | code |
| Tripod High Res | 8 frames | code |
| descriptors, metadata | small per-shot records | camera |

*Pools that come up often, and how each is known.*

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| live-view raw | 0x0700: 4 × 0xfe4c00 at 0xaa91d340 | [camera] |
| second pool | 0x3900: 4 × 0xfe4c00 at 0xc4000000 | [code] |
| display / OSD | 0x0a00, 0x0e00, 0x0f00 / 0x0b00, 0x0c00, 0x0d00 | [code] |
| face detection | 0x2c00, 11 × 640×480 in 4:2:0 format at 0xddf7b000 | [code] |
| Tripod High Res | 0x4f00 | [code] |
| descriptors / metadata | descriptor class 0x15 at 0xaeb333c0 (64) / metadata at 0xae95d740 (20) | [camera] |

*Other pools in the firmware.*

Sources: [memory map: frame pools](../hardware/memory-map.md#frame-pools), [display](../hardware/display.md).
</details>

## 8. Free space

The boot code copies the first part of the program into RAM before it starts the operating system. Loader tasks
bring in the remaining sections while the camera starts. A section becomes usable when start-up marks it ready.

There is spare room between some sections. Code stored there depends on the same readiness checks as the section
that contains it. Early guards can run from memory already available and let the call go through only once the
target section is ready. The memory map records which features occupy these regions so they can coexist.

<details><summary>Where in the firmware</summary>

| what | where | known from |
|---|---|---|
| always-ready tail | 0x600d009a-0x600d0800 | [code], in use [camera] |
| section boundaries | loader switch 0x60045dc5 | [code] 2026-11-18 |
| regions per feature, measured use | [memory map: spare space](../hardware/memory-map.md#spare-space-for-our-code) | [camera] / [code] |

*Free space in the firmware.*

Sources: [memory map](../hardware/memory-map.md#spare-space-for-our-code), [boot and sections](../firmware/boot-and-sections.md).
</details>

## Our features

Live ND on the E-M5 III borrows main-pool slots both for frames held during capture and for the preview's
window of recent frames. The image engine reads the held capture frames for the merge, after which the
capture code releases its references. The preview also releases its borrowed slots when finished with them.
The OM-5 has a dedicated preview ring that is constructed at boot and used while the preview runs.

The E-M5 III's table and the OM-5's table accept different class ranges. So the E-M5 III port borrows the native main
pool through that pool's own lookup methods. A camera census during a tripod High Res Shot found only that shot's own
frames in the space proposed for handheld High Res. Pool occupancy across a full handheld capture is still open.

Sources: [Live ND](../features/live-nd.md), [memory map](../hardware/memory-map.md#image-buffer-pool-map), [Handheld High Res](../features/hhhr.md#camera-results).

## Other cameras

*Also on the OM-5, OM-5 II, E-M1 III, E-M1X, E-PL7, E-P5 and 6 other cameras. [All cameras](../bodies/cameras.md).*

| memory detail | E-M5 III 1.7 | OM-5 1.2 | E-M1 III 1.6 | OM-5 II 1.1 | OM-1 1.9 | PEN-F 3.1 |
|---|---|---|---|---|---|---|
| inferred RAM class | 1 GB | 1 GB, laid out differently | 2 GB | 1 GB | 2 GB | not checked |
| heap (`scheap`, three classes) | yes | same block-size table | same block-size table | same block-size table | block-size table not found | block-size table not found |
| pool table and pool API | yes, 87 entries | 113 entries | not checked | not checked | not checked | not checked |
| pools built by constructors at boot | 64 pools | 87 pools | not checked | not checked | not checked | not checked |
| main still pool | 20 slots, two blocks | **different**: 18 slots, plus a 19-slot Live ND layout | not checked | not checked | **different**: larger, 0xb8000000-0xff124000 | not checked |
| dedicated Live ND preview pools | none | **different**: 248-slot ring | not checked | not checked | not checked | not checked |

*Memory layouts mapped in each body’s firmware.*

Sources: [memory map](../hardware/memory-map.md).

## Further reading

- [Memory map](../hardware/memory-map.md) has the reference notes behind every section.
- [MN103 CPU](../hardware/mn103-cpu.md#address-aliases-cached-and-uncached) explains the cached and uncached views.
- [Live ND](../features/live-nd.md) shows the main pool in use.
- [Boot and sections](../firmware/boot-and-sections.md) explains when each section becomes ready.

