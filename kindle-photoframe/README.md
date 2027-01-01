# Kindle Wireless Dock Photo Frame

Automatically turns your jailbroken Kindle Paperwhite Signature Edition (11th Gen / PW5) into a portrait e-ink photo frame whenever you set it on its wireless charging dock — and returns right back to your book when you lift it off.

## Everyday Usage

### Adding or Removing Photos (No Command Line Needed!)
1. Plug your Kindle into your PC via USB-C.
2. **Drag and drop** any photos (`.heic`, `.webp`, `.jpg`, `.png`, `.bmp`, `.gif`) — or an entire folder of photos — directly onto **`Convert-Photos-To-Kindle.bat`** in the `kindle-photoframe\` folder.
   * Or simply **double-click `Convert-Photos-To-Kindle.bat`** to pick a folder from a normal Windows dialog.
   * It automatically finds your plugged-in Kindle drive, fixes sideways phone rotation, crops to 1236×1648, dithers for e-ink, and saves the `.png` files straight into `photoframe\photos\` on your Kindle!
   * *(If your Kindle isn't plugged in, it saves the converted PNGs to `converted_photos\` inside the `kindle-photoframe\` folder so you can copy them over later.)*
   * *(Plain `.jpg` and `.png` files can also be dragged directly into `D:\photoframe\photos\` without running the converter — only `.heic` and `.webp` require the converter.)*
3. Safely eject the Kindle and place it on the wireless charging dock.

### Touch & Button Controls
* **Automatic (wireless dock):** Just set the Kindle on the wireless dock; lift it off to return to your book.
* **Manual (off the dock):** Tap the **Photo Frame** icon in your Kindle Library to launch anytime without the dock.
* **Tap right half of screen:** Next photo (resets the 30-minute timer)
* **Tap left half of screen:** Previous photo (resets the 30-minute timer)
* **Tap the bottom edge:** Toggles the frontlight **Off ↔ Auto** right inside photo-frame mode — zero screen flash
* **Tap the very top edge (docked or manual):** Exits photo-frame mode, restores your frontlight, and returns to the Kindle UI (stays paused on the dock until you lift and redock, or reopen Photo Frame from Library)
* **Press the physical power button:** Exits photo-frame mode and lets the Kindle sleep normally (until redocked)

### Changing the Schedule or Settings
Open **`D:\photoframe\config.txt`** in Notepad while plugged into your PC:
* `INTERVAL_MINUTES=30` — minutes between automatic photo changes
* `ACTIVE_DAYS=1,2,3,4,5` — active days (`1`=Mon … `7`=Sun)
* `START_TIME=07:00` / `END_TIME=15:00` — active hours in 24-hour local time
* `ORDER=shuffle` — `shuffle` or `sorted`
* `BACKGROUND=WHITE` — `WHITE` or `BLACK`
* `FRONTLIGHT_OFF=1` — `1` turns frontlight off while docked; `0` leaves brightness unchanged
* `OUTSIDE_SCHEDULE=tap` — `tap` pauses automatic rotation outside active hours while keeping left/right tap browsing active; `hold` displays a static photo in deep sleep until the next active window; `normal` exits back to normal Kindle lockscreen outside active hours
* `MAX_BATTERY_PERCENT=80` — pauses wireless charging via hardware power-path bypass once battery reaches 80% (resumes if it drops below 70%, and always re-enables normal charging when lifted off the dock; set to `0` or `100` to disable)
* `ENABLED=1` — set to `0` (or create an empty file named `DISABLE` in `D:\photoframe\`) to temporarily disable photo-frame mode

### Uninstalling
Over SSH on the Kindle, run:
```sh
/var/local/photoframe/uninstall.sh
```
Then optionally delete `D:\photoframe\` over USB.
