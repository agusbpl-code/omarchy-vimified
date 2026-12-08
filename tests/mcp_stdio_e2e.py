#!/usr/bin/env python3
"""Subprocess integration test for the local stdio MCP server."""

import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parent.parent
SERVER = ROOT / "bin/omarchy-vimified-mcp"


class Client:
    def __init__(self, env):
        self.process = subprocess.Popen([str(SERVER)], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                        stderr=subprocess.PIPE, text=True, env=env)
        self.counter = 0

    def request(self, method, params=None):
        self.counter += 1
        request_id = self.counter
        payload = {"jsonrpc": "2.0", "id": request_id, "method": method, "params": params or {}}
        self.process.stdin.write(json.dumps(payload) + "\n")
        self.process.stdin.flush()
        response = json.loads(self.process.stdout.readline())
        assert response["id"] == request_id, response
        assert "error" not in response, response
        return response["result"]

    def raw(self, payload):
        self.process.stdin.write(payload + "\n")
        self.process.stdin.flush()
        return json.loads(self.process.stdout.readline())

    def close(self):
        self.process.stdin.close()
        assert self.process.wait(timeout=5) == 0
        stderr = self.process.stderr.read()
        assert not stderr, stderr


def main():
    with tempfile.TemporaryDirectory(prefix="omarchy-vimified-mcp-") as temp:
        home = Path(temp)
        env = dict(os.environ, HOME=str(home))
        client = Client(env)
        init = client.request("initialize", {"protocolVersion": "legacy-codex", "capabilities": {}, "clientInfo": {"name": "test", "version": "1"}})
        assert init["serverInfo"]["name"] == "omarchy-vimified"
        assert init["protocolVersion"] == "2024-11-05"
        tools = client.request("tools/list")["tools"]
        assert {t["name"] for t in tools} == {"list_actions", "preview_move", "preview_restore", "apply_move", "apply_restore"}

        def call(name, arguments):
            return client.request("tools/call", {"name": name, "arguments": arguments})

        malformed = call("preview_move", {"submap": "System", "action_id": "Files", "key": 1})
        assert malformed["isError"] is True and malformed["structuredContent"]["code"] == "invalid_params"
        unknown = call("list_actions", {"surprise": "yes"})
        assert unknown["isError"] is True and unknown["structuredContent"]["code"] == "invalid_params"

        inventory = call("list_actions", {})["structuredContent"]["actions"]
        assert {action["submap"] for action in inventory} >= {"System", "NAV"}
        actions = call("list_actions", {"submap": "System"})["structuredContent"]["actions"]
        assert any(a["action_id"] == "Files" for a in actions)
        preview = call("preview_move", {"submap": "System", "action_id": "Files", "key": "1"})
        assert preview["structuredContent"]["preview"] is True
        assert not (home / ".config/omarchy/omarchy-vimified-overrides.json").exists()

        collision = call("preview_move", {"submap": "System", "action_id": "Files", "key": "s"})
        assert collision["isError"] is True
        assert collision["structuredContent"]["code"] == "collision"

        applied = call("apply_move", {"submap": "System", "action_id": "Files", "key": "1"})
        assert applied["structuredContent"]["preview"] is False
        listed = call("list_actions", {"submap": "System"})["structuredContent"]["actions"]
        assert next(a for a in listed if a["action_id"] == "Files")["key"] == "1"

        restored = call("apply_restore", {"submap": "System", "action_id": "Files"})
        assert restored["structuredContent"]["applied"] is True
        listed = call("list_actions", {"submap": "System"})["structuredContent"]["actions"]
        assert next(a for a in listed if a["action_id"] == "Files")["key"] == "f"
        client.close()

        # Parse errors carry JSON-RPC parse code; notifications produce no response.
        client = Client(env)
        parse_error = client.raw("{")
        assert parse_error["id"] is None and parse_error["error"]["code"] == -32700
        client.process.stdin.write(json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}) + "\n")
        client.process.stdin.flush()
        client.process.stdin.close()
        assert client.process.wait(timeout=5) == 0
        assert client.process.stdout.read() == ""
        assert client.process.stderr.read() == ""

        # Installed layout: standalone adapter and CLI resolve the plugin under HOME.
        plugin = home / ".config/omarchy/plugins/omarchy-vimified"
        (plugin / "bin").mkdir(parents=True)
        shutil.copytree(ROOT / "lua", plugin / "lua")
        shutil.copy2(ROOT / "bin/omarchy-vimified", plugin / "bin/omarchy-vimified")
        installed_adapter = home / ".local/bin/omarchy-vimified-mcp"
        installed_adapter.parent.mkdir(parents=True)
        shutil.copy2(SERVER, installed_adapter)
        client = Client(env)
        assert client.request("initialize", {"protocolVersion": "2024-11-05"})["serverInfo"]["name"] == "omarchy-vimified"
        installed_list = client.request("tools/call", {"name": "list_actions", "arguments": {"submap": "System"}})
        assert any(a["action_id"] == "Files" for a in installed_list["structuredContent"]["actions"])
        client.close()
    print("MCP stdio end-to-end passed")


if __name__ == "__main__":
    main()
