#!/bin/sh
# Main background daemon for Kindle Wireless Dock Photo Frame
# Lives in /var/local/photoframe/ and runs with cwd=/ so /mnt/us can unmount cleanly for USB!

. /var/local/photoframe/common.sh

cd / || exit 1

PID_FILE="/tmp/photoframe_daemon.pid"
if [ -f "$PID_FILE" ]; then
    old_pid="$(cat "$PID_FILE" 2>/dev/null)"
    if [ -n "$old_pid" ] && kill -0 "$old_pid" 2>/dev/null; then
        exit 0
    fi
fi
echo "$$" > "$PID_FILE"

pf_log "Daemon started (pid=$$)"

USER_DISMISSED=0
HOLD_PAINTED=0
WAS_DOCKED=0
STOPPING=0
RTC_LISTENER_PID=""

stop_rtc_listener() {
    if [ -n "$RTC_LISTENER_PID" ]; then
        kill "$RTC_LISTENER_PID" 2>/dev/null
        # Kill lipc-wait-event child if still alive
        pkill -f "lipc-wait-event -m com.lab126.powerd readyToSuspend" 2>/dev/null
        RTC_LISTENER_PID=""
    fi
}

start_rtc_listener() {
    stop_rtc_listener
    (
        lipc-wait-event -m com.lab126.powerd "readyToSuspend" 2>/dev/null | while read -r _ev; do
            pf_load_config
            if pf_is_enabled && pf_is_docked && ! pf_in_schedule; then
                _secs="$(pf_seconds_until_next_start)"
                # Add a small 5-second margin so we wake cleanly inside the active window
                _secs=$((_secs + 5))
                lipc-set-prop -i com.lab126.powerd rtcWakeup "$_secs" 2>/dev/null
                pf_log "Scheduled RTC wakeup in ${_secs}s for next active window"
            fi
        done
    ) &
    RTC_LISTENER_PID=$!
}

cleanup_daemon() {
    STOPPING=1
    stop_rtc_listener
    pkill -f "/var/local/photoframe/session.sh" 2>/dev/null
    pkill -f "L:D_N:dialog_ID:photoframe_M:true_PC:N_O:U" 2>/dev/null
    lipc-set-prop com.lab126.powerd preventScreenSaver 0 2>/dev/null
    pf_restore_frontlight
    pf_restore_charging
    rm -f "$PID_FILE"
    exit 0
}
trap cleanup_daemon INT TERM
trap 'rm -f "$PID_FILE"' EXIT

ensure_awake() {
    _st="$(pf_powerd_state)"
    if [ "$_st" != "active" ]; then
        lipc-set-prop com.lab126.powerd wakeUp 1 2>/dev/null
        _i=0
        while [ "$_i" -lt 10 ]; do
            usleep 300000
            _st="$(pf_powerd_state)"
            [ "$_st" = "active" ] && return 0
            _i=$((_i + 1))
        done
    fi
    return 0
}

wait_charging_popup_clear() {
    # When placed on the Qi dock, Amazon shows a centered "Wireless Charging" alert for ~3-4s.
    # Wait for it to appear and auto-dismiss so it never leaves a blank rectangle over the photo.
    sleep 2
    pf_is_docked || return 1
    _wc=0
    while [ "$_wc" -lt 12 ]; do
        pf_is_docked || return 1
        _dlg="$(lipc-get-prop com.lab126.winmgr activeDialogCount 2>/dev/null || echo 0)"
        if [ "${_dlg:-0}" -le 0 ] && [ "$_wc" -ge 5 ]; then
            break
        fi
        usleep 500000
        _wc=$((_wc + 1))
    done
    # Small extra beat for X11 compositor to finish unmapping the alert
    usleep 400000
    pf_is_docked
}

enter_hold_mode() {
    # Ensure Kindle enters normal deep sleep, then paint the held photo over the lockscreen
    lipc-set-prop com.lab126.powerd preventScreenSaver 0 2>/dev/null

    # Pick photo to hold: last displayed photo, or first from playlist if freshly docked
    hold_img=""
    if [ -f "$PF_LAST_IMG" ]; then
        cand="$(cat "$PF_LAST_IMG" 2>/dev/null)"
        [ -f "$cand" ] && hold_img="$cand"
    fi
    if [ -z "$hold_img" ]; then
        tmp_pl="/tmp/pf_hold_pl.$$"
        cnt="$(pf_build_playlist "$tmp_pl")"
        if [ "$cnt" -gt 0 ]; then
            hold_img="$(head -n 1 "$tmp_pl")"
        fi
        rm -f "$tmp_pl"
    fi

    # Put Kindle into screenSaver if currently active (frontlight turns off automatically in sleep)
    st="$(pf_powerd_state)"
    if [ "$st" = "active" ]; then
        pf_save_frontlight
        lipc-set-prop com.lab126.powerd powerButton 1 2>/dev/null
        sleep 4
    else
        # Already in screenSaver; wait for any wireless-charging alert to settle
        sleep 5
    fi

    # Confirm still docked and asleep before painting hold image
    if pf_is_docked && [ "$(pf_powerd_state)" != "active" ]; then
        # Briefly defer suspend while we draw so FBInk completes cleanly
        lipc-set-prop -i com.lab126.powerd deferSuspend 5 2>/dev/null
        pf_render_image "$hold_img"
        pf_log "Entered hold mode (static photo + deep sleep)"
    fi

    start_rtc_listener
    HOLD_PAINTED=1
}

while true; do
    pf_load_config

    # Yield while a manual (Library-launched) photo-frame session is active
    if [ -f "/tmp/pf_manual.lock" ]; then
        _mpid="$(cat /tmp/pf_manual.lock 2>/dev/null)"
        if [ -n "$_mpid" ] && kill -0 "$_mpid" 2>/dev/null; then
            sleep 2
            continue
        else
            rm -f /tmp/pf_manual.lock
        fi
    fi

    if [ -f "/tmp/pf_manual_dismissed" ]; then
        rm -f /tmp/pf_manual_dismissed
        USER_DISMISSED=1
    fi

    # Yield while Jobman is actively open on screen (Jobman grabs touchscreen input exclusively)
    if pgrep -f "/mnt/us/jobman/jobman" >/dev/null 2>&1; then
        pf_enforce_charge_limit
        sleep 2
        continue
    fi

    if ! pf_is_enabled; then
        stop_rtc_listener
        pf_restore_charging
        HOLD_PAINTED=0
        USER_DISMISSED=0
        sleep 5
        continue
    fi

    if pf_is_docked; then
        WAS_DOCKED=1
        pf_enforce_charge_limit
        if [ "$USER_DISMISSED" = "1" ]; then
            sleep 2
            continue
        fi

        if pf_in_schedule || [ "$OUTSIDE_SCHEDULE" = "tap" ]; then
            stop_rtc_listener
            HOLD_PAINTED=0

            # Wake if asleep, then wait for Amazon's brief "Wireless Charging" popup to dismiss
            ensure_awake
            wait_charging_popup_clear || continue
            [ "$STOPPING" = "1" ] && exit 0

            pf_save_frontlight
            lipc-set-prop com.lab126.powerd preventScreenSaver 1 2>/dev/null
            pf_turn_frontlight_off

            /var/local/photoframe/session.sh
            rc=$?
            [ "$STOPPING" = "1" ] && exit 0

            if [ "$rc" -eq 2 ]; then
                # Active schedule window ended while still docked
                if [ "$OUTSIDE_SCHEDULE" = "hold" ]; then
                    enter_hold_mode
                else
                    lipc-set-prop com.lab126.powerd preventScreenSaver 0 2>/dev/null
                    pf_restore_frontlight
                    DISPLAY=:0 xrefresh 2>/dev/null
                    start_rtc_listener
                    HOLD_PAINTED=1
                fi
            elif [ "$rc" -eq 3 ]; then
                # User tapped top edge or pressed power button while docked; pause until redocked
                lipc-set-prop com.lab126.powerd preventScreenSaver 0 2>/dev/null
                pf_restore_frontlight
                DISPLAY=:0 xrefresh 2>/dev/null
                USER_DISMISSED=1
            else
                # Undocked or disabled
                lipc-set-prop com.lab126.powerd preventScreenSaver 0 2>/dev/null
                pf_restore_frontlight
                DISPLAY=:0 xrefresh 2>/dev/null
            fi
        else
            # Docked OUTSIDE active schedule
            if [ "$HOLD_PAINTED" = "0" ]; then
                if [ "$OUTSIDE_SCHEDULE" = "hold" ]; then
                    enter_hold_mode
                else
                    start_rtc_listener
                    HOLD_PAINTED=1
                fi
            else
                # If the user manually woke the Kindle while docked in hold mode (to read on dock)
                _st="$(pf_powerd_state)"
                if [ "$_st" = "active" ]; then
                    pf_restore_frontlight
                    stop_rtc_listener
                    USER_DISMISSED=1
                    HOLD_PAINTED=0
                    pf_log "User woke Kindle during hold mode; pausing until redocked"
                fi
            fi
            sleep 3
        fi
    else
        # Not on wireless dock
        pf_restore_charging
        if [ "$WAS_DOCKED" = "1" ] || [ "$HOLD_PAINTED" = "1" ] || [ "$USER_DISMISSED" = "1" ]; then
            _was_hold="$HOLD_PAINTED"
            stop_rtc_listener
            WAS_DOCKED=0
            HOLD_PAINTED=0
            USER_DISMISSED=0
            if [ "$_was_hold" = "1" ] && [ "$(pf_powerd_state)" != "active" ]; then
                ensure_awake
            fi
            if [ "$(pf_powerd_state)" = "active" ]; then
                pf_restore_frontlight
            fi
            pf_log "Undocked; returned to idle"
        fi
        # If frontlight restore was pending while asleep, restore as soon as user wakes Kindle
        if [ -f "$PF_SAVED_FL" ] && [ "$(pf_powerd_state)" = "active" ]; then
            pf_restore_frontlight
        fi
        sleep 2
    fi
done
