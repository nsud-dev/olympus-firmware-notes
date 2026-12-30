# E-M5 III family hardware

<!-- human page -->
<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

*Other camera pages: which features each body has in [Camera comparison](comparison.md), whether these notes hold on your camera in [Cameras](cameras.md), which bodies share code in [Firmware source lineage](lineage.md), how the firmware grew in [Firmware history](firmware-history.md) and the E-M5 III and OM-5 II side by side in [E-M5 III and OM-5 II compared](em5iii-and-om5ii.md).*

The OM-5 followed the E-M5 III, and the OM-5 II followed the OM-5. In the routines we could match between the E-M5 III
and OM-5 programs, 3,770 of the 3,777 hardware register addresses (99.8%) are the same.[^fw3] The OM-5 II carries the
same platform forward.[^fw1] All of this is read from the programs. We haven't compared the physical parts of the three
cameras.

## Summary

- The E-M5 III, OM-5 and OM-5 II are built on one platform. Their programs expect the same kind of main chip, sensor and
  stabiliser controller, and the same amount of memory.
- The bodies differ in board support and storage layout, such as the USB socket, the I/O expander, the Wi-Fi module and
  where saved settings and factory data sit.
- Each body's program is tied to it by its flash addresses, factory adjustment data and board-level drivers, and the
  OM-5 II's program also by its Wi-Fi module.
- Most of what we could compare from these E-M5 III notes also holds on the OM-5, usually at other addresses and
  sometimes with other numbers. [Cameras](cameras.md) has the result for each page.

## Shared hardware

The three programs treat these parts in the same way, except where a difference is given.

- **Main chip.** The programs expect the same processor cores, image engine and register addresses. The 99.8% figure
  counts addresses in matched E-M5 III and OM-5 routines only. The E-M1 III's registers overlap almost as closely, so
  the figure points to a shared chip family. It can't show that two bodies carry the same revision of the chip or the
  same board.[^fw3] See [the dc13 chip](../hardware/soc-overview.md#the-dc13-chip).
- **Sensor.** The E-M5 III and OM-5 programs use the same readout size, and 172 of the E-M5 III's 173 factory calibration
  entries have the same id and size in the OM-5.[^fw3] That is strong evidence for the same sensor, but the values
  belong to each camera. Of the 173 entries, 117 are in the main calibration store. See [Sensor and calibration](../hardware/sensor.md#factory-calibration-prm_-entries).
- **Memory.** All three are in the 1 GB class, and their image buffers start and end at the same addresses. The OM-5 and
  OM-5 II divide the space differently. The main pool has 20 raw frames on the E-M5 III and 18 on the OM-5.[^fw3] See
  [Memory map](../hardware/memory-map.md#how-much-memory-each-camera-has).
- **Stabiliser controller.** This is a separate chip with its own program. The programs use almost the same hardware
  registers. The E-M5 III uses 203 addresses and the OM-5 uses 202 of those. The OM-5 II drops two of the OM-5's
  addresses and adds one, leaving 201.[^fw5]
- **Power and watchdog block.** See [Power and watchdog block](../hardware/power-block.md).
- **Keys and dials.** On the E-M5 III and OM-5, the key tables and the OK key path match function for function. The
  OM-5 II program drops the grip detect line and the CEC keys from its key tables and adds a USB-C line. It has one table
  for each group of keys, used by every board variant. The other two have two tables for each group.[^fw2]
- **Update file checks.** The main programs check update files in the same way, but each looks for its own file name and
  model number.[^fw5]

## Differences

The differences fall into three kinds: board parts, storage layout and the menu system.

| part | E-M5 III | OM-5 | OM-5 II |
|---|---|---|---|
| USB socket | micro-USB | micro-USB | USB-C, with new power-source logic |
| I/O expander chip | type A | type A, same driver function for function | a different chip and a rewritten driver |
| Wi-Fi and Bluetooth module | CYW43455 | CYW43455 | CYW43439, with a new power-up sequence |
| flash layout | its own | other addresses, same scheme | a third set of addresses, one block 1 MB larger |
| factory adjustment table[^fw4] | 117 records | 124 records | 125 records |
| saved settings layout | its own | different, see the [settings map](settings-map-om5.md) | a third layout |
| menu system | older | older | new |

*Selected hardware differences.[^fw1]*

For the motion sensor, flash shoe and dials, see [E-M5 III and OM-5 II compared](em5iii-and-om5ii.md).

Each body marks its saved settings with its own layout number. A program that finds another body's number resets the
settings and does not misread them.

## Model-specific parts

Each program is built for its own body. Four things tie it there.

1. **Flash addresses.** The program expects its resources, settings and adjustment data at its own body's
   addresses.
2. **Factory adjustment data.** Every camera carries values measured at the factory for the sensor, the stabiliser
   and other parts. Each program looks its records up by id and count, so a record in another place isn't misread. One
   that is missing or has another count starts from a default.[^fw4] This data cannot be recreated, so it must never
   be overwritten.
3. **Board-level drivers.** The card slot pads and two USB transceiver routines are driven differently. On the
   OM-5 II the I/O expander is too.
4. **Wi-Fi module.** The OM-5 II program only carries firmware for its own module.

The update file check also refuses another body's file by its model number.

Features are developed, tuned and tested for the body they ship on. The sensor calibration, the stabiliser tuning
and the thermal limits are set per model. (The E-M5 III, OM-5 and OM-5 II share the same heat and battery limits.
The E-M1 III has its own. See [heat and battery limits](../hardware/thermal.md#other-cameras).) A feature being present in a newer program says nothing about
whether it was validated on older hardware.

## Lessons

- Storage layout and board drivers are where the bodies differ. Check those first when comparing two models.
- An emulator is a useful first test of a comparison. It cannot test a driver for a chip it does not model.
- Leave the factory adjustment data untouched in any experiment.

## Credits

The emulator runs used [om-emu](https://github.com/flatpanda/om-emu) by the om-emu contributors.

## Further reading

- [Camera comparison](comparison.md) puts these bodies beside the other cameras we have looked at.
- [Settings map](settings-map-om5.md) compares the E-M5 III's and the OM-5's saved settings.
- [Recovery](../firmware/recovery.md) covers the card updater.

## Sources and dates

[^fw1]: Read in the E-M5 III 1.7, OM-5 1.2 and OM-5 II 1.1 main programs, 2026-11-24 to 2026-11-30. Parts of the comparison were
    also confirmed in an emulator and on our E-M5 III.
[^fw2]: The key tables of the three programs compared, 2026-11-30.

[^fw3]: The E-M5 III 1.7 and OM-5 1.2 programs compared, 2026-11-03, with the E-M1 III as a control. The buffer
    maps of all three bodies are in [Memory map](../hardware/memory-map.md#how-much-memory-each-camera-has).
[^fw4]: The calibration loaders and tables read in the E-M5 III 1.7, OM-5 1.2 and OM-5 II 1.1 programs, 2026-12-24. Not
    tested on a camera.
[^fw5]: Read in the E-M5 III 1.7, OM-5 1.2 and OM-5 II 1.1 firmware, 2026-11-23. Refusal of another body's file was
    tested in an emulator for the E-M5 III and OM-5 only.

## History

- 2026-12-11: put in the one-page layout. The Status section became the first footnote.

- 2026-12-29: corrected. We had written that the three bodies share one frame buffer layout. The OM-5 and OM-5 II divide
  the same space differently.
- 2026-12-29: corrected. We had written that each program reads the factory data in its own order. The records are
  matched by id and count.
- 2026-12-29: the 99.8% was given as a share of all the registers the OM-5 program uses. It covers matched routines
  only.

