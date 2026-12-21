# shellcheck shell=bash
# T480s-class ThinkPads: throttled fixes the 8th-gen power-limit/BD PROCHOT throttling,
# battery charge thresholds protect the battery, and the fingerprint reader (06cb:009a)
# needs python-validity from the AUR (asked separately, it replaces fprintd's driver).
register thinkpad Hardware "ThinkPad: throttling fix (throttled), battery charge thresholds, optional fingerprint" \
  '((IS_THINKPAD))' '((IS_THINKPAD))'

run_thinkpad() {
  if [[ $CPU_VENDOR == GenuineIntel ]]; then
    install_packages throttled
    sudo systemctl enable --now throttled.service || warn "throttled did not start"
  fi
  # Charge thresholds through the kernel's generic interface (thinkpad_acpi supports it).
  local bat start stop
  start=$(choice BATTERY_START); stop=$(choice BATTERY_STOP)
  start=${start:-75}; stop=${stop:-85}
  for bat in /sys/class/power_supply/BAT*; do
    [[ -w $bat/charge_control_end_threshold || -e $bat/charge_control_end_threshold ]] || continue
    local unit
    unit=$(mktemp)
    cat >"$unit" <<UNIT
[Unit]
Description=Battery charge thresholds ($start-$stop%) for $(basename "$bat")
After=multi-user.target

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'echo $start > $bat/charge_control_start_threshold; echo $stop > $bat/charge_control_end_threshold'

[Install]
WantedBy=multi-user.target
UNIT
    sys_install 644 "$unit" "/etc/systemd/system/battery-threshold-$(basename "$bat").service"
    rm -f "$unit"
    sudo systemctl daemon-reload
    sudo systemctl enable --now "battery-threshold-$(basename "$bat").service" || warn "could not set thresholds on $bat"
  done
  if lsusb 2>/dev/null | grep -qi '06cb:009a' && confirm "Set up the Synaptics 06cb:009a fingerprint reader (python-validity, AUR)?"; then
    install_packages python-validity
    sudo systemctl enable --now python3-validity.service || warn "python3-validity did not start"
    info "Enroll a finger with: fprintd-enroll"
  fi
}
