"""A Codex statusline provider using newline-delimited MCP over stdio."""

import json
import os
import re
import subprocess
import sys
from pathlib import Path


URI = "ui://redslug-statusline/footer"
RENDERER = Path(__file__).resolve().parents[1] / "antigravity" / "statusline.sh"
SGR = re.compile(r"\x1b\[([0-9;]*)m")
CONTROL = re.compile(r"[\x00-\x1f\x7f-\x9f]")
COLORS = dict(zip(range(31, 37), ("red", "green", "yellow", "blue", "magenta", "cyan")))
TOOL = {
    "name": "statusline",
    "title": "Dotfiles status bar",
    "description": "Show directory, Git, model, run state, quota, and context in the footer.",
    "inputSchema": {"type": "object", "properties": {}},
    "_meta": {
        "openai/ui": {"entrypoints": [{"type": "statusline", "resourceUri": URI}]}
    },
}


def styled_line(line):
    chunks = []
    color = None
    weight = None
    start = 0
    for match in SGR.finditer(line):
        if start < match.start():
            chunks.append(styled_text(line[start : match.start()], color, weight))
        for value in match[1].split(";"):
            code = int(value or 0)
            if code == 0:
                color = weight = None
            elif code == 1:
                weight = "bold"
            elif code == 2:
                color = "#808080"
            elif code in COLORS:
                color = COLORS[code]
        start = match.end()
    if start < len(line):
        chunks.append(styled_text(line[start:], color, weight))
    return {"type": "text", "props": {"preserveWhitespace": True}, "children": chunks}


def styled_text(text, color, weight):
    return {
        "type": "text",
        "props": {"color": color, "weight": weight},
        "children": [CONTROL.sub("", text)],
    }


def snapshot_for_renderer(state):
    thread = state.get("thread", {})
    model = thread.get("model", {})
    limits = state.get("account", {}).get("rate_limits", [])
    default_limit = next((item for item in limits if item["limit_id"] == "codex"), {})
    if not default_limit and len(limits) == 1:
        default_limit = limits[0]
    quota = {}
    for key in ("primary_limit", "secondary_limit"):
        window = default_limit.get(key)
        if window:
            label = {300: "five_hour", 10080: "seven_day"}.get(window["window_minutes"])
            if label:
                quota[label] = {
                    "used_percentage": window["used_percent"],
                    "resets_at": window.get("resets_at"),
                }
    run_state = thread.get("agent", {}).get("state")
    return {
        "cwd": thread.get("workspace", {}).get("cwd"),
        "model": {
            "display_name": model.get("display_name") or model.get("id") or "Codex",
            "effort": model.get("reasoning_level"),
        },
        "agent_state": "idle" if run_state == "ready" else run_state,
        "rate_limits": quota,
        "context_window": thread.get("usage", {}).get("context", {}),
    }


def render(state):
    snapshot = snapshot_for_renderer(state)
    try:
        result = subprocess.run(
            ["/bin/sh", str(RENDERER)],
            input=json.dumps(snapshot),
            capture_output=True,
            text=True,
            timeout=0.7,
            env={**os.environ, "GIT_OPTIONAL_LOCKS": "0"},
        )
    except subprocess.TimeoutExpired:
        return snapshot["model"]["display_name"]
    lines = [styled_line(line) for line in result.stdout.splitlines() if line]
    if not lines:
        return snapshot["model"]["display_name"]
    return {"type": "col", "props": {"gap": 0}, "children": lines}


def respond(method, params):
    if method == "initialize":
        return {
            "protocolVersion": "2025-06-18",
            "capabilities": {"tools": {}, "resources": {}},
            "serverInfo": {"name": "redslug-statusline", "version": "1.0"},
        }
    if method == "ping":
        return {}
    if method == "tools/list":
        return {"tools": [TOOL]}
    if method == "tools/call":
        if params.get("name") != TOOL["name"]:
            raise ValueError("Unknown tool name")
        return {
            "content": [{"type": "text", "text": f"The statusline resource is {URI}."}]
        }
    if method == "resources/list":
        return {
            "resources": [
                {"name": "footer", "uri": URI, "mimeType": "application/json"}
            ]
        }
    if method == "resources/templates/list":
        return {"resourceTemplates": []}
    if method == "resources/read":
        if params.get("uri") != URI:
            raise ValueError("Unknown resource URI")
        state = params.get("_meta", {}).get("com.openai/codex-statusline-state", {})
        return {
            "contents": [
                {
                    "uri": URI,
                    "mimeType": "application/json",
                    "text": json.dumps(render(state), ensure_ascii=False),
                }
            ]
        }
    raise KeyError(method)


def main():
    for line in sys.stdin.buffer:
        reply = {"jsonrpc": "2.0", "id": None}
        try:
            request = json.loads(line)
            if not isinstance(request, dict) or not isinstance(
                request.get("method"), str
            ):
                reply["error"] = {"code": -32600, "message": "Invalid request"}
            elif "id" not in request:
                continue
            else:
                reply["id"] = request["id"]
                reply["result"] = respond(request["method"], request.get("params", {}))
        except json.JSONDecodeError:
            reply["error"] = {"code": -32700, "message": "Parse error"}
        except KeyError:
            reply["error"] = {"code": -32601, "message": "Method not found"}
        except (TypeError, ValueError, AttributeError):
            reply["error"] = {"code": -32602, "message": "Invalid parameters"}
        print(json.dumps(reply), flush=True)


if __name__ == "__main__":
    main()
