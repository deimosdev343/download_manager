#!/system/bin/sh
# Runs once per boot, as root, in "late_start service" mode.

MODDIR=${0%/*}
LOGFILE=/data/local/tmp/download_manager.log

say_hello() {
  log -t hello_world "Hello World"
  echo "Hello World - $(date)" >> "$LOGFILE"
}

say_hello

# Start the Download folder watcher in the background so boot isn't blocked.
nohup sh "$MODDIR/download_watcher.sh" >/dev/null 2>&1 &
