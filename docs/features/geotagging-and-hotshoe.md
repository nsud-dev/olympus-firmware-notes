# Geotagging and the hot shoe

<!-- house style -->
<!-- one page -->

*Last reviewed 2026-12-29.*

The OM-5, OM-5 II, OM-1 and OM-1 II have code to write your position into each photo as it is taken, using the phone's
GPS over Bluetooth.[^fw1] The OM-3's manual describes the same feature. The E-M5 III can't do that out of the box. Its
manual describes geotagging after shooting, from a GPS track the phone records and sends over Wi-Fi.[^ext1] It also
already has the half of the OM-5's Bluetooth location code that writes the position into each
photo. Its hot shoe has a data link, but it is the serial bus Olympus flashes use, not a general accessory port, so a
GPS on the shoe would be the hardest route. The hardware description below comes from the firmware.

Addresses here are file offsets in the E-M5 III 1.7 block0 unless stated. For code, add `0x60021020`. They are
collected in the [address reference](#address-reference).

## Summary

- The stock E-M5 III already has a slower way to geotag. The OI.Track phone app, used with OI.Share, records a GPS track
  and sends it to the camera over Wi-Fi. The camera writes the location into the matching photos itself, but not into
  movies.[^ext1][^fw1] It needs no firmware work, so it is the one to try first. We haven't tried it on our camera.
- Real-time geotagging over Bluetooth is a feature of the newer bodies, called `BleLocation` in the code.[^fw1] The OM-5 has the same MN103 main
  processor and the same ARM co-processor, which runs Bluetooth, and porting it rides on the same work as the Bluetooth remote (RM-WR1)
  port. It is feasible but big.[^inf1] It is the route we would take if the Wi-Fi method is not good
  enough.[^pol1]
- Half of that port is already in the E-M5 III. The part that writes the location into the shot record is present,
  and the part that receives the position and stores it is missing. The OM-5 writes latitude, longitude and a status
  only, with no altitude and no GPS time.[^fw1]
- The hot shoe does have a data link, but it is the Olympus flash serial bus, not an accessory port.[^fw1] A shoe GPS
  would need custom hardware that speaks an undocumented protocol, plus a new device type in the firmware. It is
  possible, but the hardest and riskiest route, and it takes the shoe away from a flash.[^inf1]
- The E-M5 II has no Bluetooth LE and no ARM co-processor, and the E-M5 (Mark I) has no radio code, so older bodies can't
  follow.[^fw3]

*Other cameras: Also on the OM-5, OM-5 II, OM-3, OM-1 II, OM-1 and TG-7. Older form on 17 cameras. Not on the E-M5. [All cameras](../bodies/cameras.md).*

## Hot shoe

The first question is whether the shoe can carry data at all. It can, but only over the flash's own serial link. This
section covers what that link does, what it knows about, and why we leave its debug commands alone.

### No accessory port

The E-M5 III has no Accessory Port (AP2). That was the extra connector under the shoe on the original E-M5 and older
PENs, used by the VF-2 viewfinder, the SEMA-1 mic adapter and the PP-1 Penpal.[^fw1]

- Neither the E-M5 III nor the OM-5 / E-M1 III block0 has an `ACC_PORT` or accessory-port string.[^fw1]
- `PER_ACC*` (`per_acc.c`, `PER_ACC_SPI`) is the body's **accelerometer** on SPI, not an accessory.[^fw1]

### Flash serial link

The shoe's flash contacts carry a **bidirectional serial link** (`stb_external.c`, `TX_DATA`/`RX_DATA` dumps,
`sio time out`).[^fw1]

- **Detection.** The camera identifies what is attached: `ext strobe detected ID`, `ext microphone detected` and
  `ext microphone disconnect`.[^fw1]
- **Device info.** It reads the maker code, firmware type, firmware and hardware version and serial number from the
  device (`stb maker_code` ... `stb serial_number`).[^fw1]
- **Device classes.** The driver knows these.[^fw1]
    - external flash
    - external **microphone** (`stb_ext_microphone.c`, debug command `stbd mic` start/stop/slate tone)
    - external **LED video light** (`Ext LED ILLUMINATOR`, `stbd ill`)
- The microphone class is shared code.[^fw1] Whether any accessory for this body uses it is unknown.[^inf1]
- **Firmware updates.** The link is rich. The camera **updates flash firmware over the shoe** (`stb_ext_firmup.c`,
  `STB_FIRMUP_START TRANSMIT`).[^fw1]
- **EEPROM and RAM access.** The `stb ext` debug command can read and write the flash's EEPROM and RAM
  (`20:EEREAD 21:EESET 22:EEWRITE 23:EECLEAR 33:RAM WRITE 34:RAM READ`).[^fw1]
- **Other bodies.** The same strings are in the OM-5, OM-5 II, E-M1 III, OM-1 and OM-1 II. The PEN-F has the firmup
  path but no external microphone.[^fw1]
- **GPIO names** on the flash side are `PER_GIO_FLIGBT_SEL`, `PER_GIO_EXFLCNDS`, `PER_GIO_PWCNTEXFL`,
  `PER_GIO_EXFLCH`, `PER_GIO_FLCCHG` and `PER_GIO_FLCFULL`.[^fw1]
- **Protocol.** The pin-level protocol (levels, framing) is not known. The link is serial channel 13.[^fw2] It
  is set up at 20.8 kbit/s.[^fw4]

See also: [flash and hot shoe](../hardware/flash.md#hot-shoe-link), which has the full map.

### Debug commands

> [!WARNING]
> Leave the flash unit's debug commands alone, including those for updating the unit's own firmware.
> Some can charge or fire the flash or write to it. See the [flash warning](../hardware/flash.md#debug-shell).

Some commands look read-only in the code.[^fw1] We have no record of testing them. The
[Wi-Fi debug shell](wifi-debug-shell.md#never-run) page explains why we avoid the whole group.

## GPS handling in the E-M5 III firmware

The E-M5 III already geotags, the slow way, and also carries a dormant GPS framework from the Tough series, whose bodies
have a GPS module built in. Neither gives real-time location.

### OI.Share and OI.Track over Wi-Fi

The manual describes this feature, and the stock firmware has the code for it.[^ext1][^fw1] We haven't tried it on our
camera, or checked whether today's phone apps still support it.

- The OI.Share capability XML advertises `<oitrackversion>3.10` and `<support func="gps"/>`.
- **CGIs.**
    - `req_storegpsinfo`: the phone uploads a GPS track, saved as `GPSLOG`, mode new or append.
    - `req_attachexifgps`: the camera matches photos to the track (`pos_log_analyze`, which prints latitude and
      longitude as ddmm/ssss).
    - `get_gpsdivunit`, `get_agpsinfo` and `do_cgi_update_agpsassistdata`.
- **Writer.** The playback editor `play_gps.c` writes the tags: `play_gps_edit_file/rawfile/mpofile` and
  `play_exif_rebuild_gpsifd`. So JPEG, ORF and MPO files all get the GPS IFD after the fact.
- The user shell command `pos` drives the same module. Its sub-commands include `analyze`, `save`, `diff` and
  `getlist`.

### Tough-series GPS framework

A built-in GPS framework from the Tough series is present but dormant.[^fw1]

- `GpsCtrl::startGPS/updateGPS/getGPSdata/startLogger/getLandMarkList/startCompass/startToughGear`.
- `GPS_STATE_*`, log intervals, and a GPS module firmware update (`[firmup]TYPE_GPS`).
- `Maintenance::getGpsModuleVersion`.

It is inherited from the TG platform. The E-M5 III has no GPS module. So this is the camera-side API a GPS source
would feed, not a driver we can use as it is.[^inf1]

### What is missing

The E-M5 III has no `BleLocation`, no `GPS_BLE.LOG`, no `GPS_RMC` and no `gps exif` setting.[^fw1]

## Bluetooth location in newer bodies

On the bodies marked "yes" below, the phone app is meant to send its position over Bluetooth while the camera shoots, and
the camera writes it into each photo as it is taken. We read this in the firmware and haven't tested it with a phone.

| body | `BleLocation` | `GPS_BLE.LOG` | `GPS_RMC` | `startGPSPositioning` |
|---|---|---|---|---|
| E-M5 III 1.7 | - | - | - | - |
| E-M1 III 1.6 | - | - | - | - |
| OM-5 1.2 | yes | yes | yes | - |
| OM-5 II 1.1 | yes | yes | yes | - |
| OM-1 1.9 / OM-1 II 1.3 | yes | yes | yes | yes |

*Bluetooth location strings by body, read in each body's firmware.[^fw1]*

### OM-5

- The OM-5 has a BLE handler `[BLE_HDLR] _chk_gps_pram`, the debug command `set gps exif 0/1`, `gps_info`, the
  fields `.gps_exif` and `GPS_RMC`, the log file `GPS_BLE.LOG` and `GPS_PROXY`.[^fw1]
- The camera's code takes a position sent over BLE while it shoots and writes it at capture.[^fw1] The sender should be
  the phone app, OM Image Share.[^inf1]
- The OM-3 manual describes the user side, under "Adding position information" (learning.omsystem.com). Bluetooth
  is set to `OnC`, and a lit P icon means a position is available.

### OM-5 Bluetooth bridge

- The OM-5 `blebridge` (ARM, `/usr/bin` in the LZO rootfs) has **no** GPS strings.[^fw1]
- It differs from the E-M5 III one only by the bonding, pairing and advertise timer.[^fw1]
- So the location is an opaque GATT payload, forwarded on ISC channel 28 and parsed on the MN103.[^inf1]

See also: [ARM co-processor](../hardware/arm-coprocessor.md#bluetooth-le). The OM-5 II bridge already maps
command `0x6b` to code 19.

## Routes

There are four ways to get geotagged photos from the E-M5 III, from no work at all to new hardware. The built-in Wi-Fi
method has not been tried on our E-M5 III yet. For real-time tagging we would use Bluetooth.[^pol1]

| route | what it needs | effort | risk |
|---|---|---|---|
| A. Stock OI.Track log + Wi-Fi attach | nothing | none | none (stock) |
| B. Port OM-5 BLE location | OM-5 BLE userland on the ARM (or a ch-28 shim), OM-5 BLE handler modes (~12.8 KB vs 3.6 KB), position store, GPS IFD at capture (capture-time EXIF hook, the playback writer already exists), settings bit. Shares steps with the RM-WR1 remote port. | big | medium: block2 ARM rootfs change. BLE stays phone-dependent. |
| C. Shoe GPS | custom hardware on the flash contacts, reverse the flash serial protocol (logic analyser on an FL-LM3), new device class in `stb_external`, feed `GpsCtrl` or a capture hook | biggest | hardware: wrong levels on shoe pins can damage the body. The shoe is no longer free for a flash. |
| D. Card/GPX after shooting | desktop tool matching a GPX to EXIF times | none in firmware | none (not a firmware feature) |

*The four routes to geotagged photos on the E-M5 III, with effort and risk.*

## Bluetooth geotag trace

The E-M5 III has the capture end of the OM-5's path but not the Bluetooth receive or the position store.

### OM-5 path

The OM-5 path runs from the Bluetooth bridge to the shot record in these steps.[^fw1]

1. The blebridge write handler maps characteristic index `0x6b` to ISC channel 28, code **19**. The payload is the 11
   written bytes.
2. The MN103 receive function copies them into a buffer.
3. `_chk_gps_pram` validates them (reference bytes 0 and 1, a degree byte and 24-bit little-endian minutes × 100000).
4. A converter turns them into a 28-byte position. `gps_main_set_locate` stores it, with a u16 status beside it.
5. At capture, the per-shot info fill calls `gps_main_get_exif_param` through a wrapper. It writes the status 'A' or
   'V' (+4460), N or S (+4393), the latitude rationals (+4396), E or W (+4420) and the longitude rationals (+4424) into
   the shot record.

Only latitude, longitude and status are written. There is no altitude and no GPS time.[^fw1]

### E-M5 III side

- **Present.** The EXIF side is already there.[^fw1]
    - The same GPS tag fetcher exists, with fields at record +2089, +2092, +2116, +2120 and +2156 (the OM-5 offsets
      minus 2304).
    - The GPS-IFD decision exists.
    - The E-M5 III's per-shot info fill matches the OM-5's.
- **Missing.** The position store, the code-19 receive (in the E-M5 III's `ble_handler_main`) and the `0x6b`
  characteristic in blebridge.[^fw1] The E-M5 III write handler knows only indexes `0x0c` and `0x0f`, and sends codes
  6, 7, 3 and 4.[^fw1]
- That the record base in the fetcher is the info-fill record is inferred, still to check.[^inf1]

## Older bodies

BLE geotagging can't come to the E-M5 II or the E-M5 (Mark I).[^fw3]

- The E-M5 II has no BLE, only old OBEX-style Bluetooth strings, and no ARM.
- The E-M5 (Mark I) has no radio code.

See also: [older bodies](../bodies/comparison.md#older-bodies-e-m5-ii-and-e-m5-mark-i), the full comparison.

## Open questions

- Does OM Image Share send its position to an E-M5 III, or does the app gate it by model?
- Does BLE stay connected while shooting? The OM-5 has a REMOCON mode. The E-M5 III has connect and transfer modes
  only.
- Does route A work from the phone to the tagged photo? We haven't tried it on the camera.
- What ID and messages does the camera see on the shoe bus, with and without an FL-LM3 attached?

## Further reading

- [Flash and hot shoe](../hardware/flash.md) describes the shoe's serial link.
- [ARM co-processor](../hardware/arm-coprocessor.md) covers the Bluetooth chip.
- [Wi-Fi debug shell](wifi-debug-shell.md) says which commands to leave alone, including the shoe ones.
- [Camera comparison](../bodies/comparison.md) covers the older bodies.

## Address reference

E-M5 III 1.7 block0 file offsets unless an address is named, or the OM-5 is named.

| item | file offset |
|---|---|
| `PER_ACC_SPI` | `0x9ee64` |
| `stb_external.c` serial link strings | `0x1c2f3c`-`0x1c3330` |
| `stb maker_code` ... `stb serial_number` | `0x1c320e` |
| `stbd mic` debug command | `0x1430641` |
| `stb_ext_firmup.c`, `STB_FIRMUP_START TRANSMIT` | `0x1c2be0`-`0x1c2e65` |
| `stb ext` command list | `0x14309d7` |
| flash-side GPIO names | `0x1c2368` |
| OI.Share capability XML | `0x12dabec` |
| `play_gps_edit_*`, `play_exif_rebuild_gpsifd` | `0x1391120`-`0x1392246` |
| user shell `pos` command | `0x12e3fd6` |
| `GpsCtrl::*` | `0xa8b478` |
| `[firmup]TYPE_GPS` | `0xe3e9e4` |

*E-M5 III hot shoe and GPS strings, as file offsets in block0.*

| item | offset or address |
|---|---|
| `[BLE_HDLR] _chk_gps_pram` string (RAM image offset) | `0x15c767c` |
| `GPS_BLE.LOG` string (RAM image offset) | `0x15c85f2` |
| blebridge write handler (ARM) | `0xb25c` |
| MN103 receive | `0x6151b702` |
| receive buffer | `0xa25fc452`-`0xa25fc45c` |
| `_chk_gps_pram` | `0x6151bbf7` |
| position converter | `0x6151bc95` |
| `gps_main_set_locate` | `0x6151d17d` |
| stored position / status u16 | `0xa272ee94` / `0xa272eeac` |
| per-shot info fill | `0x602c91f8` |
| `gps_main_get_exif_param` (via `0x6021386c`) | `0x6021369c` |

*OM-5 1.2 Bluetooth location path. The first two rows are offsets in the expanded RAM image.*

| item | address |
|---|---|
| GPS tag fetcher | `0x6030555c` |
| GPS-IFD decision | `0x6031b87d` |
| per-shot info fill | `0x602bd435` |
| `ble_handler_main` | `0x612fa355` |

*E-M5 III 1.7 geotag path, block0 addresses.*

## Sources and dates

Each note says how a fact is known and when. On the notes site the number's colour shows the kind of evidence:
green for seen on our camera, blue for read in the firmware, grey for inferred, an emulator run or another project's
work, and amber for a correction.

[^fw1]: Read in the firmware of the E-M5 III 1.7 and newer bodies (OM-5 1.2 as an expanded RAM image and its ARM rootfs), 2026-11-17.
[^fw2]: Read in the firmware, 2026-11-25.
[^fw3]: Read in the E-M5 II and E-M5 (Mark I) firmware, 2026-11-21.
[^fw4]: Read in the firmware, 2026-11-28.
[^inf1]: Inferred, 2026-11-17.
[^pol1]: Decision, 2026-11-17.
[^ext1]: [E-M5 Mark III manual](https://download.omsystem.com/pages/inst/em5m3/manual_em5m3_ENU.pdf#page=205), p. 205.
    Checked 2026-12-29.

## History

- 2026-12-29: we called Bluetooth geotagging an OM-5 feature and said the phone app sends the position. The OM-1 and
  OM-1 II have the code too, and we haven't tested the feature with a phone.
- 2026-12-29: we suggested checking the shoe with `stbd` commands. They aren't on our safe list, so that suggestion is
  gone.

