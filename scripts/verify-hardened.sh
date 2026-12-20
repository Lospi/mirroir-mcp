#!/bin/sh
# ABOUTME: Check the exact source and workflow before extracting a fork archive.
# ABOUTME: Refuse unsigned builds and unexpected Apple teams before installation.
set -eu
[ "$#" -eq 3 ] || { echo "usage: $0 archive reviewed-commit team-id" >&2; exit 64; }
printf '%s' "$2" | grep -Eq '^[a-f0-9]{40}$'
printf '%s' "$3" | grep -Eq '^[A-Z0-9]{10}$'
repo=Lospi/mirroir-mcp
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
cp -- "$1" "$temp/archive.tar.gz"
gh attestation verify "$temp/archive.tar.gz" --repo "$repo" --deny-self-hosted-runners \
    --signer-workflow "$repo/.github/workflows/hardened-build.yml" \
    --source-ref refs/heads/main --source-digest "$2"
tar -xzOf "$temp/archive.tar.gz" mirroir-mcp > "$temp/mirroir-mcp"
chmod 755 "$temp/mirroir-mcp"
codesign --verify --strict -R="anchor apple generic and certificate leaf[subject.OU] = \"$3\" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists" "$temp/mirroir-mcp"
spctl --assess --type execute "$temp/mirroir-mcp"
shasum -a 256 "$temp/mirroir-mcp"
