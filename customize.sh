# Sourced by the Magisk/KernelSU installer while the module is flashed.
# Not run on boot. Use ui_print (not echo) to show text in the install log.

print_banner() {
  ui_print "*******************************"
  ui_print "  Hello World module"
  ui_print "*******************************"

  if [ "$KSU" = "true" ]; then
    ui_print "- Installing with KernelSU"
  else
    ui_print "- Installing with Magisk"
  fi

  ui_print "- Reboot, then check: /data/local/tmp/hello_world.log"
}

print_banner
