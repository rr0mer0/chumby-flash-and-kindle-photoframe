# Chumby Flash Suites & Kindle Paperwhite Photo Frame

Self-hosted, stock-OS Flash widget suites for **Chumby One** (`320×240`, Flash Lite 3.1) and **Chumby 8** (`800×600`, FlashLite 4.0.2 / Control Panel 5.0), plus an automatic wireless-dock e-ink photo frame for the **Kindle Paperwhite Signature Edition (11th Gen / PW5)**.

All location-aware Chumby flight/weather widgets are configured out of the box for **Downtown Denver, CO (`39.7392, -104.9903`, ZIP `80202`)** and are easy to customize for your own city.

## Repository Layout

- **`chumby-one/`** — Chumby One (`320×240`) stock Control Panel multi-channel Flash Lite 3.1 widget suite (7 custom ActionScript 2 widgets, local `xml.chumby.com` server, live ADS-B + Open-Meteo bridge, and internal `/psp/rfs1/userhook2` bootstrap). See [`chumby-one/README.md`](chumby-one/README.md).
- **`chumby-8/`** — Chumby 8 (`800×600`) stock Control Panel 5.0 multi-channel widget suite (8 custom ActionScript 2 widgets including a 20 nm dark OSM radar, local XAPI server, live ADS-B + Open-Meteo bridge, and internal `/psp/rfs1/userhook2` bootstrap). See [`chumby-8/README.md`](chumby-8/README.md).
- **`kindle-photoframe/`** — Jailbroken Kindle Paperwhite wireless dock photo frame (`kindle/` on-device scripts + Windows drag-and-drop `Convert-Photos-To-Kindle.bat` / `Optimize-KindlePhotos.ps1`). See [`kindle-photoframe/README.md`](kindle-photoframe/README.md).
- **`tools/`** — Shared open-source Windows Flash AS2 build toolchain (`mtasc` + `swfmill`) used by both `build.ps1` scripts.

## Customizing Your Location (Chumby)

1. Edit `HOME_LAT, HOME_LON` (and timezone in the Open-Meteo URL) in `usb/flight_bridge.py`.
2. Update `HOME_LAT`, `HOME_LON`, `COS_HOME_LAT`, city/airport POIs, and location strings in `flight_widget/src/` (`RadarWidget.as`, `WeatherWidget.as`, `OverheadWidget.as`, `DuoSpotlightWidget.as`, `SplitFlapWidget.as`).
3. *(Chumby 8 only)* Regenerate the dark OSM radar basemap for your coordinates:
   ```powershell
   powershell -ExecutionPolicy Bypass -File chumby-8\flight_widget\generate_radar_map.ps1 -Lat 39.7392 -Lon -104.9903
   ```
4. Rebuild the `.swf` widgets on Windows (automatically uses `arial.ttf` & `arialbd.ttf` from `C:\Windows\Fonts\`):
   ```powershell
   powershell -ExecutionPolicy Bypass -File chumby-one\flight_widget\build.ps1
   powershell -ExecutionPolicy Bypass -File chumby-8\flight_widget\build.ps1
   ```

## Third-Party Files Not Redistributed Here

To keep this public repository clean of proprietary binaries:
- **Arial TrueType fonts (`arial.ttf`, `arialbd.ttf`)** are not committed; both `build.ps1` scripts copy them automatically from `C:\Windows\Fonts\` during build.
- **Chumby 8 stock `controlpanel.swf`** is not redistributed; copy your own device's cached `controlpanel.swf` into `/mnt/storage/chumby_widgets/` (see `chumby-8/README.md`).
- **Optional third-party Flash clocks** (such as `clockblock.swf` or `industrious.swf`) are omitted; commented entries in `chumby_xml_server.py` show how to add any local `.swf` widgets you own.
