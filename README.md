# omarchy-vimified

Keyboard driven navigation for Omarchy and Hyprland: Vim style `SUPER + H/J/K/L`, modal submaps, and a native Quickshell Which Key HUD. The HUD follows Omarchy's theme and has an empty input mask, so it does not take focus or pointer input.

## Quick path

Install from a checkout with `./install.sh`, or enable the plugin with Omarchy's plugin manager. The installer hooks the Lua entry point into Hyprland and copies the plugin to `~/.config/omarchy/plugins/omarchy-vimified`.

Use `ALT + ENTER` for the hub, then `ALT + S` for System or `ALT + V` for Monitors. In Monitors, `H/J/K/L` focuses the monitor in that direction and `Shift + H/J/K/L` moves the active window there. The window move uses Omarchy's monitor workspace helper when available. To move the built in System `Files` action from `f` to free key `1`:

```sh
omarchy-vimified list System --json
omarchy-vimified move System Files 1        # preview only; prints JSON
omarchy-vimified move System Files 1 --apply
hyprctl reload                               # apply bindings to the running compositor
omarchy-vimified restore System Files        # preview restore
omarchy-vimified restore System Files --apply
hyprctl reload
```

`move` and `restore` recheck collisions on apply. A conflict exits with status 3 and a short explanation. Key overrides are data in `~/.config/omarchy/omarchy-vimified-overrides.json`; the editor writes through a temporary file and rename. It also updates `omarchy-vimified-actions.json`, which the HUD watches for the effective key. The CLI does not claim that Hyprland reloaded: reload it explicitly after apply or restore.

## CLI

```sh
omarchy-vimified list                 # human-readable inventory
omarchy-vimified list System          # human-readable filter by submap
omarchy-vimified list --json          # stable JSON inventory
omarchy-vimified list System --json   # JSON filter by submap
omarchy-vimified move System Files 1  # preview a move
omarchy-vimified move System Files 1 --apply
omarchy-vimified restore System Files
omarchy-vimified restore System Files --apply
```

The inventory is derived by loading standard declarations in explicit inspection mode with mock compositor adapters. Inspection skips both personal Lua configuration paths, navigation setup, catalog writes, and reloads. The installed `~/.local/bin/omarchy-vimified` resolves the plugin at `~/.config/omarchy/plugins/omarchy-vimified`; a checkout invocation resolves its sibling `lua` directory. It reports `kind: "command"` for string-command `submap_cmd` actions and `kind: "imperative"` for function actions. Only string-command actions in a submap can be edited. Direct `hl.bind` registrations within a submap are captured for collision checks, but remain non-editable. Global binds and arbitrary behavior outside these declarations cannot be inferred. Editable keys are one ASCII letter or digit. Reserved control keys (`Escape`, `Return`, `Tab`, and `Space`) and collisions with declared or direct bindings in the same submap are rejected.

## MCP server

The optional stdio MCP adapter exposes five tools: `list_actions`, `preview_move`, `preview_restore`, `apply_move`, and `apply_restore`. Run it with the absolute path to `bin/omarchy-vimified-mcp` in this checkout, or with the installed plugin path `~/.config/omarchy/plugins/omarchy-vimified/bin/omarchy-vimified-mcp`. The installer copies the complete plugin directory; no extra `~/.local/bin` installation is needed for the adapter. Configure your MCP client to launch that path directly. See [local MCP setup](docs/MCP.md) for a Codex example. Preview tools make no writes; apply tools update the user's override and HUD catalog. Reload Hyprland separately after applying a key change.

`list --json` emits JSON with `schema_version: 1` and an `actions` array. Each row has `submap`, `action_id`, `key`, `label`, and `kind`; nullable submaps are reported as `null`. Treat `action_id` as the current declaration's CLI selector, and re-run `list` after plugin updates. Invalid actions/arguments exit 2; collisions and reserved keys exit 3.

## Settings panel

Open the native panel with `omarchy-vimified settings`. Search by action, map, or key, then select a shortcut and choose **Preview move** or **Preview restore**. The panel displays conflicts and enables **Apply** only after a successful preview. After saving, run `hyprctl reload` to activate the changed binding.

The settings panel and MCP use the same CLI. The standard HUD and settings panel ship with English labels.

## Runtime and HUD

```text
Hyprland bindings.lua
  └─ lua/init.lua → lua/core.lua + lua/submaps.lua
       ├─ built in submap declarations (`submap_cmd`)
       ├─ JSON key overrides → effective Hyprland binds
       └─ action catalog JSON → VimifiedOverlay.qml → HudCard.qml
```

The Lua runtime owns action behavior and collision checks. The HUD's static model supplies presentation metadata (icons, titles, and tags); a runtime-generated action catalog supplies action labels and effective keys for built in submaps. User declarative submaps still publish their metadata to `~/.config/omarchy/submaps.json`. Existing `~/.config/hypr/omarchy-vimified-custom.lua` remains supported and is loaded by the runtime; the CLI deliberately does not parse or evaluate it.

## Custom submaps

For declarative entries, create `~/.config/hypr/omarchy-vimified-config.lua` using the format in [`lua/config.lua.example`](lua/config.lua.example). For advanced handlers and functions, use `~/.config/hypr/omarchy-vimified-custom.lua` and [`lua/custom.lua.example`](lua/custom.lua.example). These are Lua programs trusted by Hyprland at startup. The key editor never writes to them or interpolates user input into evaluated Lua.

Apply operations serialize through a lock directory and write the override data atomically before reporting success. If an interrupted process leaves a `.lock` directory, remove it only after confirming no CLI operation is running. The CLI updates the HUD action catalog but does not reload Hyprland; run `hyprctl reload` after apply or restore. The catalog is an overlay keyed by action id: it changes only each matching key while preserving static labels, direct-binding help, and custom HUD payloads.

The CLI collision view covers standard declarative actions and direct `hl.bind` keys registered inside standard submaps. It cannot infer arbitrary bindings from custom Lua or other Hyprland configuration; check those files before choosing a key.

## Development checks

```sh
./tests/verify.sh
./tests/cli_e2e.sh
python3 tests/mcp_stdio_e2e.py
git diff --check
```

The e2e test uses a temporary `HOME`; it does not read or change the current user's Omarchy configuration. The verification script uses the project's Lua mock tests, manifest validator, optional `qmllint`, and Node model checks.

## Uninstall

Run `~/.config/omarchy/plugins/omarchy-vimified/uninstall.sh`. The script removes the plugin loader and deployed plugin directory. Back up custom Lua, declarative config, and override JSON first if you want to keep them; uninstall does not manage those personal files.

## License

MIT. See [`LICENSE`](LICENSE).
