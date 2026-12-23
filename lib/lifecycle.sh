function launch_waydroid_ui() {
  if ! hyprctl monitors -j | jq -e 'any(.[]; .specialWorkspace.name == "special:waydroid")' >/dev/null; then
    hyprctl dispatch 'hl.dsp.workspace.toggle_special("waydroid")'
  fi
  setsid waydroid show-full-ui >/dev/null 2>&1 </dev/null &
}

function start_waydroid() {
  if waydroid status | grep -qE '^Session:[[:space:]]+RUNNING'; then
    echo "📱 Waydroid session already running, showing UI..."
    launch_waydroid_ui
    echo "✅ Waydroid UI launch requested"
    return
  fi

  echo "🚀 Starting Waydroid container..."
  if ! systemctl start waydroid-container.service; then
    echo "❌ Could not start Waydroid without authentication. Run '$SCRIPT_NAME setup-permissions' once to grant this user access."
    return 1
  fi

  echo "🪟 Launching Waydroid UI..."
  launch_waydroid_ui
  echo "✅ Waydroid UI launch requested"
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
