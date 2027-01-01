#!/bin/sh
# Active docked photo-frame session:
# - Captures fullscreen touch events via modal X11 window (prevents UI clicks underneath)
# - Tap right half (x >= 618): next photo (resets timer)
# - Tap left half  (x <  618): previous photo (resets timer)
# - Auto-advances every INTERVAL_MINUTES
# - Exits cleanly with exit code:
#     0 = undocked / disabled
#     2 = schedule ended (transition to hold/normal mode)
#     3 = user pressed power button (respect sleep until redocked)

. /var/local/photoframe/common.sh

MANUAL_MODE=0
if [ "$1" = "--manual" ]; then
    MANUAL_MODE=1
fi

cd / || exit 1
pf_load_config

FIFO="/tmp/pf_events.fifo"
PLAYLIST="/tmp/pf_playlist.txt"
LAST_CHANGE_FILE="/tmp/pf_last_change"
XEV_PID=""
WATCH_PID=""
EXIT_CODE=0

cleanup() {
    [ -n "$WATCH_PID" ] && kill "$WATCH_PID" 2>/dev/null
    [ -n "$XEV_PID" ] && kill "$XEV_PID" 2>/dev/null
    # Ensure child xev process is terminated
    pkill -f "L:D_N:dialog_ID:photoframe_M:true_PC:N_O:U" 2>/dev/null
    rm -f "$FIFO" "$PLAYLIST" "$LAST_CHANGE_FILE"
}
trap cleanup EXIT INT TERM

rm -f "$FIFO"
mkfifo "$FIFO" || exit 1

COUNT="$(pf_build_playlist "$PLAYLIST")"
pf_log "Active session started (manual=$MANUAL_MODE): $COUNT photo(s), interval=${INTERVAL_MINUTES}m, order=$ORDER"

# Pick starting index: if we have a last shown photo still in the playlist, start on it
IDX=1
if [ "$COUNT" -gt 0 ] && [ -f "$PF_LAST_IMG" ]; then
    last_img="$(cat "$PF_LAST_IMG" 2>/dev/null)"
    if [ -n "$last_img" ]; then
        found="$(awk -v target="$last_img" '$0 == target { print NR; exit }' "$PLAYLIST")"
        [ -n "$found" ] && IDX="$found"
    fi
fi

get_photo_at() {
    [ "$COUNT" -gt 0 ] || return 0
    sed -n "${1}p" "$PLAYLIST"
}

show_current() {
    img="$(get_photo_at "$IDX")"
    pf_render_image "$img"
    date '+%s' > "$LAST_CHANGE_FILE"
}

# Start fullscreen modal X11 window to absorb all touches and report exact coordinates
(
    DISPLAY=:0 exec xev -geometry "${PF_SCREEN_W}x${PF_SCREEN_H}+0+0" -bw 0 \
        -name "L:D_N:dialog_ID:photoframe_M:true_PC:N_O:U" 2>/dev/null \
    | awk -v half="$PF_HALF_W" -v top_zone="180" -v bot_zone="1468" '
        /^ButtonRelease event/ { want_btn = 1; next }
        want_btn == 1 {
            want_btn = 0
            if (match($0, /root:\([0-9]+,[0-9]+\)/)) {
                coords = substr($0, RSTART + 6, RLENGTH - 7)
                split(coords, xy, ",")
                x = xy[1] + 0
                y = xy[2] + 0
                if (y < top_zone) {
                    print "EXIT_TOP"
                } else if (y >= bot_zone) {
                    print "TOGGLE_LIGHT"
                } else if (x >= half) {
                    print "NEXT"
                } else {
                    print "PREV"
                }
                fflush()
            }
            next
        }
        /^Expose event/ {
            print "EXPOSE"
            fflush()
            next
        }
    ' > "$FIFO"
) &
XEV_PID=$!

# Give awesome WM a moment to map the fullscreen modal dialog before painting first photo
usleep 600000
show_current
INIT_DONE_TS="$(date '+%s')"
LAST_EXPOSE_REDRAW_TS=0

# Background watchdog: checks dock state, schedule window, power button, and rotation interval
INTERVAL_SEC=$((INTERVAL_MINUTES * 60))
(
    if pf_in_schedule; then
        _was_in_sched=1
    else
        _was_in_sched=0
    fi
    _tick=0
    while true; do
        sleep 2
        _tick=$((_tick + 1))
        if [ $((_tick % 5)) -eq 1 ]; then
            pf_enforce_charge_limit
        fi
        if [ "$MANUAL_MODE" != "1" ] && ! pf_is_docked; then
            echo "UNDOCK" > "$FIFO"
            exit 0
        fi
        if [ -f "$PF_DISABLE_FILE" ] || [ ! -d "$PF_USER_DIR" ]; then
            echo "STOP" > "$FIFO"
            exit 0
        fi
        st="$(pf_powerd_state)"
        if [ "$st" != "active" ]; then
            echo "USER_SLEEP" > "$FIFO"
            exit 0
        fi
        if [ "$MANUAL_MODE" = "1" ]; then
            now="$(date '+%s')"
            last="$(cat "$LAST_CHANGE_FILE" 2>/dev/null || echo "$now")"
            if [ $((now - last)) -ge "$INTERVAL_SEC" ]; then
                echo "AUTO_NEXT" > "$FIFO"
            fi
        elif pf_in_schedule; then
            now="$(date '+%s')"
            last="$(cat "$LAST_CHANGE_FILE" 2>/dev/null || echo "$now")"
            if [ "$_was_in_sched" = "0" ] || [ $((now - last)) -ge "$INTERVAL_SEC" ]; then
                _was_in_sched=1
                echo "AUTO_NEXT" > "$FIFO"
            fi
        else
            _was_in_sched=0
            if [ "$OUTSIDE_SCHEDULE" != "tap" ]; then
                echo "SCHEDULE_END" > "$FIFO"
                exit 0
            fi
        fi
    done
) &
WATCH_PID=$!

# Open FIFO read-write on fd 3 so it stays open across writers
exec 3<>"$FIFO"

LAST_TAP_TS=0

while read -r ev ev_detail <&3; do
    now="$(date '+%s')"
    case "$ev" in
        NEXT)
            # Debounce taps by 1s to avoid double-skips during e-ink refresh
            if [ $((now - LAST_TAP_TS)) -lt 1 ]; then
                continue
            fi
            if [ "$COUNT" -gt 0 ]; then
                IDX=$((IDX + 1))
                [ "$IDX" -gt "$COUNT" ] && IDX=1
                show_current
            fi
            LAST_TAP_TS="$(date '+%s')"
            ;;
        PREV)
            if [ $((now - LAST_TAP_TS)) -lt 1 ]; then
                continue
            fi
            if [ "$COUNT" -gt 0 ]; then
                IDX=$((IDX - 1))
                [ "$IDX" -lt 1 ] && IDX="$COUNT"
                show_current
            fi
            LAST_TAP_TS="$(date '+%s')"
            ;;
        AUTO_NEXT)
            if [ "$COUNT" -gt 0 ]; then
                IDX=$((IDX + 1))
                if [ "$IDX" -gt "$COUNT" ]; then
                    # Re-scan & re-shuffle for a fresh pass (also picks up new photos!)
                    COUNT="$(pf_build_playlist "$PLAYLIST")"
                    IDX=1
                fi
                show_current
            else
                # Re-check in case photos were added
                COUNT="$(pf_build_playlist "$PLAYLIST")"
                date '+%s' > "$LAST_CHANGE_FILE"
                [ "$COUNT" -gt 0 ] && show_current
            fi
            ;;
        TOGGLE_LIGHT)
            if [ $((now - LAST_TAP_TS)) -lt 1 ]; then
                continue
            fi
            cur_int="$(lipc-get-prop com.lab126.powerd flIntensity 2>/dev/null || echo 0)"
            cur_auto="$(lipc-get-prop com.lab126.powerd flAuto 2>/dev/null || echo 0)"
            if [ "${cur_int:-0}" -eq 0 ] && [ "${cur_auto:-0}" -eq 0 ]; then
                s_int=10
                if [ -f "$PF_SAVED_FL" ]; then
                    read -r _sa _si < "$PF_SAVED_FL"
                    [ -n "$_si" ] && [ "$_si" -gt 0 ] && s_int="$_si"
                fi
                lipc-set-prop com.lab126.powerd flAuto 1 2>/dev/null
                lipc-set-prop com.lab126.powerd flIntensity "$s_int" 2>/dev/null
                pf_log "Frontlight toggled ON (auto=1 intensity=$s_int)"
            else
                lipc-set-prop com.lab126.powerd flAuto 0 2>/dev/null
                lipc-set-prop com.lab126.powerd flIntensity 0 2>/dev/null
                pf_log "Frontlight toggled OFF"
            fi
            LAST_TAP_TS="$(date '+%s')"
            ;;
        EXPOSE)
            # Ignore initial map Expose burst (first 1s), then repaint whenever any overlay closes
            if [ $((now - INIT_DONE_TS)) -ge 1 ] && [ $((now - LAST_EXPOSE_REDRAW_TS)) -ge 2 ]; then
                usleep 350000
                img="$(get_photo_at "$IDX")"
                pf_render_image "$img"
                LAST_EXPOSE_REDRAW_TS="$(date '+%s')"
                pf_log "Repainted after X11 Expose"
            fi
            ;;
        SCHEDULE_END)
            pf_log "Active schedule window ended"
            EXIT_CODE=2
            break
            ;;
        USER_SLEEP|EXIT_TOP)
            pf_log "User exited photo frame ($ev)"
            EXIT_CODE=3
            break
            ;;
        UNDOCK|STOP)
            pf_log "Exiting active session ($ev)"
            EXIT_CODE=0
            break
            ;;
    esac
done

exec 3<&-
exit "$EXIT_CODE"
