#!/bin/bash
# Prints one version's section of CHANGELOG.md, and fails if there isn't one.
#   ./scripts/release-notes.sh 0.1.0
set -euo pipefail
cd "$(dirname "$0")/.."

notes=$(awk -v heading="## [$1]" '
    index($0, heading) == 1 { found = 1; next }
    found && (/^## / || /^\[[^]]+\]: /) { exit }
    found { print }
' CHANGELOG.md)
if [[ -z "${notes//[[:space:]]/}" ]]; then
    echo "CHANGELOG.md has no notes for $1" >&2
    exit 1
fi
printf '%s\n' "$notes"
