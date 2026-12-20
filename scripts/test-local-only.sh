#!/bin/sh
# ABOUTME: Verify the actual macOS launcher against a local socket probe.
# ABOUTME: No phone, MCP client or external network service is involved.
set -eu
cd "$(dirname "$0")"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
cat > "$temp/probe" <<'PROBE'
#!/usr/bin/python3
import errno
import os
import socket

restricted = os.getenv("MIRROIR_LOCAL_ONLY") == "1"
with socket.socket() as client:
    # A sandbox denial differs from a refused connection on loopback.
    result = client.connect_ex(("127.0.0.1", 1))
    if restricted and result not in (errno.EACCES, errno.EPERM):
        raise SystemExit("outbound operation was not denied")
with socket.socket() as listener:
    try:
        listener.bind(("127.0.0.1", 0))
        listener.listen()
    except PermissionError:
        if not restricted:
            raise SystemExit("unrestricted baseline failed")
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
