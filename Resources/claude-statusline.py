#!/usr/bin/python3
"""Claude Code status line for KeyNotch.

Saves only the 5 hour and 7 day limit numbers to ~/.keynotch/claude-usage.json.
Nothing else from the status line input (paths, session, transcript) is kept.
"""
import json
import os
import sys
import tempfile
import time


def main():
    try:
        limits = json.load(sys.stdin).get("rate_limits") or {}
    except Exception:
        return
    saved, parts = {}, []
    for key, label in (("five_hour", "5j"), ("seven_day", "minggu")):
        window = limits.get(key) if isinstance(limits, dict) else None
        if not isinstance(window, dict):
            continue
        used, reset = window.get("used_percentage"), window.get("resets_at")
        if not isinstance(used, (int, float)):
            continue
        saved[key] = {"used_percentage": used}
        if isinstance(reset, (int, float)):
            saved[key]["resets_at"] = reset
        parts.append("%s sisa %d%%" % (label, round(max(0, min(100, 100 - used)))))
    if not saved:
        return
    saved["updated_at"] = int(time.time())
    folder = os.path.expanduser("~/.keynotch")
    try:
        os.makedirs(folder, mode=0o700, exist_ok=True)
        handle, temp = tempfile.mkstemp(dir=folder)  # created with mode 0600
        with os.fdopen(handle, "w") as out:
            json.dump(saved, out)
        os.replace(temp, os.path.join(folder, "claude-usage.json"))
    except OSError:
        pass
    print(" · ".join(parts))


main()
