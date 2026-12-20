#!/bin/sh
# ABOUTME: Check the exact source and workflow before extracting a fork archive.
# ABOUTME: Refuse unsigned builds and unexpected Apple teams before installation.
set -eu
[ "$#" -eq 3 ] || { echo "usage: $0 archive reviewed-commit team-id" >&2; exit 64; }
[ "${#2}" -eq 40 ] && printf '%s' "$2" | LC_ALL=C grep -Eq '^[a-f0-9]{40}$' || {
    echo 'Expected a 40-character lowercase commit SHA.' >&2
    exit 64
}
[ "${#3}" -eq 10 ] && printf '%s' "$3" | LC_ALL=C grep -Eq '^[A-Z0-9]{10}$' || {
    echo 'Expected a 10-character Apple Team ID.' >&2
    exit 64
}
repo=Lospi/mirroir-mcp
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
cp -- "$1" "$temp/archive.tar.gz"
gh attestation verify "$temp/archive.tar.gz" --repo "$repo" --deny-self-hosted-runners \
    --signer-workflow "$repo/.github/workflows/hardened-build.yml" \
    --source-ref refs/heads/main --source-digest "$2"
tar -xzOf "$temp/archive.tar.gz" mirroir-mcp > "$temp/mirroir-mcp"
chmod 755 "$temp/mirroir-mcp"
codesign --verify --strict --check-notarization \
    -R="anchor apple generic and certificate leaf[subject.OU] = \"$3\" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and notarized" \
    "$temp/mirroir-mcp"
shasum -a 256 "$temp/mirroir-mcp"
