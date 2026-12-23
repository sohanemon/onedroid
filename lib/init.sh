ANDROID16_FIXED_URL="https://drive.usercontent.google.com/download?id=1MeFBajp-IVILssFEmMLaGz3BWN2qvKuG&export=download&confirm=t"
ANDROID16_FIXED_SHA="6c057275bcadde60fa3d19f4012455a643ed18e5846a1227971e526d6491ed44"
ANDROID16_FIXED_NAME="lineage-23.2-20260803-GAPPS-waydroid_x86_64.zip"
ANDROID16_FIXED_STAMP=1785785040

function android_channels() {
  case "$1" in
    13) printf '%s\n%s\n' 'https://ota.waydro.id/system' 'https://ota.waydro.id/vendor' ;;
    16) printf '%s\n%s\n' "$ANDROID_TV_OTA/a16-qpr2/system" "$ANDROID_TV_OTA/a16-qpr2/vendor" ;;
    17) printf '%s\n%s\n' "$ANDROID_TV_OTA/a17-qpr0/system" "$ANDROID_TV_OTA/a17-qpr0/vendor" ;;
    *) return 2 ;;
  esac
}

function channel_entry() {
  python3 -I -c 'import json,sys; r=json.load(open(sys.argv[1]))["response"][0]; print(r["url"],r["id"],r["filename"],r["datetime"])' "$1"
}

function download_verified() {
  local url=$1 sum=$2 destination=$3
  if [ -s "$destination" ] && [ "$(sha256sum "$destination" | awk '{print $1}')" = "$sum" ]; then
    return 0
  fi
  rm -f "$destination"
  if ! curl -fL --proto =https --proto-redir =https --retry 3 -o "$destination" "$url"; then
    rm -f "$destination"
    echo "❌ Could not download $(basename "$destination")"
    return 1
  fi
  if [ "$(sha256sum "$destination" | awk '{print $1}')" != "$sum" ]; then
    rm -f "$destination"
    echo "❌ Checksum failed for $(basename "$destination"); refusing this image"
    return 1
  fi
}

function initialize_android_images() {
  local version=$1 system_type=${2:-GAPPS} system_channel vendor_channel channel_file part name
  local cache="${XDG_CACHE_HOME:-$HOME/.cache}/onedroid"
  local work_dir
  local -A channels urls sums files stamps rels
  local -a selected_channels
  mapfile -t selected_channels < <(android_channels "$version")
  system_channel=${selected_channels[0]}
  vendor_channel=${selected_channels[1]}
  rels[system]="lineage/waydroid_x86_64/$system_type.json"
  rels[vendor]="waydroid_x86_64/MAINLINE.json"
  channels[system]=$system_channel
  channels[vendor]=$vendor_channel
  mkdir -p "$cache"
  work_dir=$(mktemp -d "$cache/channel.XXXXXX")
  trap 'rm -rf -- "$work_dir"' RETURN

  for part in system vendor; do
    channel_file="$work_dir/$part.json"
    if ! curl -fsSL --proto =https "${channels[$part]}/${rels[$part]}" -o "$channel_file"; then
      echo "❌ Could not read the Android $version $part image channel"
      return 1
    fi
    read -r "urls[$part]" "sums[$part]" name "stamps[$part]" < <(channel_entry "$channel_file")
    if [[ ! $name =~ ^[A-Za-z0-9._+-]+\.zip$ || ! ${sums[$part]} =~ ^[0-9a-f]{64}$ ||
          ${urls[$part]} != https://* || ! ${stamps[$part]} =~ ^[0-9]+$ ]]; then
      echo "❌ Unexpected Android $version $part channel data; refusing to use it"
      return 1
    fi
    files[$part]="$cache/$name"
  done

  if [[ $version == 16 && $system_type == GAPPS ]] && (( stamps[system] < ANDROID16_FIXED_STAMP )); then
    for part in system vendor; do
      urls[$part]=$ANDROID16_FIXED_URL
      sums[$part]=$ANDROID16_FIXED_SHA
      stamps[$part]=$ANDROID16_FIXED_STAMP
      files[$part]="$cache/$ANDROID16_FIXED_NAME"
    done
  fi

  for part in system vendor; do
    echo "⬇️ Downloading Android $version $(basename "${files[$part]}")"
    if ! download_verified "${urls[$part]}" "${sums[$part]}" "${files[$part]}"; then
      return 1
    fi
    mkdir -p "$work_dir/$part/$(dirname "${rels[$part]}")"
    python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); r=d["response"]=d["response"][:1]; r[0].update(url="file://"+sys.argv[2],filename=sys.argv[2].rsplit("/",1)[1],id=sys.argv[3],datetime=int(sys.argv[4])); json.dump(d,open(sys.argv[5],"w"))' \
      "$work_dir/$part.json" "${files[$part]}" "${sums[$part]}" "${stamps[$part]}" "$work_dir/$part/${rels[$part]}"
  done

  echo "🔧 Installing Android $version ($system_type) images..."
  if ! sudo waydroid init -c "file://$work_dir/system" -v "file://$work_dir/vendor" -r lineage -s "$system_type"; then
    return 1
  fi
  if [ -r /var/lib/waydroid/waydroid.cfg ]; then
    sudo sed -i -e "s#^system_ota = file://.*#system_ota = $system_channel/${rels[system]}#" \
      -e "s#^vendor_ota = file://.*#vendor_ota = $vendor_channel/${rels[vendor]}#" /var/lib/waydroid/waydroid.cfg
    sudo waydroid upgrade --offline >/dev/null 2>&1 || true
  fi
  rm -f "${files[system]}" "${files[vendor]}"
}

function initialize_waydroid() {
  local answer selected current current_variant default_variant=GAPPS
  local version=${1:-} variant=${2:-}
  if [[ -z $version && -t 0 ]]; then
    echo "Choose Android version:"
    echo "  1) Android 13 (standard Waydroid channel)"
    echo "  2) Android 16 (WayDroid-ATV)"
    echo "  3) Android 17 (WayDroid-ATV)"
    if ! read -r -p "Version [1-3, default 1]: " selected; then
      echo "Android version selection cancelled."
      return 1
    fi
    case "$selected" in
      ""|1) version=13 ;;
      2) version=16 ;;
      3) version=17 ;;
      *) echo "❌ Choose 1, 2, or 3"; return 2 ;;
    esac
  elif [[ -z $version ]]; then
    version=13
  fi
  if [[ $version != 13 && $version != 16 && $version != 17 ]]; then
    echo "❌ Android version must be 13, 16, or 17"
    return 2
  fi

  current_variant=$(current_android_variant)
  [[ $current_variant == VANILLA ]] && default_variant=VANILLA
  if [[ -z $variant && -t 0 ]]; then
    echo "Choose image variant:"
    echo "  1) GAPPS (Google apps included)"
    echo "  2) VANILLA (no Google apps)"
    if ! read -r -p "Variant [1=GAPPS, 2=VANILLA, default $default_variant]: " selected; then
      echo "Android image variant selection cancelled."
      return 1
    fi
    case "$selected" in
      "") variant=$default_variant ;;
      1) variant=GAPPS ;;
      2) variant=VANILLA ;;
      *) echo "❌ Choose 1 or 2"; return 2 ;;
    esac
  elif [[ -z $variant ]]; then
    variant=$default_variant
  fi
  variant=${variant^^}
  if [[ $variant != GAPPS && $variant != VANILLA ]]; then
    echo "❌ Android image variant must be gapps or vanilla"
    return 2
  fi

  sudo -v
  configure_permissions
  if sudo test -e /etc/sudoers.d/waydroid; then
    sudo rm -f /etc/sudoers.d/waydroid
    echo "Removed the old broad Waydroid sudoers rules."
  fi

  if waydroid_initialized; then
    current=$(current_android_version)
    current_variant=$(current_android_variant)
    if [[ $current == "$version" && $current_variant == "$variant" ]]; then
      echo "✅ Android $version ($variant) is already initialized"
    else
      echo "⚠️ Switching from Android $current ($current_variant) to Android $version ($variant) removes all installed apps and Android data."
      if ! clean_reset_waydroid; then
        return 1
      fi
      initialize_android_images "$version" "$variant"
    fi
  else
    if [ -e /var/lib/waydroid/waydroid.cfg ]; then
      echo "⚠️ Waydroid config exists but its system/vendor images are missing."
      if ! clean_reset_waydroid; then
        return 1
      fi
    fi
    initialize_android_images "$version" "$variant"
  fi

  if [ -t 0 ]; then
    if ! read -r -p "Run the health check and apply safe fixes now? [Y/n] " answer; then
      echo "Health check skipped."
      return 0
    fi
    case "$answer" in
      [nN]*) echo "Health check skipped." ;;
      *) doctor --fix ;;
    esac
  else
    echo "Run '$SCRIPT_NAME doctor --fix' to check health and apply safe fixes."
  fi
}
