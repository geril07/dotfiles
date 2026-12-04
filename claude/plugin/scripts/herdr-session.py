#!/usr/bin/env python3
"""Report a named Claude profile session to Herdr with a profile-aware resume."""

import json
import os
from pathlib import Path
import re
import socket
import sys
import time

SOURCES = {"startup", "resume", "clear", "compact", "fork"}
PROFILE_NAME = re.compile(r"[A-Za-z0-9_-]+")
ATTEMPTS = 10
DELAY = 0.1


def main() -> None:
    if os.environ.get("HERDR_ENV") != "1":
        return
    pane = os.environ.get("HERDR_PANE_ID")
    sock = os.environ.get("HERDR_SOCKET_PATH")
    config = os.environ.get("CLAUDE_CONFIG_DIR")
    if not (pane and sock and config):
        return
    if Path(config).resolve() == (Path.home() / ".claude").resolve():
        return
    if any(ch in config for ch in "'\n\r\0"):
        return

    try:
        payload = json.load(sys.stdin)
    except (ValueError, OSError):
        return
    if payload.get("hook_event_name") != "SessionStart":
        return
    if payload.get("agent_id"):
        return
    source = payload.get("source")
    if source not in SOURCES:
        return
    session = payload.get("session_id")
    if not isinstance(session, str) or not session:
        return

    profiles = Path.home() / ".claude-profiles"
    config_path = Path(config).expanduser()
    if config_path.parent == profiles and PROFILE_NAME.fullmatch(config_path.name):
        resume = ["ca", config_path.name, "claude", "--resume", session]
    else:
        resume = [
            "env",
            f"CLAUDE_CONFIG_DIR={config}",
            "claude",
            "--resume",
            session,
        ]

    request = {
        "id": f"plugin:my:herdr:{time.time_ns()}",
        "method": "pane.report_agent_session",
        "params": {
            "pane_id": pane,
            "source": "herdr:claude",
            "agent": "claude",
            "seq": 0,
            "agent_session_id": session,
            "session_start_source": source,
            "resume_argv": resume,
        },
    }

    for _ in range(ATTEMPTS):
        request["params"]["seq"] = time.time_ns()
        try:
            client = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            client.settimeout(0.5)
            client.connect(sock)
            client.sendall((json.dumps(request) + "\n").encode())
            reply = json.loads(client.recv(4096).decode())
            client.close()
        except (OSError, ValueError):
            time.sleep(DELAY)
            continue
        if reply.get("error", {}).get("code") == "resume_not_accepted":
            time.sleep(DELAY)  # Herdr has not detected the Claude process yet.
            continue
        return


if __name__ == "__main__":
    main()
