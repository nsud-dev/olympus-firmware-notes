# Docs map

Most Olympus and OM System cameras of the last ten years share one firmware design. On our main research body,
the E-M5 Mark III, we follow a shot from half-press to card. We also look at how autofocus finds a subject,
how the image engine merges frames and where the camera stores settings and menus.

Mod results name the camera and firmware used for each test. Along the way the research has also
produced working mods, such as a Mods menu loaded from the SD card, stock menu alterations, and other small utilities.
Neural network bird detection runs on our E-M5 III using [XF2 test firmware](guides/before-you-start.md#test-firmware), with tracking unfinished.

**This is a research wiki.** It explains how the cameras work and gives advice on making mods. It doesn't ship mods,
builds or decompiled code.

Where to start?

- **[Can we...?](can-we.md)** answers the common questions, with a link to a detailed page.
- **[The overview](overview.md)** is a plain tour of the camera and what we have worked on.
- **[The guides](guides/README.md)** follow one process at a time. [Taking a photo](guides/taking-a-photo.md) goes from
  half-press to the file on the card.

[Pages by camera](bodies/by-camera.md) groups checks by model. [Cameras](bodies/cameras.md) compares 24 bodies
by topic, with selected examples. We checked six by hand and used a tool for the rest. Coverage varies.
“Holds” can mean just a name matched. “Not there” can mean a search failed, as for the OM-1 II stabiliser
controller. Filter [cameras.csv](bodies/cameras.csv) by camera and page and check [what the result means](bodies/cameras.md#what-the-words-mean).

A few conventions:

- Addresses are E-M5 III firmware 1.7 block0 addresses (base `0x60021020`) unless another body is named.
- How a fact is known and when we found it sits in a footnote. The footnote colour shows whether it was seen on
  a camera, read in the firmware, or inferred.
- Unfamiliar names (TruePic, `iseq_nd`, StlUhs, DigitalNd, ...) are in the [glossary](reference/glossary.md).

## What's new

**25 December 2026.** Corrections to [pixel mapping](firmware/maintenance.md#pixel-mapping) and to
[E-M5 III and OM-5 II](bodies/em5iii-and-om5ii.md). By the code, pixel mapping keeps its own lists next to the shutter
count and leaves the factory defect maps alone. Factory calibration records are matched by ID and count, not by position.

**24 December 2026.**

- **[Recovery](firmware/recovery.md).** What to do first, by symptom, and which failures have no tested way back.
- **[Sleep and power-off](firmware/sleep-and-power-off.md).** What each timer does, when memory is kept and what wakes the camera.
- **[Wi-Fi debug shell](features/wifi-debug-shell.md).** Clearer safety advice, with more commands on the list never to run.
- **[Live ND](features/live-nd.md)** and **[Handheld High Res Shot](features/hhhr.md).** What ran on our camera, what didn't and where the work stopped.
- **[USB webcam](features/webcam.md).** The OM-5 II's webcam mode on our E-M5 III using XF2 test firmware, and our separate port to 1.7.
- **[Color and Monochrome Profiles](features/pen-f-profiles.md).** Which profiles our editor can pick, and what we still need to check in photos.
- **[Can we...?](can-we.md)** and **[the overview](overview.md).** Results now say whether they came from the stock camera, a modified 1.7 or XF2.
- **Also rewritten:** [autofocus](features/autofocus.md), [focus stacking](features/focus-stacking.md), [panorama](features/panorama.md), [image engine](hardware/image-engine.md), [flash](hardware/flash.md) and [feature ideas](features/ideas.md).

**11 December 2026.**

- **[Still develop](firmware/still-develop.md).** How a normal photo is developed by the fixed-function image pipe, not the image engine, from the raw frame to the picture the JPEG codec encodes.
- **[Super Control Panel cells](firmware/super-control-panel.md).** How each cell picks the setting it edits, what OK does, and what it takes to change a cell.
- **[What om-emu can do](tools/om-emu.md).** What the emulator runs and draws for the E-M5 III, OM-5 and OM-5 II, and where it stops.
- **[Live ND with High Res Shot](features/live-nd.md#with-high-res-shot).** Why no body combines them, and how far a combination could go.
- **[Bringing subject detection to older bodies](features/subject-detection-older-bodies.md).** Our own detection research now has its own page. [Subject detection](features/subject-detection.md) and [Subject tracking](features/subject-tracking.md) explain how the cameras that have it do it.
- **[Can we...?](can-we.md).** Short answers to the questions people ask most, each with a link to the detail.
- **Star autofocus.** The pages now use this plain name for the mode the camera menus call Starry Sky AF.
- **[Live ND above ND16](features/live-nd.md#nd32-and-above).** Why changing the menu entry alone doesn't give a real ND32 or ND64, and how to check it.
- **Autofocus pages rewritten.** [Autofocus](features/autofocus.md), [face detection](features/face-detect.md), [AF options](features/af-detect.md), [subject detection](features/subject-detection.md), the [NN player](features/nn-engine-program.md), [model training](features/model-training.md) and [star autofocus](features/starry-sky-af.md) have clearer openings and plain summaries, with terms explained where they first appear.
- **Rewritten openings** on the [flash](hardware/flash.md), [image engine](hardware/image-engine.md) and [taking a photo](guides/taking-a-photo.md) pages, plus an up-to-date [ideas page](features/ideas.md).

**9 December 2026.**

- **A new sidebar.** The pages are grouped by subject, with plainer titles.
- **[Cameras](bodies/cameras.md).** How far the findings hold on 24 other cameras in the same family. Most pages now end with an "Other cameras" line.
- **[In-camera panorama](features/panorama.md).** The sweep panorama on the E-P7, and what is left of it in the E-M5 III and OM-5 II.
- **[Update files](firmware/update-files.md).** The kinds of file the camera reads from the card, and the order it writes them.
- **[Lens and flash firmware updates](firmware/accessory-updates.md).** How the body passes an update to a lens or flash.
- **[Panasonic aperture rings](features/panasonic-aperture-ring.md).** What the body would need to follow a Panasonic lens's aperture ring.
- **[Rhapsody statecharts](firmware/rhapsody-statecharts.md).** How the firmware's state machines can be turned back into diagrams.

**6 December 2026.** Every topic became one page, which starts simply and goes deeper as you read. New pages:
[Doom](features/doom.md), the [mod catalogue](features/mods-catalogue.md), the [C mod kit](features/c-kit.md),
[writing a card mod](guides/writing-a-card-mod.md), [heat limits](hardware/thermal.md),
[screen pictures and colour](firmware/screen-pictures-and-colour.md), [sleep and power-off](firmware/sleep-and-power-off.md),
[firmware history](bodies/firmware-history.md), [partner compacts](bodies/partner-compacts.md),
[E-M5 III and OM-5 II](bodies/em5iii-and-om5ii.md), the [OM-5 II settings map](bodies/settings-map-om5ii.md) and
[testing](reference/testing.md).

These notes are meant to grow into a general wiki for the whole range. Much of what is here applies to other Olympus
and OM System bodies too. If you have seen something on your own camera, corrections and additions are welcome through
the notes repository's issues.

## Thanks

These notes describe how the Olympus OM-D E-M5 Mark III's firmware and hardware work. They come from a love of these
cameras. The more I learn about them, the more the engineering behind them surprises and impresses me. The hardware and
software are both remarkable pieces of engineering, and the people behind them deserve more praise than I can give.
Thank you for what must have been decades of careful, hard work. Exploring it has given me a real sense of wonder and
discovery.

<!-- docs map: build_site.py writes the groups of site/nav.yml here -->
