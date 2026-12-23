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

printf '%s\n' "Onedroid smoke tests passed."
