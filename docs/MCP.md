# Local MCP server

`bin/omarchy-vimified-mcp` exposes the existing `omarchy-vimified` CLI over the MCP stdio JSON-RPC transport. It uses Python 3's standard library and Lua; it does not provide arbitrary command execution.

The server resolves the CLI beside itself in a development checkout, or from `~/.config/omarchy/plugins/omarchy-vimified/bin/omarchy-vimified` when installed. Keep the adapter in the repository's `bin` directory for development. For an installed setup, place it at `~/.local/bin/omarchy-vimified-mcp` and keep the plugin installed in the standard Omarchy plugin directory.

Add this server to Codex configuration (`~/.codex/config.toml`):

```toml
[mcp_servers.omarchy_vimified]
command = "/home/YOUR_USER/.local/bin/omarchy-vimified-mcp"
```

In a development checkout, use the absolute path to `bin/omarchy-vimified-mcp`. Codex starts the process and communicates with it over stdin/stdout. Server diagnostics go to stderr; stdout is reserved for JSON-RPC messages.

Available tools:

- `list_actions`: list all actions, optionally filtered by `submap`.
- `preview_move`: inspect a proposed move without writing configuration.
- `preview_restore`: inspect a proposed restore without writing configuration.
- `apply_move`: explicitly write a key override and HUD catalog update.
- `apply_restore`: explicitly restore the declared key and update the catalog.

Move and restore changes do not reload Hyprland. Reload it explicitly after applying a change.

Run the isolated integration test with:

```sh
python3 tests/mcp_stdio_e2e.py
```
