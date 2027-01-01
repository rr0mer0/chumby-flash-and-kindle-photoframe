# Chumby 8 Flash 4.0.2 Multi-Channel Widget Suite

Runs natively at `800×600` inside the stock Chumby 8 Control Panel 5.0 (`chumbyflashplayer.x`, Adobe FlashLite 4.0.2 / Flash Player 10.1) from internal storage with **no USB drive required**, configured by default for **Downtown Denver, CO (`39.7392, -104.9903`)**.

## Deployment Overview (`/mnt/storage/chumby_widgets/`)
- **Internal assets (`/mnt/storage/chumby_widgets/`):**
  - `chumby_xml_server.py` — Local Control Panel 5.0 XAPI server (`www.chumby.com` + `xml.chumby.com` on port `80`) serving 5 channels (including **Shuffled Mix**), unique widget UUIDs, local `/xml/controlpanel` (`controlpanel.swf`), and `160×120` baseline JPEG thumbnails.
  - `flight_bridge.py` — Background Python 2.7 ADS-B (`adsb.fi` / `adsb.lol` / `airplanes.live` + FR24 + `adsbdb.com` + `airports.json`) + Open-Meteo current & 3-day forecast bridge writing `/tmp/www/flight.xml` (including emergency squawk prioritization, `altft`, `kt`, `distnm`).
  - `controlpanel.swf` — *(Not redistributed here)* Copy your own Chumby 8's stock Control Panel 5.0 `controlpanel.swf` into `/mnt/storage/chumby_widgets/` so cold boot never depends on `www.chumby.com`.
  - 8 custom `.swf` widgets: `radar.swf`, `flight.swf`, `duo.swf`, `ledwall.swf`, `ledboard.swf`, `overhead.swf`, `weather.swf`, `gehry.swf` + `thumb_*.jpg` previews.
- **Self-contained TLS 1.2 runtime (`/mnt/storage/deb/`):**
  - Debian Wheezy `armv5tejl` chroot with Python 2.7.3, TLS 1.2 `curl` / OpenSSL, and `/root/airports.json`.
- **Internal boot hook (`/psp/rfs1/userhook2`):**
  - Local copy in `internal/userhook2`.
  - Wrapped inside a subshell `( ... )` because Chumby 8's `/etc/init.d/rcS.background` dot-sources `userhook2`.
  - Starts SSH, copies widgets/thumbnails/`controlpanel.swf` to `/tmp/www/`, starts BusyBox `httpd -p 8080 -h /tmp/www`, bind-mounts `/dev,/proc,/sys,/tmp` into `/mnt/storage/deb`, redirects `www.chumby.com` & `xml.chumby.com -> 127.0.0.1` in RAM via `/tmp/chumby_hosts` bind-mounted onto `/psp/hosts` (leaving `/psp/hosts` untouched on flash, immune to `hosts-update` cron, and leaving `ping.chumby.com` & `music.chumby.com` live), waits synchronously until local `www.chumby.com/crossdomain.xml` answers HTTP 200, starts `flight_bridge.py` after a 12s delay, and returns cleanly so `rcS.background` launches `start_control_panel`.
  - **Revert to stock Chumby 8 anytime:** `rm -f /psp/rfs1/userhook2 && sync && reboot`.

## 5 Native Control Panel Channels
1. **All Widgets (8, default on boot):** All 8 custom widgets below in fixed order (30s rotation).
2. **Chumby 8 Classics (5):** `Denver OSM Radar`, `AvioMini Flight Card`, `Overhead Duo Spotlight`, `Dot-Matrix LED Wall`, `Frank Gehry Watch Clock`.
3. **Flight Tracker (6):** `Denver OSM Radar`, `AvioMini Flight Card`, `Overhead Duo Spotlight`, `Dot-Matrix LED Wall`, `LED Departure Board`, `Overhead Flight Table`.
4. **Clocks & Weather (2):** `Denver Weather Clock`, `Frank Gehry Watch Clock`.
5. **Shuffled Mix (24-item random sequence):** Freshly randomized 3-pass shuffle of all 8 widgets (no back-to-back repeats) every time you select it or reboot.

*(Optional third-party Flash clocks such as `industrious.swf` or `clockblock.swf` can be added by placing the `.swf` + thumbnail in `/mnt/storage/chumby_widgets/` and uncommenting their entries in `usb/chumby_xml_server.py`.)*

## 8 Custom `800×600` Widgets
1. **Denver OSM Radar (`radar.swf`)** — Embedded `560×560` dark OSM basemap, smooth 4 fps dead-reckoning animated planes, 16-point altitude-colored trails, highlighted Denver metro POIs (`I-25`, Broomfield, Thornton, Golden, Aurora, Littleton, Downtown Denver, gold `DEN`/`BJC`/`APA`/`BKF`), pulsing squawk/medevac rings, and right-hand clock/weather/Top-3 sidebar.
2. **AvioMini Flight Card (`flight.swf`)** — Sky gradient card with poster-style architectural aircraft illustrations (`AircraftArt.as`, 18 airline liveries + fuselage titles + GA prop + helicopter), `ORIGIN -> DEST`, telemetry, and weather standby.
3. **Overhead Duo Spotlight (`duo.swf`)** — Side-by-side dual spotlight cards for the 2 closest overhead aircraft with studio-framed architectural aircraft artwork.
4. **Dot-Matrix LED Wall (`ledwall.swf`)** — Authentic 5×7 pixel dot-matrix telemetry with high-detail `224×224` vector airline & aircraft emblems (`AirlineLogos.as`, 16 airlines + GA/heli badges).
5. **LED Departure Board (`ledboard.swf`)** — High-contrast airport LED departure board with `90×90` shared vector airline logos and giant `100pt` route codes.
6. **Overhead Flight Table (`overhead.swf`)** — 8-row amber/charcoal live table (`FLIGHT`, `TYPE`, `FROM`, `TO`, `ALT FT`, `MPH`, `MI`) with tap paging.
7. **Denver Weather Clock (`weather.swf`)** — `110pt` `textWidth`-centered clock + date, current conditions card, 3-day forecast strip, tap 12h/24h toggle.
8. **Frank Gehry Watch Clock (`gehry.swf`)** — Native 1:1 `800×600` 2×-supersampled Catmull-Rom digits & sharpened handwritten words. Auto Day/Night polarity; tap to cycle Auto / Dark / Light.

## Regenerate Radar Basemap & Rebuild Widgets on Windows
To regenerate `radar_assets\map_cache_20.jpg` for your own coordinates:
```powershell
powershell -ExecutionPolicy Bypass -File chumby-8\flight_widget\generate_radar_map.ps1 -Lat 39.7392 -Lon -104.9903
```
Then rebuild all custom widgets (automatically copies `arial.ttf` & `arialbd.ttf` from `C:\Windows\Fonts\`):
```powershell
powershell -ExecutionPolicy Bypass -File chumby-8\flight_widget\build.ps1
```
