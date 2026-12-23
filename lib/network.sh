function ufw_rule_exists() {
  local rule=$1
  sudo ufw show added | awk -v rule="ufw $rule" '$0 == rule || index($0, rule " comment ") == 1' | grep -q .
}

function fix_network() {
  local status spec conflict action rest prefix
  local -a rules=(
    "allow in on waydroid0 to any port 67 proto udp"
    "allow in on waydroid0 to any port 53"
    "route allow in on waydroid0"
    "route allow out on waydroid0"
  )

  if ! command -v ufw >/dev/null 2>&1; then
    echo "❌ UFW is not installed; no UFW rules were changed"
    return 1
  fi
  if ! sudo -v; then
    echo "❌ UFW repair needs sudo authorization"
    return 1
  fi
  if ! status=$(sudo ufw status 2>/dev/null); then
    echo "❌ Could not read UFW status; no firewall rules were changed"
    return 1
  fi
  if ! grep -q '^Status: active' <<< "$status"; then
    echo "✅ UFW is inactive; no Waydroid firewall rules are needed"
    return 0
  fi

  for spec in "${rules[@]}"; do
    if [[ $spec == route\ * ]]; then
      prefix="route"
      rest=${spec#route allow}
    else
      prefix=
      rest=${spec#allow}
    fi
    for action in deny reject limit; do
      conflict="${prefix:+$prefix }$action$rest"
      if ufw_rule_exists "$conflict"; then
        echo "❌ Existing UFW rule '$conflict' conflicts; left it unchanged"
        return 1
      fi
    done
  done

  for spec in "${rules[@]}"; do
    if ufw_rule_exists "$spec"; then
      echo "✅ UFW rule already exists: $spec"
      continue
    fi
    local -a args
    read -r -a args <<< "$spec"
    sudo ufw "${args[@]}"
    echo "✅ Added UFW rule: $spec"
  done
}
