#!/system/bin/sh
# Background watcher, started from service.sh.
# Makes sure the Download folder exists, then scans it every $INTERVAL
# seconds. When a new, finished file appears, it opens this module's WebUI.

MODDIR=${0%/*}
MODID=hello_world
MODNAME="Hello World"

DOWNLOAD_DIR=/sdcard/Download
INTERVAL=10                                # seconds between scans
STATE_DIR=/data/local/tmp/$MODID
SEEN="$STATE_DIR/seen.txt"                 # files already reported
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

open_webui() {
  # Root can start these activities even though they are not exported.
  # KernelSU manager:
  if pm path me.weishu.kernelsu >/dev/null 2>&1; then
    am start -n me.weishu.kernelsu/.ui.webui.WebUIActivity \
      -e id "$MODID" -e name "$MODNAME" >/dev/null 2>&1 && return 0
  fi
  # KsuWebUI standalone (for Magisk users):
  if pm path io.github.a13e300.ksuwebui >/dev/null 2>&1; then
    am start -n io.github.a13e300.ksuwebui/.WebUIActivity \
      -e id "$MODID" -e name "$MODNAME" >/dev/null 2>&1 && return 0
  fi
  log_msg "No WebUI host app found (install KernelSU or KsuWebUI)"
  return 1
}

# Report files in the folder that are not in $SEEN yet. Returns 0 if any.
scan() {
  FOUND=1
  for f in "$DOWNLOAD_DIR"/*; do
    [ -f "$f" ] || continue
    name=${f##*/}
    is_partial "$name" && continue
    grep -qxF "$name" "$SEEN" 2>/dev/null && continue
    echo "$name" >> "$SEEN"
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

  # Seed the list with what is already there, so only files that
  # arrive after boot open the WebUI.
  : > "$SEEN"
  scan >/dev/null
  log_msg "Watching $DOWNLOAD_DIR every ${INTERVAL}s"

  while true; do
    sleep "$INTERVAL"
    ensure_download_dir
    if scan; then
      open_webui
    fi
  done
}

main
