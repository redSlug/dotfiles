"""Enable the dotfiles status bar in the Codex user config."""

import json
import shutil
import subprocess
import sys
from pathlib import Path


STATUS_LINE = [
    "current-dir",
    "git-branch",
    "branch-changes",
    "model-with-reasoning",
    "run-state",
    "five-hour-limit",
    "weekly-limit",
    "context-used",
]
SERVER_NAME = "redslug_statusline"


def send(server, message):
    print(json.dumps(message), file=server.stdin, flush=True)


def request(server, request_id, method, params):
    send(server, {"id": request_id, "method": method, "params": params})
    for line in server.stdout:
        response = json.loads(line)
        if response.get("id") == request_id:
            if "error" in response:
                raise SystemExit(response["error"]["message"])
            return response["result"]
    raise SystemExit(f"Codex App Server closed before answering {method}")


def main():
    codex = shutil.which("codex")
    if codex is None:
        return

    with subprocess.Popen(
        [codex, "app-server"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        text=True,
    ) as server:
        try:
            request(server, 1, "initialize", {
                "clientInfo": {"name": "redslug-dotfiles", "version": "1"},
            })
            send(server, {"method": "initialized"})
            settings = {
                "tui.status_line": STATUS_LINE,
                "tui.status_line_use_colors": True,
                "features.tui_extensions_statusline": True,
                f"mcp_servers.{SERVER_NAME}": {
                    "command": shutil.which("python3") or sys.executable,
                    "args": [str(Path(__file__).resolve().with_name("statusline.py"))],
                },
                "tui.status_line_provider": {"server": SERVER_NAME, "tool": "statusline"},
            }
            result = request(server, 2, "config/batchWrite", {
                "edits": [
                    {"keyPath": key, "value": value, "mergeStrategy": "upsert"}
                    for key, value in settings.items()
                ],
            })
            if result["status"] == "okOverridden":
                print(result["overriddenMetadata"]["message"])
        finally:
            server.stdin.close()


if __name__ == "__main__":
    main()
