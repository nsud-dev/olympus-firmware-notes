# Oly Firmware Notes and Mods

> **📖 The best way to read these notes is the website: [nsud-dev.github.io/olympus-firmware-notes](https://nsud-dev.github.io/olympus-firmware-notes/).**
> It has search, a sidebar, the diagrams and the footnotes. This repository holds the same pages as Markdown.

These notes describe how the firmware and hardware of Olympus and OM System cameras work. They come from a love of these
cameras. The more I learn about them, the more the engineering behind them surprises and impresses me. The hardware and
software are both remarkable pieces of engineering, and the people behind them deserve more praise than I can give.
Thank you for what must have been decades of careful, hard work. Exploring it has given me a real sense of wonder and
discovery.

It started with my E-M5 Mark III. It shares a lot of hardware with newer bodies like the OM-5 and E-M1 III, but it never
got some of their features, and I wanted to understand how the camera works and whether some of those features could
run on it. It turns out most of the cameras from the last ten years share one firmware design. So the E-M5 III is still
my main research body, but I've checked the notes against 24 other cameras in the family, six of them by hand. The
[Cameras](https://nsud-dev.github.io/olympus-firmware-notes/bodies/cameras.html) page shows how far each topic
holds, and [Pages by camera](https://nsud-dev.github.io/olympus-firmware-notes/bodies/by-camera.html) lists
everything for one body.

Along the way the research has produced working mods too, such as a Mods menu loaded from the SD card, neural network
subject detection, a red night view and Doom.

**This is a research wiki.** It explains how the cameras work and gives advice on making mods. It doesn't ship mods,
builds or decompiled code.

**There's no firmware in this repo.** No firmware images, decoded blocks, disassembly, decompiled vendor code or
patched builds. It's my own write-up of how things work, plus my own tools. To follow along you'll need your own copy
of the stock firmware from OM System.

This isn't affiliated with or endorsed by OM Digital Solutions or Olympus. I test things as carefully as I can, but
it's one person with a few cameras, not exhaustive testing, and I haven't tried everything on every body. Modifying
camera firmware can brick your camera and will void the warranty. Nothing here is a ready-made patch, so use it at
your own risk.

## Where to start

- **[Can we...?](https://nsud-dev.github.io/olympus-firmware-notes/can-we.html)** answers the common questions,
  each with a link to the page that explains it.
- **[The overview](https://nsud-dev.github.io/olympus-firmware-notes/overview.html)** is a plain tour of the camera
  and what I've worked on.
- **[The guides](https://nsud-dev.github.io/olympus-firmware-notes/guides/index.html)** follow one process at a time: taking
  a photo, starting up, a button press reaching the app, live view getting from the sensor to the screen, and more.
  Start with Before you start.
- **[What's new](https://nsud-dev.github.io/olympus-firmware-notes/#whats-new)** lists recent pages and changes.

This is a spare-time project, so progress can be slow. I have family commitments, and there's usually a test build or
two waiting to be tried on the camera.

## Contents

- **[docs/](docs/README.md)**: the pages of the website, grouped the same way as its sidebar: start here, guides,
  cameras, hardware, firmware, features, autofocus, mods and reference. They cover things like the firmware file
  format, boot, the MN103 CPU, the memory map, the image engine, the display, the stabiliser, autofocus and subject
  detection, settings and menus, and how mods load from the card.
- **tools/**: `olyfw.py` lists and unpacks the blocks of an E-M5 III `.BIN` file and checks their checksums. It only
  reads. Tools that repack are listed by other projects on the OM Firmware Atlas. `ptpinfo.py` asks a
  connected camera for its PTP device info. `om-emu-c3d/` holds our patches to the om-emu emulator
  ([what they add](docs/tools/om-emu-additions.md)).
- **Pre-flash checks** live in their own repo, [preflash-mn103](https://github.com/nsud-dev/preflash-mn103): static
  checks I run on a build before it goes anywhere near a camera.
- **Ghidra support** lives in its own repo, [ghidra-mn103](https://github.com/nsud-dev/ghidra-mn103). It's a
  processor module for the MN103 CPU that runs most of the camera.

## Conventions

- Every claim has a footnote saying how I know it. The colour shows whether I saw it on a real camera, read it in the
  firmware, or inferred it from the evidence without tracing or testing it.
- Results name the camera and firmware they were tested on. "Test firmware" means my own builds, which I don't share.
- Addresses are for the MN103 side of **E-M5 III firmware 1.7**, loaded at `0x60021020`, unless a page says
  otherwise. To get a file offset in the decoded block, subtract `0x60021020`.
- Some pages mention working notes that aren't published.

## Related projects

- [fishcu/oly_fw_analysis](https://github.com/fishcu/oly_fw_analysis): research across several bodies, with the PEN-F
  in depth, and an MN103 emulator harness.
- [cakelesscoder/caduceus-ep7](https://github.com/cakelesscoder/caduceus-ep7): firmware patches for the PEN E-P7.
- [xulfr/om-firmware-atlas](https://github.com/xulfr/om-firmware-atlas): an index of firmware projects and findings
  across the OM and Olympus bodies.
- [flatpanda/om-emu](https://github.com/flatpanda/om-emu): an emulator that runs the camera firmware on a PC.

## AI disclosure

To get this information into people's hands, much of the documentation and logs were written by AI assistants (various
large language models). I am working to replace that writing with my own, as I believe that will make the repositories
more entertaining and readable.

## Licences

- `docs/`: CC BY 4.0
- `tools/`: MIT

The Ghidra MN103 module is a separate repository, [ghidra-mn103](https://github.com/nsud-dev/ghidra-mn103), under
GPL-3.0-or-later because it is generated from the GNU binutils opcode table. No GPL code is copied into this repository.
`tools/` here is our own code.

## Reuse and credit

You're welcome to use these notes and tools in your own projects, including firmware ports. Please credit them: CC BY
4.0 and MIT already require it for anything copied, and for findings you build on (addresses, methods such as the Live
ND merge or the HHHR path), a line like this is appreciated:

> Uses research from olympus-firmware-notes (E-M5 Mark III Live ND / HHHR work), with a link to this repository.

A line in your README, `NOTICE` or credits file is plenty. If something here helped, an issue saying so is always nice
to read.
