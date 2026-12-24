ANDROID_TV_OTA="https://waydroid-atv.github.io/ota"

function waydroid_network() {
  local address script=/usr/lib/waydroid/data/scripts/waydroid-net.sh
  address=$(ip -o -4 addr show dev waydroid0 2>/dev/null | awk 'NR == 1 {print $4}')
  if [ -n "$address" ]; then
    python3 -c 'import ipaddress, sys; print(ipaddress.ip_interface(sys.argv[1]).network)' "$address"
  elif [ -r "$script" ]; then
    sed -nE 's/^LXC_NETWORK="?([^" ]+)"?$/\1/p' "$script" | head -1
  fi
}

function waydroid_session_running() {
  waydroid status 2>/dev/null | grep -qE '^Session:[[:space:]]+RUNNING'
}

function waydroid_initialized() {
  local images
  [ -r /var/lib/waydroid/waydroid.cfg ] || return 1
  images=$(awk -F' = ' '$1 == "images_path" {print $2; exit}' /var/lib/waydroid/waydroid.cfg)
  [ -n "$images" ] || images=/var/lib/waydroid/images
  [ -s "$images/system.img" ] && [ -s "$images/vendor.img" ]
}

function current_android_version() {
  local channel
  channel=$(awk -F' = ' '$1 == "system_ota" {print $2; exit}' /var/lib/waydroid/waydroid.cfg 2>/dev/null || true)
  case "$channel" in
    https://ota.waydro.id/system/lineage/waydroid_x86_64/*) echo 13 ;;
    "$ANDROID_TV_OTA"/a16-qpr2/system/lineage/waydroid_x86_64/*) echo 16 ;;
    "$ANDROID_TV_OTA"/a17-qpr0/system/lineage/waydroid_x86_64/*) echo 17 ;;
    *) echo unknown ;;
  esac
}

function current_android_variant() {
  local channel
  channel=$(awk -F' = ' '$1 == "system_ota" {print $2; exit}' /var/lib/waydroid/waydroid.cfg 2>/dev/null || true)
  case "$channel" in
    */GAPPS.json) echo GAPPS ;;
    */VANILLA.json) echo VANILLA ;;
    *) echo unknown ;;
  esac
}

function doctor_row() {
  printf '%-28s | %s\n' "$1" "$2"
}

function report_android_status() {
  local images version system_type system_ota vendor_ota image size modified
  local build_prop release sdk patch display
  if ! waydroid_initialized; then
    doctor_row "Android install" "Not initialized or image files are missing"
    return
  fi

  images=$(awk -F' = ' '$1 == "images_path" {print $2; exit}' /var/lib/waydroid/waydroid.cfg)
  [ -n "$images" ] || images=/var/lib/waydroid/images
  version=$(current_android_version)
  system_ota=$(awk -F' = ' '$1 == "system_ota" {print $2; exit}' /var/lib/waydroid/waydroid.cfg)
  vendor_ota=$(awk -F' = ' '$1 == "vendor_ota" {print $2; exit}' /var/lib/waydroid/waydroid.cfg)
  system_type=${system_ota##*/}
  system_type=${system_type%.json}
  doctor_row "Android channel" "Android $version (${system_type:-unknown})"
  doctor_row "System OTA" "${system_ota:-unknown}"
  doctor_row "Vendor OTA" "${vendor_ota:-unknown}"
  if command -v debugfs >/dev/null 2>&1; then
    build_prop=$(debugfs -R 'cat /system/build.prop' "$images/system.img" 2>/dev/null || true)
    release=$(awk -F= '$1 == "ro.build.version.release" {print $2; exit}' <<< "$build_prop")
    sdk=$(awk -F= '$1 == "ro.build.version.sdk" {print $2; exit}' <<< "$build_prop")
    patch=$(awk -F= '$1 == "ro.build.version.security_patch" {print $2; exit}' <<< "$build_prop")
    display=$(awk -F= '$1 == "ro.build.display.id" {print $2; exit}' <<< "$build_prop")
    if [ -n "$release" ]; then
      doctor_row "Installed Android" "$release (SDK ${sdk:-unknown})"
      doctor_row "Installed build ID" "${display:-unknown}"
      doctor_row "Security patch" "${patch:-unknown}"
    fi
  fi
  for image in system.img vendor.img; do
    if [ -s "$images/$image" ]; then
      size=$(du -h "$images/$image" | awk '{print $1}')
      modified=$(date -r "$images/$image" '+%Y-%m-%d %H:%M:%S %Z')
      doctor_row "$image" "$size; modified $modified"
    fi
  done
}
