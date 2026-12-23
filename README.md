# Onedroid

A Bash CLI for managing Waydroid on Arch-based Linux with systemd and Hyprland. This folder is self-contained: the executable loads adjacent `lib/` files and can be run here or copied to another matching machine.

## Requirements

- Arch-based Linux, Waydroid, systemd, and a Wayland session under Hyprland
- Bash, `sudo`, `systemctl`, `hyprctl`, `jq`, `curl`, `python3`, `ip`, `sha256sum`, `realpath`, and `setsid`
- `python-gbinder` for Waydroid startup; UFW is optional

## Structure

- `onedroid` is the CLI entrypoint and command dispatcher.
- `lib/common.sh` contains shared settings and Waydroid status helpers.
- `lib/init.sh` selects, verifies, and installs Android images.
- `lib/cleanup.sh` handles cache cleanup and destructive reset levels.
- `lib/lifecycle.sh` starts/stops Waydroid and opens its UI.
- `lib/network.sh` contains UFW checks and repairs.
- `lib/doctor.sh` runs the health report and optional safe repairs.
- `tests/smoke.sh` checks direct and symlinked entrypoints without changing Waydroid state.

## Usage

Run `./onedroid help` from this directory. In this dotfiles repository, `system/bin/onedroid` is the PATH entrypoint deployed by mise.

| Command | Purpose |
| --- | --- |
| `onedroid init [13|16|17]` | Initialize Android; choose a version interactively when omitted. Switching versions requires a confirmed clean reset. |
| `onedroid start` | Start the container and show the UI on the Waydroid special workspace. |
| `onedroid stop` | Stop the session and container. |
| `onedroid doctor [--fix]` | Check health; `--fix` applies safe UFW repairs. |
| `onedroid fix-network` | Add the required UFW rules if UFW is active. |
| `onedroid clean` | Remove Onedroid downloads and temporary files. |
| `onedroid clean --apps` | Remove Android apps and user data while keeping system images; requires typing `APPS`. |
| `onedroid clean --all` | Remove apps, user data, and system images; requires typing `RESET`. |

`clean --all` does not uninstall the host Waydroid package. If no Waydroid data exists, it skips the destructive confirmation.

## Android channels

- Android 13 uses the standard Waydroid OTA channel.
- Android 16 and 17 use the Waydroid-ATV channels; images are installed as GAPPS builds.
- Downloads are HTTPS-only and SHA-256 verified before initialization.

## Checks

Run the safe command-entry smoke test with `bash tests/smoke.sh`. The repository validation used `bash -n` on each Bash file and `shellcheck -s bash -e SC1090,SC2034` (the suppressions cover dynamic module loading and globals shared across modules).
