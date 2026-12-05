#!/usr/bin/python3
"""Claude Code hook for KeyNotch: records only the state of each session.

Prompt text, tool names, tool arguments and paths are never written anywhere.
It prints nothing and always exits 0, so it can never block or answer a request.
"""
import hashlib
import json
import os
import sys
import tempfile
import time

STATES = {
    "UserPromptSubmit": "working",
    "PreToolUse": "working",
    "PostToolUse": "working",
    "PermissionRequest": "permission",
    "Stop": "done",
    "SessionEnd": None,
}


def main():
    data = json.load(sys.stdin)
    event = data.get("hook_event_name")
    session = data.get("session_id")
    if event not in STATES or not isinstance(session, str):
        return
    folder = os.path.expanduser("~/.keynotch/agents")
    os.makedirs(folder, mode=0o700, exist_ok=True)
    path = os.path.join(folder, hashlib.sha256(session.encode()).hexdigest()[:16] + ".json")
    state = STATES[event]
    if state is None:
        if os.path.exists(path):
            os.remove(path)
        return
    now = time.time()
    started = now
    try:
        with open(path) as old:
            previous = json.load(old)
        if event != "UserPromptSubmit":
            started = previous.get("started", now)
    except (OSError, ValueError):
        pass
    handle, temp = tempfile.mkstemp(dir=folder, suffix=".tmp")  # mode 0600
    with os.fdopen(handle, "w") as out:
        json.dump({"state": state, "at": now, "started": started}, out)
    os.replace(temp, path)


try:
    main()
except Exception:
    pass
sys.exit(0)
