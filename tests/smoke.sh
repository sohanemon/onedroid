#!/usr/bin/env bash
set -euo pipefail

package_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
"$package_dir/onedroid" help >/dev/null
"$package_dir/../bin/onedroid" help >/dev/null

if "$package_dir/onedroid" __invalid_command__ >/dev/null 2>&1; then
  echo "Unknown command unexpectedly succeeded" >&2
  exit 1
fi

printf '%s\n' "Onedroid smoke tests passed."
