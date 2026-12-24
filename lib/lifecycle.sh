function launch_waydroid_ui() {
  if ! hyprctl monitors -j | jq -e 'any(.[]; .specialWorkspace.name == "special:waydroid")' >/dev/null; then
    hyprctl dispatch 'hl.dsp.workspace.toggle_special("waydroid")'
  fi
  setsid waydroid show-full-ui >/dev/null 2>&1 </dev/null &
}

function valid_android_package() {
  [[ $1 =~ ^[A-Za-z0-9_]+(\.[A-Za-z0-9_]+)*$ ]]
}

function launch_waydroid_app() {
  setsid waydroid app launch "$1" >/dev/null 2>&1 </dev/null &
}

function list_waydroid_apps() {
  if ! waydroid_session_running; then
    echo "❌ Waydroid session is not running; run '$SCRIPT_NAME start' first"
    return 1
  fi
  waydroid app list
}

function start_waydroid() {
  local package=${1:-}
  if [[ -n $package ]] && ! valid_android_package "$package"; then
    echo "❌ Invalid Android package name: $package"
    return 2
  fi

  if waydroid_session_running; then
    if [[ -n $package ]]; then
      echo "📱 Waydroid session already running, launching $package..."
      launch_waydroid_app "$package"
      echo "✅ App launch requested"
    else
      echo "📱 Waydroid session already running, showing UI..."
      launch_waydroid_ui
      echo "✅ Waydroid UI launch requested"
    fi
    return
  fi

  echo "🚀 Starting Waydroid container..."
  if ! systemctl start waydroid-container.service; then
    echo "❌ Could not start Waydroid without authentication. Run '$SCRIPT_NAME setup-permissions' once to grant this user access."
    return 1
  fi

  if [[ -n $package ]]; then
    echo "🪟 Launching $package..."
    launch_waydroid_app "$package"
    echo "✅ App launch requested"
  else
    echo "🪟 Launching Waydroid UI..."
    launch_waydroid_ui
    echo "✅ Waydroid UI launch requested"
  fi
}

function stop_waydroid() {
  if ! waydroid_initialized && ! systemctl is-active -q waydroid-container.service; then
    echo "Waydroid is not initialized or running; nothing to stop."
    return 0
  fi
  echo "🛑 Stopping Waydroid..."
  if waydroid_initialized; then
    waydroid session stop || true
  fi
  if ! systemctl stop waydroid-container.service; then
    echo "❌ Could not stop Waydroid without authentication. Run '$SCRIPT_NAME setup-permissions' once to grant this user access."
    return 1
  fi

  echo "✅ Waydroid stopped"
}
