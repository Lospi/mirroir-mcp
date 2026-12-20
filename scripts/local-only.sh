#!/bin/sh
# ABOUTME: Run a trusted Mirroir binary as a network-restricted stdio server.
# ABOUTME: No subcommand, remote listener or permission bypass argument is accepted.
set -eu
if [ "$#" -ne 1 ] || [ ! -x "$1" ]; then
    echo "usage: local-only.sh /absolute/path/to/mirroir-mcp" >&2
    exit 64
fi
case "$1" in
    /*) ;;
    *) exit 64 ;;
esac
# Never fall back to an unrestricted launch. Use a trusted working directory.
cd "$HOME"
export MIRROIR_LOCAL_ONLY=1
exec /usr/bin/sandbox-exec -p '(version 1)(allow default)(deny network*)' "$1"
