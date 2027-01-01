# Chumby One Flash Lite 3.1 Multi-Channel Widget Suite

Runs natively at `320×240` inside the stock Chumby One Control Panel (`chumbyflashplayer.x`, Flash Lite 3.1.7) from internal storage with **no USB drive required**, configured by default for **Downtown Denver, CO (`39.7392, -104.9903`)**.

## Folder Layout
- `flight_widget/` — Chumby One (`320×240`) ActionScript 2 widget source code (`src/`, including shared `AircraftArt.as` & `AirlineLogos.as`), Gehry sprites, and `build.ps1`.
- `usb/` — Ready-to-deploy Chumby One runtime bundle (7 compiled custom `.swf` widgets, JPEG previews, `chumby_xml_server.py`, `flight_bridge.py`, and optional USB test hooks `debugchumby` / `debugchumbyearly`).
- `internal/` — Internal boot hook (`/psp/rfs1/userhook2`).

## Deployment Overview (`/mnt/storage/chumby_widgets/`)
- **Internal assets (`/mnt/storage/chumby_widgets/`):**
  - `chumby_xml_server.py` — Local `xml.chumby.com` server (port `80`) serving 3 channels, unique widget UUIDs, and 80×60 JPEG previews.
  - `flight_bridge.py` — Background Python 2.7 ADS-B (`adsb.fi` / `adsb.lol` / `airplanes.live` + FR24 + `adsbdb.com`) + Open-Meteo current & 3-day forecast bridge writing `/tmp/www/flight.xml`.
  - 7 custom `.swf` widgets: `flight.swf`, `radar.swf`, `ledboard.swf`, `overhead.swf`, `weather.swf`, `gehry.swf`, `ringclock.swf` + `thumb_*.jpg` previews.
- **Internal boot hook (`/psp/rfs1/userhook2`):**
  - Starts SSH, copies widgets/thumbnails into `/tmp/www/`, starts BusyBox `httpd -p 8080 -h /tmp/www`, bind-mounts `/dev,/proc,/sys,/tmp` into `/mnt/storage/deb` (Debian Wheezy chroot with Python 2.7 + TLS 1.2 `curl`), redirects `xml.chumby.com -> 127.0.0.1` in RAM (`mount --bind /tmp/hosts /psp/hosts`, leaving `/psp/hosts` untouched on flash), starts `chumby_xml_server.py` (port `80`) and `flight_bridge.py`, and exits `0` so `rcS.background` starts the stock Control Panel.

## 3 Native Control Panel Channels
Press the top button -> **Channels** to switch anytime:
1. **All Widgets** (default on boot, 30s rotation): All 7 widgets below.
2. **Flight Tracker** (30s rotation): `AvioMini Flight Card`, `Denver Live Radar`, `LED Departure Board`, `Overhead Flight Table`.
3. **Clocks & Weather** (30s rotation): `Denver Weather Clock`, `Frank Gehry Watch Clock`, `Ring Clock`.

*(Optional third-party SWF widgets can be added by dropping the `.swf` + thumbnail into `/mnt/storage/chumby_widgets/` and uncommenting/adding an entry in `chumby_xml_server.py`.)*

## 7 Custom `320×240` Widgets
1. **AvioMini Flight Card (`flight.swf`)** — Sky gradient, airline-liveried vector aircraft, `ORIGIN -> DEST`, cities, telemetry, weather standby. Tap left/right to cycle flights.
2. **Denver Live Radar (`radar.swf`)** — 25-mile radar scope with circle-clipped I-25, I-70, US-36, Denver metro cities, up to 6 live aircraft blips + vectors, tap-to-highlight telemetry bar.
3. **LED Departure Board (`ledboard.swf`)** — Black LED board with custom vector airline logos, giant `ORIGIN -> DEST`, climb/descent arrow, bearing, registration. Tap left/right to cycle.
4. **Overhead Flight Table (`overhead.swf`)** — Warm amber/charcoal 6-row live table (`FLIGHT`, `TYPE`, `FROM`, `TO`, `ALT FT`, `MI`) with tap paging.
5. **Denver Weather Clock (`weather.swf`)** — Centered live clock + date, current conditions card, 3-day forecast strip, live flight count. Tap to toggle 12h/24h.
6. **Frank Gehry Watch Clock (`gehry.swf`)** — Fossil × Frank Gehry LCD watch face using embedded handwriting & digit sprites. Auto Day/Night polarity; tap to cycle Auto / Dark / Light.
7. **Ring Clock (`ringclock.swf`)** — Native 320×240 6-ring HLS rainbow clock with curved rotated labels. Tap to cycle Digital 12h / Clean 12h / Digital 24h / Clean 24h.

## Rebuild All Custom Widgets on Windows
`build.ps1` automatically copies `arial.ttf` and `arialbd.ttf` from `C:\Windows\Fonts\` and builds with the bundled `tools\mtasc` and `tools\swfmill`:
```powershell
powershell -ExecutionPolicy Bypass -File chumby-one\flight_widget\build.ps1
```
