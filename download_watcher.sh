#!/system/bin/sh
# Background watcher, started from service.sh.
# Makes sure the Download folder exists, then scans it every $INTERVAL
# seconds. When a new, finished file appears, it opens this module's WebUI.

MODDIR=${0%/*}
MODID=download_manager
MODNAME="Download Manager"

DOWNLOAD_DIR=/sdcard/Download
INTERVAL=10                                # seconds between scans
STATE_DIR=/data/local/tmp/$MODID
STAMP="$STATE_DIR/last_scan"               # time of the last scan (epoch s)
PIDFILE="$STATE_DIR/watcher.pid"
LOGFILE=/data/local/tmp/hello_world.log

log_msg() {
  log -t "$MODID" "$1"
  echo "$(date '+%F %T') $1" >> "$LOGFILE"
}

# Exit if another copy of the watcher is already running.
already_running() {
  [ -f "$PIDFILE" ] || return 1
  OLDPID=$(cat "$PIDFILE")
  [ -n "$OLDPID" ] && [ -d "/proc/$OLDPID" ] && grep -q download_watcher "/proc/$OLDPID/cmdline" 2>/dev/null
}

wait_for_storage() {
  # Wait for boot to finish and for /sdcard to be unlocked and mounted.
  until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done
  until [ -d /sdcard/Android ]; do sleep 5; done
}

ensure_download_dir() {
  if [ ! -d "$DOWNLOAD_DIR" ]; then
    mkdir -p "$DOWNLOAD_DIR" && log_msg "Created $DOWNLOAD_DIR"
  fi
}

# Skip downloads that are still in progress.
is_partial() {
  case "$1" in
    *.crdownload|*.part|*.partial|*.tmp|*.download|.pending-*|.trashed-*) return 0 ;;
  esac
  return 1
}

# Print the stored scan time. If none is stored (or it is not a number),
# store the current time first, so files already there are not reported.
load_stamp() {
  LAST=$(cat "$STAMP" 2>/dev/null)
  case "$LAST" in
    ''|*[!0-9]*)
      LAST=$(date +%s)
      echo "$LAST" > "$STAMP"
      ;;
  esac
  echo "$LAST"
}

# Store the time given in $1 as the new scan time.
save_stamp() {
  echo "$1" > "$STAMP"
}

open_webui() {
  if pm path me.weishu.kernelsu >/dev/null 2>&1; then
    # KernelSU manager 3.x reads the module id from the intent data URI
    # (ksu://webui?id=<module>); extras are ignored. Older builds and
    # KsuWebUI still read the "id" extra, so pass both.
    am start -n me.weishu.kernelsu/.ui.webui.WebUIActivity \
      -d "ksu://webui?id=$MODID" \
      -e id "$MODID" -e name "$MODNAME" >/dev/null 2>&1 && return 0
  fi

  # optional fallbacks: standalone hosts still take the extra
  if pm path io.github.a13e300.ksuwebui >/dev/null 2>&1; then
    am start -n io.github.a13e300.ksuwebui/.WebUIActivity \
      -e id "$MODID" >/dev/null 2>&1 && return 0
  fi

  log_msg "No WebUI host app found (install KernelSU or KsuWebUI)"
  return 1
}

# Report finished files modified after the time given in $1.
# Returns 0 if it found any, 1 if not.
scan() {
  since=$1
  FOUND=1
  for f in "$DOWNLOAD_DIR"/*; do
    [ -f "$f" ] || continue
    name=${f##*/}
    is_partial "$name" && continue
    mtime=$(stat -c %Y "$f" 2>/dev/null) || continue
    [ "$mtime" -gt "$since" ] || continue
    log_msg "New download: $name"
    FOUND=0
  done
  return $FOUND
}

main() {
  mkdir -p "$STATE_DIR"
  if already_running; then
    exit 0
  fi
  echo $$ > "$PIDFILE"

  wait_for_storage
  ensure_download_dir

  load_stamp >/dev/null        # create the stored time if there is none
  log_msg "Watching $DOWNLOAD_DIR every ${INTERVAL}s"

  while true; do
    sleep "$INTERVAL"
    ensure_download_dir
    last=$(load_stamp)
    now=$(date +%s)            # taken before the scan, so nothing is missed
    if scan "$last"; then
      open_webui
    fi
    save_stamp "$now"
  done
}

main
