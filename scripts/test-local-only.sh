#!/bin/sh
# ABOUTME: Verify the actual macOS launcher against a local socket probe.
# ABOUTME: No phone, MCP client or external network service is involved.
set -eu
cd "$(dirname "$0")"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
cat > "$temp/probe" <<'PROBE'
#!/usr/bin/python3
import os
import socket

with socket.socket() as listener:
    try:
        listener.bind(("127.0.0.1", 0))
        listener.listen()
    except PermissionError:
        assert os.getenv("MIRROIR_LOCAL_ONLY") == "1"
        raise SystemExit(0)
    raise SystemExit(42)
PROBE
chmod 700 "$temp/probe"
status=0
"$temp/probe" || status=$?
[ "$status" = 42 ]
./local-only.sh "$temp/probe"
status=0
./local-only.sh "$temp/probe" serve || status=$?
[ "$status" = 64 ]
