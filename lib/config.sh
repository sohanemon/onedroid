WAYDROID_CFG=/var/lib/waydroid/waydroid.cfg
MULTI_WINDOW_KEY=persist.waydroid.multi_windows

function waydroid_cfg_value() {
  local section=$1 key=$2 default=${3:-}
  if [ ! -r "$WAYDROID_CFG" ]; then
    printf '%s\n' "$default"
    return 0
  fi
  awk -v section="$section" -v key="$key" -v fallback="$default" '
    /^[[:space:]]*\[/ {
      line = $0
      sub(/^[[:space:]]*\[/, "", line)
      sub(/\].*$/, "", line)
      current = line
      next
    }
    current == section {
      line = $0
      sub(/[[:space:]]*#.*/, "", line)
      eq = index(line, "=")
      if (eq > 0) {
        name = substr(line, 1, eq - 1)
        value = substr(line, eq + 1)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", name)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", value)
        if (name == key) {
          print value
          found = 1
          exit
        }
      }
    }
    END { if (!found) print fallback }
  ' "$WAYDROID_CFG"
}

function update_waydroid_config() {
  local section=$1 key=$2 value=$3 tmp
  if [ ! -f "$WAYDROID_CFG" ]; then
    echo "❌ Waydroid is not initialized; run '$SCRIPT_NAME init' first"
    return 1
  fi
  if ! sudo -v; then
    echo "❌ Updating Waydroid configuration needs sudo authorization"
    return 1
  fi

  tmp=$(mktemp)
  trap 'rm -f -- "$tmp"' RETURN
  if ! python3 -I -c '
import re, sys
path, section, key, value, out = sys.argv[1:6]
with open(path) as f:
    lines = f.read().splitlines()
result = []
in_target = False
section_index = None
found = False
for line in lines:
    stripped = line.strip()
    if stripped.startswith("[") and stripped.endswith("]"):
        in_target = stripped[1:-1].strip() == section
        if in_target:
            section_index = len(result)
        result.append(line)
        continue
    if in_target and re.match(r"^\s*" + re.escape(key) + r"\s*=", line):
        if value != "":
            result.append(f"{key} = {value}")
        found = True
        continue
    result.append(line)
if not found and value != "":
    if section_index is None:
        if result and result[-1].strip():
            result.append("")
        result.extend([f"[{section}]", f"{key} = {value}"])
    else:
        result.insert(section_index + 1, f"{key} = {value}")
with open(out, "w") as f:
    f.write("\n".join(result) + "\n")
' "$WAYDROID_CFG" "$section" "$key" "$value" "$tmp"; then
    echo "❌ Could not prepare the updated Waydroid configuration"
    return 1
  fi
  if ! sudo install -o root -g root -m 0644 "$tmp" "$WAYDROID_CFG"; then
    echo "❌ Could not install the updated Waydroid configuration"
    return 1
  fi
}

function config_restart_notice() {
  if waydroid_session_running; then
    echo "Restart Waydroid to apply: '$SCRIPT_NAME stop' then '$SCRIPT_NAME start'"
  fi
}

function current_multi_window() {
  local value
  if [ ! -r "$WAYDROID_CFG" ]; then
    echo "unset"
    return 0
  fi
  value=$(waydroid_cfg_value properties "$MULTI_WINDOW_KEY" "")
  case "$value" in
    true|True|TRUE|1|yes|Yes|YES) echo "true" ;;
    false|False|FALSE|0|no|No|NO) echo "false" ;;
    "") echo "false" ;;
    *) printf '%s\n' "$value" ;;
  esac
}

function print_waydroid_config() {
  local version variant multi auto_adb display width height width_pad height_pad
  if [ ! -r "$WAYDROID_CFG" ]; then
    echo "Waydroid is not initialized; no configuration to display"
    return 1
  fi
  version=$(current_android_version)
  variant=$(current_android_variant)
  multi=$(current_multi_window)
  case "$multi" in
    true) multi=enabled ;;
    false) multi=disabled ;;
  esac
  auto_adb=$(waydroid_cfg_value waydroid auto_adb False)
  case "$auto_adb" in
    True|true|TRUE|1|yes|Yes|YES) auto_adb=enabled ;;
    *) auto_adb=disabled ;;
  esac
  display=$(waydroid_cfg_value waydroid suspend_action freeze)
  width=$(waydroid_cfg_value properties persist.waydroid.width "")
  height=$(waydroid_cfg_value properties persist.waydroid.height "")
  width_pad=$(waydroid_cfg_value properties persist.waydroid.width_padding "")
  height_pad=$(waydroid_cfg_value properties persist.waydroid.height_padding "")
  printf 'Waydroid configuration (%s)\n' "$WAYDROID_CFG"
  printf '  %-18s %s\n' "Android:" "$version ($variant)"
  printf '  %-18s %s\n' "Images path:" "$(waydroid_cfg_value waydroid images_path "${WAYDROID_IMAGES:-/var/lib/waydroid/images}")"
  printf '  %-18s %s\n' "Arch:" "$(waydroid_cfg_value waydroid arch "$(uname -m)")"
  printf '  %-18s %s\n' "Vendor type:" "$(waydroid_cfg_value waydroid vendor_type MAINLINE)"
  printf '  %-18s %s\n' "Suspend action:" "$display"
  printf '  %-18s %s\n' "Auto ADB:" "$auto_adb"
  printf '  %-18s %s\n' "Mount overlays:" "$(waydroid_cfg_value waydroid mount_overlays True)"
  printf '  %-18s %s\n' "Multi-window:" "$multi"
  printf '  %-18s %s\n' "Width:" "${width:-default}"
  printf '  %-18s %s\n' "Height:" "${height:-default}"
  printf '  %-18s %s\n' "Width padding:" "${width_pad:-default}"
  printf '  %-18s %s\n' "Height padding:" "${height_pad:-default}"
}

function set_multi_window() {
  local action=$1 value
  case "$action" in
    enable) value=true ;;
    disable) value=false ;;
    *)
      echo "Usage: $SCRIPT_NAME config.multi-window [enable|disable|status]"
      return 2
      ;;
  esac
  if ! update_waydroid_config properties "$MULTI_WINDOW_KEY" "$value"; then
    return 1
  fi
  if [ "$value" = true ]; then
    echo "✅ Multi-window enabled"
  else
    echo "✅ Multi-window disabled"
  fi
  config_restart_notice
}

function configure_multi_window() {
  if (( $# > 1 )); then
    echo "Usage: $SCRIPT_NAME config.multi-window [enable|disable|status]"
    return 2
  fi
  case "${1:-status}" in
    status)
      local value
      value=$(current_multi_window)
      case "$value" in
        true) echo "Multi-window: enabled" ;;
        false) echo "Multi-window: disabled" ;;
        unset) echo "Multi-window: unknown (Waydroid is not initialized)" ;;
        *) echo "Multi-window: $value" ;;
      esac
      ;;
    enable|disable) set_multi_window "$1" ;;
    *)
      echo "Usage: $SCRIPT_NAME config.multi-window [enable|disable|status]"
      return 2
      ;;
  esac
}

function configure_numeric_property() {
  local label=$1 key=$2 command=$3 value=${4:-status} current
  if (( $# > 4 )); then
    echo "Usage: $SCRIPT_NAME $command [status|<0-9999>|reset]"
    return 2
  fi
  case "$value" in
    status)
      current=$(waydroid_cfg_value properties "$key" "")
      echo "$label: ${current:-default}"
      ;;
    reset)
      if ! update_waydroid_config properties "$key" ""; then
        return 1
      fi
      echo "✅ $label reset to default"
      config_restart_notice
      ;;
    *)
      if [[ ! $value =~ ^[0-9]{1,4}$ ]]; then
        echo "❌ $label must be 0-9999, reset, or status"
        return 2
      fi
      if ! update_waydroid_config properties "$key" "$value"; then
        return 1
      fi
      echo "✅ $label set to $value"
      config_restart_notice
      ;;
  esac
}

function configure_suspend_action() {
  local action=${1:-status} value
  if (( $# > 1 )); then
    echo "Usage: $SCRIPT_NAME config.suspend-action [freeze|stop|status]"
    return 2
  fi
  case "$action" in
    status)
      value=$(waydroid_cfg_value waydroid suspend_action freeze)
      echo "Suspend action: $value"
      ;;
    freeze|stop)
      if ! update_waydroid_config waydroid suspend_action "$action"; then
        return 1
      fi
      echo "✅ Suspend action set to $action"
      config_restart_notice
      ;;
    *)
      echo "Usage: $SCRIPT_NAME config.suspend-action [freeze|stop|status]"
      return 2
      ;;
  esac
}

function configure_auto_adb() {
  local action=${1:-status} value
  if (( $# > 1 )); then
    echo "Usage: $SCRIPT_NAME config.auto-adb [enable|disable|status]"
    return 2
  fi
  case "$action" in
    status)
      value=$(waydroid_cfg_value waydroid auto_adb False)
      case "$value" in
        True|true|TRUE|1|yes|Yes|YES) echo "Auto ADB: enabled" ;;
        *) echo "Auto ADB: disabled" ;;
      esac
      ;;
    enable|disable)
      if [ "$action" = enable ]; then
        value=True
      else
        value=False
      fi
      if ! update_waydroid_config waydroid auto_adb "$value"; then
        return 1
      fi
      echo "✅ Auto ADB $action"
      config_restart_notice
      ;;
    *)
      echo "Usage: $SCRIPT_NAME config.auto-adb [enable|disable|status]"
      return 2
      ;;
  esac
}
