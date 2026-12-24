function configure_permissions() {
  local rule user
  user=${SUDO_USER:-${USER:-}}
  if [[ ! $user =~ ^[a-z_][a-z0-9_-]*[$]?$ ]]; then
    echo "❌ Cannot determine a safe local username for the Waydroid permission rule"
    return 1
  fi
  if ! command -v polkitd >/dev/null 2>&1 && [[ ! -d /etc/polkit-1/rules.d ]]; then
    echo "❌ polkit is not installed; install polkit before configuring passwordless Waydroid control"
    return 1
  fi

  rule=$(mktemp)
  trap 'rm -f -- "$rule"' RETURN
  cat > "$rule" <<EOF
polkit.addRule(function(action, subject) {
  if (action.id == "org.freedesktop.systemd1.manage-units" &&
      action.lookup("unit") == "waydroid-container.service" &&
      ["start", "stop", "restart"].indexOf(action.lookup("verb")) >= 0 &&
      subject.user == "$user" && subject.local && subject.active) {
    return polkit.Result.YES;
  }
});
EOF

  if ! sudo install -o root -g root -m 0644 "$rule" /etc/polkit-1/rules.d/50-onedroid.rules; then
    echo "❌ Could not install the Waydroid polkit rule"
    return 1
  fi
  printf '%s\n' "$user" > "$rule"
  if ! sudo install -D -o root -g root -m 0644 "$rule" /var/lib/onedroid/permissions-user; then
    echo "❌ Rule installed, but could not record its owner for doctor"
    return 1
  fi
  echo "✅ Passwordless Waydroid start/stop enabled for active local user $user"
}
