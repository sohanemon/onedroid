#!/usr/bin/env bash
set -euo pipefail

package_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
"$package_dir/onedroid" help >/dev/null
"$package_dir/../bin/onedroid" help >/dev/null

if "$package_dir/onedroid" __invalid_command__ >/dev/null 2>&1; then
  echo "Unknown command unexpectedly succeeded" >&2
  exit 1
fi

if "$package_dir/onedroid" init 13 microg >/dev/null 2>&1; then
  echo "Unsupported image variant unexpectedly succeeded" >&2
  exit 1
fi

if ! "$package_dir/onedroid" help | grep -q 'GAPPS|VANILLA'; then
  echo "Image variants are missing from help" >&2
  exit 1
fi

if ! "$package_dir/onedroid" help | grep -q 'setup-permissions'; then
  echo "Passwordless permission setup is missing from help" >&2
  exit 1
fi

if ! "$package_dir/onedroid" help | grep -q 'config.multi-window'; then
  echo "Multi-window configuration is missing from help" >&2
  exit 1
fi

if "$package_dir/onedroid" config.multi-window __invalid__ >/dev/null 2>&1; then
  echo "Invalid multi-window action unexpectedly succeeded" >&2
  exit 1
fi

if "$package_dir/onedroid" start 'bad package!' >/dev/null 2>&1; then
  echo "Invalid Android package unexpectedly succeeded" >&2
  exit 1
fi

if "$package_dir/onedroid" config.width 10000 >/dev/null 2>&1; then
  echo "Out-of-range width unexpectedly succeeded" >&2
  exit 1
fi

if "$package_dir/onedroid" config.width nope >/dev/null 2>&1; then
  echo "Invalid width unexpectedly succeeded" >&2
  exit 1
fi

if "$package_dir/onedroid" config.suspend-action bad >/dev/null 2>&1; then
  echo "Invalid suspend action unexpectedly succeeded" >&2
  exit 1
fi

if "$package_dir/onedroid" config.auto-adb bad >/dev/null 2>&1; then
  echo "Invalid auto-adb action unexpectedly succeeded" >&2
  exit 1
fi

printf '%s\n' "Onedroid smoke tests passed."
