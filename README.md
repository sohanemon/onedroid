# Onedroid

A Bash CLI for managing Waydroid on Arch-based Linux with systemd and Hyprland. This folder is self-contained: the executable loads adjacent `lib/` files and can be run here or copied to another matching machine.

## Requirements

- Arch-based Linux, Waydroid, systemd, and a Wayland session under Hyprland
- Bash, `sudo` (one-time permission setup and initialization), polkit, `systemctl`, `hyprctl`, `jq`, `curl`, `python3`, `ip`, `sha256sum`, `realpath`, and `setsid`
- `python-gbinder` for Waydroid startup; UFW is optional

## Structure

- `onedroid` is the CLI entrypoint and command dispatcher.
- `lib/common.sh` contains shared settings and Waydroid status helpers.
- `lib/init.sh` selects, verifies, and installs Android images.
- `lib/cleanup.sh` handles cache cleanup and destructive reset levels.
- `lib/lifecycle.sh` starts/stops Waydroid and opens its UI.
- `lib/network.sh` contains UFW checks and repairs.
- `lib/doctor.sh` runs the health report and optional safe repairs.
- `lib/config.sh` reads and updates Waydroid configuration properties.
- `tests/smoke.sh` checks direct and symlinked entrypoints without changing Waydroid state.

## Usage

Run `./onedroid help` from this directory. In this dotfiles repository, `system/bin/onedroid` is the PATH entrypoint deployed by mise.

| Command | Purpose |
| --- | --- |
| `onedroid init [13|16|17] [GAPPS|VANILLA]` | Initialize Android; choose missing options interactively. Switching Android version or image variant requires a confirmed clean reset. |
| `onedroid start [PACKAGE]` | Start the container and show the UI on the Waydroid special workspace, or launch a single Android app package. |
| `onedroid ls` / `onedroid list` | List installed Android apps. Requires a running Waydroid session. |
| `onedroid config` | Show current Waydroid configuration and settings from `/var/lib/waydroid/waydroid.cfg`. |
| `onedroid config.multi-window [enable|disable|status]` | Enable or disable per-app windows by setting `persist.waydroid.multi_windows`. Restart Waydroid to apply changes. |
| `onedroid config.width` / `config.height` / `config.width-padding` / `config.height-padding` `[0-9999|reset|status]` | Set, reset, or inspect display override properties in `/var/lib/waydroid/waydroid.cfg`. Restart Waydroid to apply changes. |
| `onedroid config.suspend-action [freeze|stop|status]` | Configure whether Waydroid freezes or stops on suspend. Restart Waydroid to apply changes. |
| `onedroid config.auto-adb [enable|disable|status]` | Configure Waydroid's `auto_adb` setting. Restart Waydroid to apply changes. |
| `onedroid stop` | Stop the session and container. |
| `onedroid setup-permissions` | Install a polkit rule allowing this active local user to start/stop only the Waydroid container without sudo. Requires administrator authentication once. |
| `onedroid doctor [--fix]` | Check health and passwordless start/stop setup; `--fix` applies safe UFW repairs. |
| `onedroid fix-network` | Add the required UFW rules if UFW is active. |
| `onedroid clean` | Remove Onedroid downloads and temporary files. |
| `onedroid clean --apps` | Remove Android apps and user data while keeping system images; requires typing `APPS`. |
| `onedroid clean --all` | Remove apps, user data, and system images; requires typing `RESET`. |

`setup-permissions` installs a narrowly scoped polkit rule for `waydroid-container.service`; it does not grant permission to control other system services. Run it once with administrator authentication, then `start` and `stop` use systemctl directly without sudo. `clean --all` does not uninstall the host Waydroid package. If no Waydroid data exists, it skips the destructive confirmation.

## Configuration

Run `onedroid config` to print current Android, image, display, suspend, ADB, and multi-window settings. The `config.*` commands update `/var/lib/waydroid/waydroid.cfg` with a narrow sudo prompt and remind you to restart Waydroid when it is running. The numeric display properties accept `0-9999`; `reset` removes an override so Waydroid uses its default.

Enable per-app windows with `onedroid config.multi-window enable`, then restart with `onedroid stop && onedroid start`. Launch apps individually with `onedroid start com.android.settings` or any package shown by `onedroid ls`.

## Android channels

- Android 13 uses the standard Waydroid OTA channel and supports both variants.
- Android 16 and 17 use Waydroid-ATV channels; choose `GAPPS` (Google apps) or `VANILLA` (no Google apps).
- Android 16's pinned compatibility fallback is GAPPS-only; VANILLA uses the selected OTA channel.
- No official rooted image variant is offered. WayDroid-ATV's Android 17 release notes mention Magisk/KernelSU compatibility, but Onedroid does not install a root manager.
- Downloads are HTTPS-only and SHA-256 verified before initialization.

## Checks

Run the safe command-entry smoke test with `bash tests/smoke.sh`. It checks help, invalid-argument rejection, and configuration usage without changing Waydroid state. The repository validation used `bash -n` on each Bash file and `shellcheck -s bash -e SC1090,SC2034` (the suppressions cover dynamic module loading and globals shared across modules).
