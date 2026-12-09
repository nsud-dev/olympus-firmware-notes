# Docs map

These notes describe how the Olympus OM-D E-M5 Mark III's firmware and hardware work. They come from a love of these
cameras. The more I learn about them, the more the engineering behind them surprises and impresses me. The hardware and
software are both remarkable pieces of engineering, and the people behind them deserve more praise than I can give.
Thank you for what must have been decades of careful, hard work. Exploring it has given me a real sense of wonder and
discovery.

**This is a research wiki.** It explains how the camera works and gives advice on making mods. It doesn't ship mods,
builds or decompiled code.

The notes also cover how much of the camera's design is shared with other bodies, mainly the OM-5. The
[overview](overview.md) is a plain tour if you want somewhere to start. Each topic has one page, which opens with a
short introduction and summary, goes into the detail and keeps the addresses and sources at the end.

A few conventions hold throughout:

- Addresses are E-M5 III firmware 1.7 block0 addresses (base `0x60021020`) unless another body is named.
- How a fact is known and when sits in a footnote. The footnote colour shows whether it was seen on
  a camera, read in the firmware or inferred.
- Unfamiliar names (TruePic, iseq, StlUhs, DigitalNd, ...) are in the [glossary](reference/glossary.md).

## What's new

**December 2026.** Every topic is now one page. The plain introduction and the technical detail used to sit on two
separate pages. Now each page starts simply and goes deeper as you read, and old links still work.

New this round:

- **[Doom](features/doom.md).** How the game runs on the camera's own processor, and what it taught us about memory and the screen.
- **[Mod catalogue](features/mods-catalogue.md).** Every card mod so far, what it does and how far it has got.
- **[C mod kit](features/c-kit.md).** A small kit for writing camera programs in ordinary C.
- **[Writing a card mod](guides/writing-a-card-mod.md).** A mod from first line to card file.
- **[Heat limits](hardware/thermal.md).** The temperatures at which a dozen bodies warn and stop, side by side.
- **[Screen pictures and colour](firmware/screen-pictures-and-colour.md).** The picture tables, tone curves and colour sectors behind the menus and photos.
- **[Sleep and power-off](firmware/sleep-and-power-off.md).** What the camera does when it dozes, sleeps and switches off.
- **[Firmware history](bodies/firmware-history.md).** How the firmware grew across the bodies, and where its code came from.
- **[Partner compacts](bodies/partner-compacts.md).** The compacts made with a partner company, and how their firmware differs.
- **[E-M5 III and OM-5 II](bodies/em5iii-and-om5ii.md).** How close the two bodies are, and the few hardware changes that matter.
- **[Settings map, OM-5 II](bodies/settings-map-om5ii.md).** How the E-M5 III's settings line up with the OM-5 II's.
- **[Testing](reference/testing.md).** How we check a change before it reaches a camera.

These notes are meant to grow into a general wiki for the whole range. Much of what is here applies to other Olympus
and OM System bodies too. If you have seen something on your own camera, corrections and additions are welcome through
the notes repository's issues.

<!-- docs map: build_site.py writes the groups of site/nav.yml here -->
