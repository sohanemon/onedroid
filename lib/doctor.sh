function doctor() {
  local failures=0 warnings=0 status network memory free_kb free_gb rules apply_fixes=0
  local line key value fix_output
  if [[ ${1:-} == --fix ]]; then
    apply_fixes=1
  elif [[ -n ${1:-} ]]; then
    echo "Usage: $SCRIPT_NAME doctor [--fix]"
    return 2
  fi

  printf '\n%-28s | %s\n' "CHECK" "STATUS"
  printf '%-28s-+-%s\n' "----------------------------" "-----------------------------------------------"
  if command -v waydroid >/dev/null 2>&1; then
    doctor_row "Waydroid command" "Available"
  else
    doctor_row "Waydroid command" "Missing"
    failures=$((failures + 1))
  fi

  if command -v curl >/dev/null 2>&1 && command -v sha256sum >/dev/null 2>&1; then
    doctor_row "Image download tools" "curl and sha256sum available"
  else
    doctor_row "Image download tools" "curl or sha256sum missing"
    failures=$((failures + 1))
  fi

  if python3 -I -c 'import gbinder' >/dev/null 2>&1; then
    doctor_row "python-gbinder" "Imports successfully"
  else
    doctor_row "python-gbinder" "Import failed; Waydroid may not start"
    failures=$((failures + 1))
  fi

  if grep -qE '^CONFIG_ANDROID_BINDER_IPC(_RUST)?=[ym]' "/usr/lib/modules/$(uname -r)/build/.config" "/boot/config-$(uname -r)" 2>/dev/null || grep -qw binder /proc/filesystems; then
    doctor_row "Binder support" "Available"
  else
    doctor_row "Binder support" "Not detected in the running kernel"
    warnings=$((warnings + 1))
  fi

  if waydroid_initialized; then
    report_android_status
  elif [ -e /var/lib/waydroid/waydroid.cfg ]; then
    doctor_row "Android install" "Config exists; system/vendor images missing"
    failures=$((failures + 1))
  else
    doctor_row "Android install" "Not initialized"
    warnings=$((warnings + 1))
  fi

  if [ -r /etc/polkit-1/rules.d/50-onedroid.rules ] &&
    grep -Fq 'action.lookup("unit") == "waydroid-container.service"' /etc/polkit-1/rules.d/50-onedroid.rules &&
    grep -Fq "subject.user == \"${USER:-}\"" /etc/polkit-1/rules.d/50-onedroid.rules; then
    doctor_row "Passwordless start/stop" "Configured for ${USER:-current user}"
  else
    doctor_row "Passwordless start/stop" "Not configured; run '$SCRIPT_NAME setup-permissions' or 'init'"
    warnings=$((warnings + 1))
  fi

  status=$(waydroid status 2>&1) || status="Status command failed: $status"
  while IFS= read -r line; do
    [[ -n $line ]] || continue
    if [[ $line == *:* ]]; then
      key=${line%%:*}
      value=${line#*:}
      value=${value#"${value%%[![:space:]]*}"}
      doctor_row "$key" "$value"
    else
      doctor_row "Waydroid status" "$line"
    fi
  done <<< "$status"

  network=$(waydroid_network)
  if [ -n "$network" ]; then
    doctor_row "Waydroid network" "$network"
  else
    doctor_row "Waydroid network" "Not detected"
    warnings=$((warnings + 1))
  fi

  if [ -n "${WAYLAND_DISPLAY:-}" ] && command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    doctor_row "UI controls" "Wayland, Hyprland, and jq available"
  else
    doctor_row "UI controls" "Wayland, hyprctl, or jq unavailable"
    failures=$((failures + 1))
  fi

  if command -v ufw >/dev/null 2>&1; then
    if (( apply_fixes )); then
      if fix_output=$(fix_network 2>&1); then
        fix_output=${fix_output//$'\n'/; }
        doctor_row "Firewall repair" "$fix_output"
      else
        fix_output=${fix_output//$'\n'/; }
        doctor_row "Firewall repair" "$fix_output"
        failures=$((failures + 1))
      fi
    elif status=$(sudo -n ufw status 2>/dev/null); then
      if grep -q '^Status: active' <<< "$status"; then
        rules=$(sudo -n ufw show added 2>/dev/null || true)
        if [[ $rules == *'allow in on waydroid0 to any port 67 proto udp'* &&
              $rules == *'allow in on waydroid0 to any port 53'* &&
              $rules == *'route allow in on waydroid0'* &&
              $rules == *'route allow out on waydroid0'* ]]; then
          doctor_row "UFW" "Active; Waydroid rules present"
        else
          doctor_row "UFW" "Active; Waydroid rules missing or incomplete"
          warnings=$((warnings + 1))
        fi
      else
        doctor_row "UFW" "Inactive"
      fi
    else
      doctor_row "UFW" "Status unavailable (sudo credentials needed)"
    fi
  elif systemctl is-active -q firewalld 2>/dev/null; then
    if zone=$(sudo -n firewall-cmd --get-zone-of-interface=waydroid0 2>/dev/null); then
      if [ "$zone" = trusted ]; then
        doctor_row "firewalld" "waydroid0 is trusted"
      else
        doctor_row "firewalld" "waydroid0 is in '$zone', not trusted"
        warnings=$((warnings + 1))
      fi
    else
      doctor_row "firewalld" "Status unavailable (sudo credentials needed)"
    fi
  else
    doctor_row "Firewall" "UFW/firewalld not detected"
  fi

  memory=$(awk '/^MemAvailable:/ {print int($2 / 1024)}' /proc/meminfo)
  if (( memory < 2048 )); then
    doctor_row "Available memory" "${memory} MB; Android needs about 2048 MB"
    warnings=$((warnings + 1))
  else
    doctor_row "Available memory" "${memory} MB"
  fi
  free_kb=$(df -Pk /var/lib | awk 'NR == 2 {print $4}')
  free_gb=$((free_kb / 1024 / 1024))
  if (( free_kb < 8 * 1024 * 1024 )); then
    doctor_row "Free space in /var/lib" "${free_gb} GB; images need about 6 GB plus install space"
    warnings=$((warnings + 1))
  else
    doctor_row "Free space in /var/lib" "${free_gb} GB"
  fi

  printf '%-28s-+-%s\n' "----------------------------" "-----------------------------------------------"
  printf 'Result: %d problem(s), %d warning(s)\n\n' "$failures" "$warnings"
  (( failures == 0 ))
}
