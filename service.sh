#!/system/bin/sh
# Runs once per boot, as root, in "late_start service" mode.

LOGFILE=/data/local/tmp/hello_world.log

say_hello() {
  log -t hello_world "Hello World"
  echo "Hello World - $(date)" >> "$LOGFILE"
}

say_hello
