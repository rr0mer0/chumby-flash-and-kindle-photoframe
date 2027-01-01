#!/bin/sh
# Shared helpers for Kindle Wireless Dock Photo Frame

PF_USER_DIR="/mnt/us/photoframe"
PF_PHOTOS_DIR="/mnt/us/photoframe/photos"
PF_CONFIG_FILE="/mnt/us/photoframe/config.txt"
PF_DISABLE_FILE="/mnt/us/photoframe/DISABLE"
PF_STATE_DIR="/var/local/photoframe"
PF_LOG_FILE="/var/local/photoframe/photoframe.log"
PF_SAVED_FL="/tmp/pf_saved_fl"
PF_LAST_IMG="/tmp/pf_last_img"
PF_CHARGE_PAUSED="/tmp/pf_charge_paused"
PF_FBINK="/var/local/kmc/bin/fbink"

# Screen dimensions for Paperwhite 11th Gen (PW5) portrait
PF_SCREEN_W=1236
PF_SCREEN_H=1648
PF_HALF_W=618

pf_log() {
    ts="$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo 'unknown')"
    mkdir -p "$PF_STATE_DIR" 2>/dev/null
    printf '[%s] %s\n' "$ts" "$*" >> "$PF_LOG_FILE"
    # Keep log compact (trim to last 200 lines if over 300)
    lines="$(wc -l < "$PF_LOG_FILE" 2>/dev/null || echo 0)"
    if [ "$lines" -gt 300 ]; then
        tail -n 200 "$PF_LOG_FILE" > "${PF_LOG_FILE}.tmp" 2>/dev/null && mv "${PF_LOG_FILE}.tmp" "$PF_LOG_FILE"
    fi
}

pf_load_config() {
    ENABLED=1
    INTERVAL_MINUTES=30
    ACTIVE_DAYS="1,2,3,4,5"
    START_TIME="07:00"
    END_TIME="15:00"
    ORDER="shuffle"
    BACKGROUND="WHITE"
    FRONTLIGHT_OFF=1
    OUTSIDE_SCHEDULE="tap"
    WIRELESS_ONLY=1
    MAX_BATTERY_PERCENT=80

    [ -f "$PF_CONFIG_FILE" ] || return 0

    while IFS= read -r raw_line || [ -n "$raw_line" ]; do
        # Strip CR and leading/trailing spaces
        line="$(printf '%s' "$raw_line" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
        case "$line" in
            ''|'#'*) continue ;;
        esac
        key="${line%%=*}"
        val="${line#*=}"
        key="$(printf '%s' "$key" | sed 's/[[:space:]]*$//')"
        val="$(printf '%s' "$val" | sed 's/^[[:space:]]*//;s/^"//;s/"$//')"
        case "$key" in
            ENABLED)          ENABLED="$val" ;;
            INTERVAL_MINUTES) INTERVAL_MINUTES="$val" ;;
            ACTIVE_DAYS)      ACTIVE_DAYS="$val" ;;
            START_TIME)       START_TIME="$val" ;;
            END_TIME)         END_TIME="$val" ;;
            ORDER)            ORDER="$val" ;;
            BACKGROUND)       BACKGROUND="$val" ;;
            FRONTLIGHT_OFF)   FRONTLIGHT_OFF="$val" ;;
            OUTSIDE_SCHEDULE) OUTSIDE_SCHEDULE="$val" ;;
            WIRELESS_ONLY)    WIRELESS_ONLY="$val" ;;
            MAX_BATTERY_PERCENT) MAX_BATTERY_PERCENT="$val" ;;
        esac
    done < "$PF_CONFIG_FILE"

    # Normalize & validate
    case "$BACKGROUND" in
        BLACK|black) BACKGROUND="BLACK" ;;
        *)           BACKGROUND="WHITE" ;;
    esac
    case "$ORDER" in
        sorted|SORTED) ORDER="sorted" ;;
        *)             ORDER="shuffle" ;;
    esac
    case "$OUTSIDE_SCHEDULE" in
        normal|NORMAL) OUTSIDE_SCHEDULE="normal" ;;
        hold|HOLD)     OUTSIDE_SCHEDULE="hold" ;;
        *)             OUTSIDE_SCHEDULE="tap" ;;
    esac
    case "$INTERVAL_MINUTES" in
        ''|*[!0-9]*) INTERVAL_MINUTES=30 ;;
    esac
    if [ "$INTERVAL_MINUTES" -lt 1 ]; then
        INTERVAL_MINUTES=1
    fi
    case "$MAX_BATTERY_PERCENT" in
        ''|*[!0-9]*) MAX_BATTERY_PERCENT=80 ;;
    esac
    return 0
}

pf_restore_charging() {
    [ -f "$PF_CHARGE_PAUSED" ] || return 0
    _pf_chg_file="/sys/class/power_supply/bd71827_bat/charging"
    if [ -w "$_pf_chg_file" ]; then
        echo 1 > "$_pf_chg_file" 2>/dev/null
    fi
    rm -f "$PF_CHARGE_PAUSED"
    pf_log "Re-enabled normal battery charging"
    return 0
}

pf_enforce_charge_limit() {
    _pf_chg_file="/sys/class/power_supply/bd71827_bat/charging"
    [ -w "$_pf_chg_file" ] || return 0

    # Only limit while sitting on the wireless charging dock
    _pf_wl="$(cat /sys/class/power_supply/Wireless/online 2>/dev/null)"
    if [ "$_pf_wl" != "1" ] || [ "$MAX_BATTERY_PERCENT" -le 0 ] || [ "$MAX_BATTERY_PERCENT" -ge 100 ]; then
        pf_restore_charging
        return 0
    fi

    _pf_cap="$(cat /sys/class/power_supply/bd71827_bat/capacity 2>/dev/null)"
    _pf_cur="$(cat "$_pf_chg_file" 2>/dev/null)"
    case "$_pf_cap" in
        ''|*[!0-9]*) return 0 ;;
    esac

    _pf_resume=$((MAX_BATTERY_PERCENT - 10))
    [ "$_pf_resume" -lt 15 ] && _pf_resume=15

    if [ "$_pf_cap" -ge "$MAX_BATTERY_PERCENT" ]; then
        if [ "$_pf_cur" != "0" ] || [ ! -f "$PF_CHARGE_PAUSED" ]; then
            echo 0 > "$_pf_chg_file" 2>/dev/null
            touch "$PF_CHARGE_PAUSED"
            pf_log "Paused wireless charging at ${_pf_cap}% (limit=${MAX_BATTERY_PERCENT}%)"
        fi
    elif [ "$_pf_cap" -le "$_pf_resume" ]; then
        if [ "$_pf_cur" != "1" ] || [ -f "$PF_CHARGE_PAUSED" ]; then
            echo 1 > "$_pf_chg_file" 2>/dev/null
            rm -f "$PF_CHARGE_PAUSED"
            pf_log "Resumed wireless charging at ${_pf_cap}% (<= ${_pf_resume}%)"
        fi
    fi
    return 0
}

pf_is_enabled() {
    [ "$ENABLED" = "1" ] && [ ! -f "$PF_DISABLE_FILE" ] && [ -d "$PF_USER_DIR" ]
}

pf_is_docked() {
    _pf_w="$(cat /sys/class/power_supply/Wireless/online 2>/dev/null)"
    if [ "$_pf_w" = "1" ]; then
        return 0
    fi
    if [ "$WIRELESS_ONLY" = "0" ]; then
        _pf_ac="$(cat /sys/class/power_supply/bd71827_ac/online 2>/dev/null)"
        [ "$_pf_ac" = "1" ] && return 0
    fi
    return 1
}

pf_strip_zero() {
    _pf_v="$1"
    while [ "${#_pf_v}" -gt 1 ] && [ "${_pf_v#0}" != "$_pf_v" ]; do
        _pf_v="${_pf_v#0}"
    done
    echo "${_pf_v:-0}"
}

pf_hhmm_to_min() {
    _pf_h="$(pf_strip_zero "${1%%:*}")"
    _pf_m="$(pf_strip_zero "${1#*:}")"
    echo $((_pf_h * 60 + _pf_m))
}

pf_day_is_active() {
    _pf_d="$1"
    echo ",$(printf '%s' "$ACTIVE_DAYS" | tr ' ' ',')," | grep -q ",$_pf_d,"
}

pf_in_schedule() {
    set -- $(date '+%u %H %M')
    _pf_dow="$1"
    _pf_cur_h="$(pf_strip_zero "$2")"
    _pf_cur_m="$(pf_strip_zero "$3")"
    _pf_cur_min=$((_pf_cur_h * 60 + _pf_cur_m))

    _pf_start_min="$(pf_hhmm_to_min "$START_TIME")"
    _pf_end_min="$(pf_hhmm_to_min "$END_TIME")"

    # Full-day window if START_TIME == END_TIME
    if [ "$_pf_start_min" -eq "$_pf_end_min" ]; then
        pf_day_is_active "$_pf_dow"
        return $?
    fi

    if [ "$_pf_start_min" -lt "$_pf_end_min" ]; then
        # Normal daytime range (e.g. 07:00 to 15:00)
        pf_day_is_active "$_pf_dow" || return 1
        [ "$_pf_cur_min" -ge "$_pf_start_min" ] && [ "$_pf_cur_min" -lt "$_pf_end_min" ]
        return $?
    else
        # Overnight range (e.g. 22:00 to 06:00)
        if [ "$_pf_cur_min" -ge "$_pf_start_min" ]; then
            pf_day_is_active "$_pf_dow"
            return $?
        elif [ "$_pf_cur_min" -lt "$_pf_end_min" ]; then
            _pf_prev_dow=$((_pf_dow - 1))
            [ "$_pf_prev_dow" -eq 0 ] && _pf_prev_dow=7
            pf_day_is_active "$_pf_prev_dow"
            return $?
        fi
        return 1
    fi
}

pf_seconds_until_next_start() {
    set -- $(date '+%u %H %M %S')
    _pf_dow="$1"
    _pf_cur_h="$(pf_strip_zero "$2")"
    _pf_cur_m="$(pf_strip_zero "$3")"
    _pf_cur_s="$(pf_strip_zero "$4")"
    _pf_cur_sec=$(( _pf_cur_h * 3600 + _pf_cur_m * 60 + _pf_cur_s ))
    _pf_start_sec=$(( $(pf_hhmm_to_min "$START_TIME") * 60 ))

    # Check today (if before start_sec) and next 7 days
    _pf_offset=0
    while [ "$_pf_offset" -le 7 ]; do
        _pf_cand_dow=$(( ((_pf_dow - 1 + _pf_offset) % 7) + 1 ))
        if pf_day_is_active "$_pf_cand_dow"; then
            _pf_delta=$(( _pf_offset * 86400 + _pf_start_sec - _pf_cur_sec ))
            if [ "$_pf_delta" -gt 15 ]; then
                echo "$_pf_delta"
                return 0
            fi
        fi
        _pf_offset=$((_pf_offset + 1))
    done

    # Fallback: 12 hours
    echo 43200
}

pf_powerd_state() {
    lipc-get-prop com.lab126.powerd state 2>/dev/null
}

pf_save_frontlight() {
    # Only save if we don't already have a saved snapshot for this dock session
    [ -f "$PF_SAVED_FL" ] && return 0
    st="$(pf_powerd_state)"
    # Read real active frontlight only while active; if screenSaver, flIntensity reads 0
    if [ "$st" = "active" ]; then
        fl_auto="$(lipc-get-prop com.lab126.powerd flAuto 2>/dev/null)"
        fl_int="$(lipc-get-prop com.lab126.powerd flIntensity 2>/dev/null)"
        printf '%s %s\n' "${fl_auto:-1}" "${fl_int:-4}" > "$PF_SAVED_FL"
        pf_log "Saved frontlight: auto=${fl_auto:-1} intensity=${fl_int:-4}"
    fi
}

pf_turn_frontlight_off() {
    [ "$FRONTLIGHT_OFF" = "1" ] || return 0
    lipc-set-prop com.lab126.powerd flAuto 0 2>/dev/null
    lipc-set-prop com.lab126.powerd flIntensity 0 2>/dev/null
}

pf_restore_frontlight() {
    [ -f "$PF_SAVED_FL" ] || return 0
    read -r fl_auto fl_int < "$PF_SAVED_FL"
    rm -f "$PF_SAVED_FL"
    if [ -n "$fl_auto" ]; then
        lipc-set-prop com.lab126.powerd flAuto "$fl_auto" 2>/dev/null
    fi
    if [ -n "$fl_int" ]; then
        lipc-set-prop com.lab126.powerd flIntensity "$fl_int" 2>/dev/null
    fi
    pf_log "Restored frontlight: auto=$fl_auto intensity=$fl_int"
}

pf_build_playlist() {
    out_file="$1"
    tmp_raw="/tmp/pf_list_raw.$$"
    : > "$tmp_raw"

    if [ -d "$PF_PHOTOS_DIR" ]; then
        find "$PF_PHOTOS_DIR" -type f 2>/dev/null | while IFS= read -r f; do
            base="$(basename "$f")"
            # Skip macOS resource forks and hidden files
            case "$base" in
                .*|Thumbs.db|thumbs.db|desktop.ini) continue ;;
            esac
            low="$(printf '%s' "$base" | tr 'A-Z' 'a-z')"
            case "$low" in
                *.jpg|*.jpeg|*.png|*.bmp|*.gif)
                    printf '%s\n' "$f" >> "$tmp_raw"
                    ;;
            esac
        done
    fi

    if [ "$ORDER" = "sorted" ]; then
        sort "$tmp_raw" > "$out_file"
    else
        shuf "$tmp_raw" > "$out_file"
    fi
    rm -f "$tmp_raw"
    wc -l < "$out_file" 2>/dev/null || echo 0
}

pf_render_image() {
    img="$1"
    if [ -n "$img" ] && [ -f "$img" ]; then
        "$PF_FBINK" -q -c -f -B "$BACKGROUND" -i "$img" -g "w=-2,h=-2,halign=CENTER,valign=CENTER,dither" 2>/dev/null
        printf '%s\n' "$img" > "$PF_LAST_IMG"
        pf_log "Displayed: $(basename "$img")"
    else
        "$PF_FBINK" -q -c -f -B WHITE -m -M -S 3 "Photo Frame Ready" 2>/dev/null
        "$PF_FBINK" -q -B WHITE -m -M -y 2 -S 2 "Drop JPG or PNG photos into" 2>/dev/null
        "$PF_FBINK" -q -B WHITE -m -M -y 4 -S 2 "photoframe/photos/ over USB" 2>/dev/null
        pf_log "Displayed empty-folder placeholder"
    fi
}
