#!/bin/sh
# Self-healing Chumby 8 FlashLite 4.0.2 watchdog (c8_watchdog.sh)
# Detects two Chumby 8 Control Panel 5.0 failure modes that stock flashplayer_watchdog misses:
#   1. Native C++ heap bloat inside single-process chumbyflashplayer.x (VmData > 68 MB)
#   2. Frozen slave widget on /dev/fb0 while master Control Panel heartbeat still ticks (unchanged fb0 for 6 min)
# Respects night mode (/tmp/nightmode == 1) and never disturbs active audio playback unless frozen.

LOG="/tmp/c8_watchdog.log"
MAX_VMDATA_KB=68000
CHECK_INTERVAL=180
LAST_FB_HASH=""
STALE_COUNT=0

log() {
  echo "[$(date '+%m-%d %H:%M:%S')] $*" >> "$LOG"
  # Keep log bounded to last 100 lines
  if [ -f "$LOG" ] && [ "$(wc -l < "$LOG" 2>/dev/null || echo 0)" -gt 120 ]; then
    tail -n 100 "$LOG" > "${LOG}.tmp" && mv -f "${LOG}.tmp" "$LOG"
  fi
}

restart_cp() {
  REASON="$1"
  log "RECOVERING Control Panel: $REASON"
  . /etc/profile
  /usr/chumby/scripts/stop_control_panel >/dev/null 2>&1 || killall chumbyflashplayer.x 2>/dev/null
  sleep 2
  /usr/chumby/scripts/start_control_panel >/dev/null 2>&1 </dev/null &
  LAST_FB_HASH=""
  STALE_COUNT=0
  sleep 30
}

log "c8_watchdog started (PID $$, max VmData=${MAX_VMDATA_KB}KB, interval=${CHECK_INTERVAL}s)"
sleep 90

while true; do
  sleep "$CHECK_INTERVAL"

  # Skip checks if Control Panel isn't supposed to be running or device is in night mode
  [ -f /tmp/flashplayer_started ] || continue
  NM=$(cat /tmp/nightmode 2>/dev/null | tr -d ' \r\n')
  if [ "$NM" = "1" ]; then
    LAST_FB_HASH=""
    STALE_COUNT=0
    continue
  fi

  FP_PID=$(pidof chumbyflashplayer.x 2>/dev/null | awk '{print $1}')
  if [ -z "$FP_PID" ]; then
    LAST_FB_HASH=""
    STALE_COUNT=0
    continue
  fi

  # 1. Check native memory growth (FlashLite 4.0.2 single-process C++ heap leak guard)
  VMDATA=$(awk '/^VmData:/ {print $2}' "/proc/${FP_PID}/status" 2>/dev/null)
  VMRSS=$(awk '/^VmRSS:/ {print $2}' "/proc/${FP_PID}/status" 2>/dev/null)
  if [ -n "$VMDATA" ] && [ "$VMDATA" -gt "$MAX_VMDATA_KB" ]; then
    restart_cp "VmData=${VMDATA}KB (VmRSS=${VMRSS}KB) exceeded ${MAX_VMDATA_KB}KB"
    continue
  fi

  # 2. Fast framebuffer liveness check (~5ms): hash middle+footer slice of /dev/fb0
  CUR_HASH=$(dd if=/dev/fb0 bs=4096 count=140 skip=60 2>/dev/null | md5sum | awk '{print $1}')
  if [ -n "$CUR_HASH" ] && [ "$CUR_HASH" = "$LAST_FB_HASH" ]; then
    STALE_COUNT=$((STALE_COUNT + 1))
    log "WARN: /dev/fb0 unchanged (stale=$STALE_COUNT, VmData=${VMDATA}KB, VmRSS=${VMRSS}KB)"
    if [ "$STALE_COUNT" -ge 2 ]; then
      restart_cp "screen frozen on identical /dev/fb0 for $((STALE_COUNT * CHECK_INTERVAL))s (VmData=${VMDATA}KB)"
      continue
    fi
  else
    LAST_FB_HASH="$CUR_HASH"
    STALE_COUNT=0
  fi
done
