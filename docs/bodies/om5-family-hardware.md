# E-M5 III family hardware

<!-- human page -->
<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-11.*

*Other camera pages: which features each body has in [Camera comparison](comparison.md), whether these notes hold on your camera in [Cameras](cameras.md), which bodies share code in [Firmware source lineage](lineage.md), how the firmware grew in [Firmware history](firmware-history.md) and the E-M5 III and OM-5 II side by side in [E-M5 III and OM-5 II compared](em5iii-and-om5ii.md).*

The OM-5 followed the E-M5 III, and the OM-5 II followed the OM-5. About 99.8% of the hardware registers the OM-5
program uses are also used by the E-M5 III program, and the OM-5 II carries the same platform forward.[^fw1]

## Summary

- The E-M5 III, OM-5 and OM-5 II are built on one platform, with the same main chip, sensor, memory and stabiliser
  controller.
- The bodies differ in board support and storage layout, such as the USB socket, the I/O expander, the Wi-Fi module and
  where saved settings and factory data sit.
- Each body's program is tied to it by its flash addresses, factory adjustment data and board-level drivers, and the
  OM-5 II's program also by its Wi-Fi module.
- Most of what these notes describe for the E-M5 III applies to the OM-5 with only the addresses changed.

## Shared hardware

These parts are the same on all three bodies.

- **Main chip.** The processor cores, the image engine and the register addresses are the same. About 99.8% of the
  hardware registers the OM-5 program uses are also used by the E-M5 III program.
- **Sensor.** The sensor and its readout modes are the same.
- **Memory.** The memory size and the frame buffer layout are the same.
- **Stabiliser controller.** This is a separate chip with its own program. The newer programs for it use the same
  hardware registers.
- **Power and watchdog block.** See [Power and watchdog block](../hardware/power-block.md).
- **Keys and dials.** The key tables and the OK key path match function for function. The OM-5 II program differs here. It drops the grip
  detect line and the CEC keys from its key tables, adds a USB-C line, and keeps one key table per board variant
  instead of two.[^fw2]
- **Start-up code and update file checks.** Only the model number differs.

## Differences

The differences fall into three kinds: board parts, storage layout and the menu system.

| part | E-M5 III | OM-5 | OM-5 II |
|---|---|---|---|
| USB socket | micro-USB | micro-USB | USB-C, with new power-source logic |
| I/O expander chip | type A | type A, same driver function for function | a different chip and a rewritten driver |
| Wi-Fi and Bluetooth module | CYW43455 | CYW43455 | CYW43439, with a new power-up sequence |
| flash layout | its own | other addresses, same scheme | a third set of addresses, one block 1 MB larger |
| factory adjustment table | its own order | entries added, most offsets moved | one more entry |
| saved settings layout | its own | different, see the [settings map](settings-map-om5.md) | a third layout |
| menu system | older | older | new |

*How the three bodies differ.[^fw1]*

Each body marks its saved settings with its own layout number. A program that finds another body's number resets the
settings and does not misread them.

## Design

The differences sit in two places, which are board support and storage layout. The image pipeline, the autofocus
and the menus are written against the platform and not against one board.

Each model changes the parts its new hardware needs and leaves the rest alone. Code that has been proven on one
model is reused on the next.

## Model-specific parts

Each program is built for its own body. Four things tie it there.

1. **Flash addresses.** The program expects its resources, settings and adjustment data at its own body's
   addresses.
2. **Factory adjustment data.** Every camera carries values measured at the factory for the sensor, the stabiliser
   and other parts. Each program reads them in its own order. This data cannot be recreated, so it must never be
   overwritten.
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

## History

- 2026-12-11: put in the one-page layout. The Status section became the first footnote.


