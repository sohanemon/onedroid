function waydroid_user_data_dir() {
  local data_home=${XDG_DATA_HOME:-$HOME/.local/share}
  if [[ $data_home != /* ]]; then
    echo "❌ XDG_DATA_HOME must be an absolute path" >&2
    return 1
  fi
  data_home=$(realpath -m -- "$data_home") || return 1
  printf '%s/waydroid/data\n' "$data_home"
}

function clean_reset_waydroid() {
  local answer user_data_dir user_state_dir
  user_data_dir=$(waydroid_user_data_dir) || return 1
  user_state_dir=${user_data_dir%/data}
  if [[ -L /var/lib/waydroid || -L $user_state_dir || -L $user_data_dir ]]; then
    echo "❌ Waydroid data path is a symlink; refusing to delete it"
    return 1
  fi
  if [[ ! -e /var/lib/waydroid && ! -e $user_state_dir ]]; then
    echo "No Waydroid installation or user data found; nothing to erase."
    return 0
  fi
  if [ ! -t 0 ] || ! read -r -p "Type RESET to erase all Waydroid apps, data, and system images: " answer || [[ $answer != RESET ]]; then
    echo "Waydroid reset cancelled; existing data is unchanged."
    return 1
  fi
  if ! stop_waydroid; then
    echo "❌ Could not stop Waydroid; refusing to remove its data"
    return 1
  fi
  if ! command -v findmnt >/dev/null 2>&1; then
    echo "❌ findmnt is unavailable; refusing to remove potentially mounted images"
    return 1
  fi
  if findmnt -rn -o TARGET | grep -q '^/var/lib/waydroid\(/\|$\)'; then
    echo "❌ Waydroid images are still mounted; refusing to delete data"
    return 1
  fi
  if ! sudo rm -rf -- /var/lib/waydroid; then
    echo "❌ Could not remove the old Waydroid data"
    return 1
  fi
  if ! sudo rm -rf -- "$user_state_dir"; then
    echo "❌ Could not remove the Waydroid user data"
    return 1
  fi
}

function clean_download_cache() {
  local cache_home=${XDG_CACHE_HOME:-$HOME/.cache}
  local cache size native_cache=/var/lib/waydroid/cache_http found=0
  local -a caches
  if [[ $cache_home != /* ]]; then
    echo "❌ XDG_CACHE_HOME must be an absolute path"
    return 1
  fi
  cache_home=$(realpath -m -- "$cache_home") || return 1
  caches=("$cache_home/onedroid" "$cache_home/oneman-waydroid")

  for cache in "${caches[@]}"; do
    if [[ -L $cache ]]; then
      echo "❌ Wrapper cache is a symlink; refusing to remove it"
      return 1
    fi
    if [ -d "$cache" ]; then
      found=1
      size=$(du -sh "$cache" 2>/dev/null | awk 'NR == 1 {print $1}')
      if ! rm -rf -- "$cache"; then
        echo "❌ Could not remove wrapper cache: $cache"
        return 1
      fi
      echo "Removed Onedroid downloads and temporary files ($size)."
    fi
  done
  if (( ! found )); then
    echo "No Onedroid download cache found."
  fi

  if [ -L $native_cache ]; then
    echo "Waydroid HTTP cache is a symlink; left unchanged."
  elif [ -d "$native_cache" ]; then
    if ! command -v systemctl >/dev/null 2>&1 || systemctl is-active -q waydroid-container.service; then
      echo "Waydroid HTTP cache left in place while its container service is active."
    elif ! sudo -v; then
      echo "Waydroid HTTP cache left in place; sudo authorization unavailable."
    else
      size=$(sudo du -sh "$native_cache" 2>/dev/null | awk 'NR == 1 {print $1}')
      if sudo rm -rf -- "$native_cache"; then
        echo "Removed Waydroid HTTP cache ($size)."
      else
        echo "❌ Could not remove the Waydroid HTTP cache"
        return 1
      fi
    fi
  fi
}

function clean_apps() {
  local answer user_data_dir user_state_dir size
  if [ ! -t 0 ] || ! read -r -p "Type APPS to erase Android apps and user data (keep system images): " answer || [[ $answer != APPS ]]; then
    echo "App/data cleanup cancelled; existing data is unchanged."
    return 1
  fi
  user_data_dir=$(waydroid_user_data_dir) || return 1
  user_state_dir=${user_data_dir%/data}
  if [[ -L $user_state_dir || -L $user_data_dir ]]; then
    echo "❌ Waydroid user-data path is a symlink; refusing to delete it"
    return 1
  fi
  if ! stop_waydroid; then
    echo "❌ Could not stop Waydroid; refusing to remove app data"
    return 1
  fi
  if ! command -v findmnt >/dev/null 2>&1 ||
     findmnt -rn -o TARGET | grep -q '^/var/lib/waydroid/rootfs/data\(/\|$\)'; then
    echo "❌ Waydroid user data may still be mounted; refusing to remove it"
    return 1
  fi
  if [ -d "$user_data_dir" ]; then
    if ! sudo -v; then
      echo "❌ App/data cleanup needs sudo authorization; nothing was removed"
      return 1
    fi
    size=$(sudo du -sh "$user_data_dir" 2>/dev/null | awk 'NR == 1 {print $1}')
    if ! sudo find "$user_data_dir" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +; then
      echo "❌ Could not remove Android apps and user data"
      return 1
    fi
    echo "Removed Android apps and user data ($size); system images were kept."
  else
    echo "No Android user data found; system images were kept."
  fi
  clean_download_cache
}

function clean_waydroid() {
  case ${1:-} in
    "") clean_download_cache ;;
    --apps) clean_apps ;;
    --all)
      if clean_reset_waydroid; then
        clean_download_cache
        echo "Waydroid full cleanup complete."
      else
        return 1
      fi
      ;;
    *)
      echo "Usage: $SCRIPT_NAME clean [--apps|--all]"
      return 2
      ;;
  esac
}
