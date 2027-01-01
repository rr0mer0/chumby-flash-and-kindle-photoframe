#!/bin/sh
# Manual (off-dock) launcher for Kindle Photo Frame
# Invoked detached from /mnt/us/documents/photoframe.sh

. /var/local/photoframe/common.sh

cd / || exit 1
pf_load_config

LOCK_FILE="/tmp/pf_manual.lock"

# Prevent duplicate manual launches
if [ -f "$LOCK_FILE" ]; then
    _old="$(cat "$LOCK_FILE" 2>/dev/null)"
    if [ -n "$_old" ] && kill -0 "$_old" 2>/dev/null; then
        exit 0
    fi
fi
echo "$$" > "$LOCK_FILE"

cleanup_manual() {
    pkill -f "/var/local/photoframe/session.sh --manual" 2>/dev/null
    pkill -f "L:D_N:dialog_ID:photoframe_M:true_PC:N_O:U" 2>/dev/null
    lipc-set-prop com.lab126.powerd preventScreenSaver 0 2>/dev/null
    pf_restore_frontlight
    DISPLAY=:0 xrefresh 2>/dev/null
    rm -f "$LOCK_FILE"
}
trap cleanup_manual EXIT INT TERM

# Let the Kindle Library scriptlet launcher finish before taking over the screen
sleep 2

pf_log "Manual photo-frame session requested"
pf_save_frontlight
lipc-set-prop com.lab126.powerd preventScreenSaver 1 2>/dev/null
pf_turn_frontlight_off

/var/local/photoframe/session.sh --manual

# If currently on the dock when user manually exits, tell daemon not to immediately re-enter until redocked
if pf_is_docked; then
    touch /tmp/pf_manual_dismissed
fi
pf_log "Manual photo-frame session ended"
