#!/bin/bash
# Version and hash an Agent package. gh + Bash + standard shell tools, no Python.
set -euo pipefail
[ "$#" -eq 2 ] || { echo "Usage: release-agent.sh <agent-directory> <major.minor.patch>" >&2; exit 2; }
command -v gh >/dev/null || { echo "gh is required. Install and run gh auth login." >&2; exit 2; }
root="$(cd "$1" && pwd)"; version="$2"
[ -f "$root/version.json" ] || { echo "version.json missing" >&2; exit 1; }
echo "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || { echo "Version must be major.minor.patch" >&2; exit 1; }
source "$(dirname "$0")/agent-hash.sh"
field() { grep -E "^[[:space:]]*\"$1\":[[:space:]]*" "$2" | head -1 | sed -E "s/^[[:space:]]*\"$1\":[[:space:]]*\"([^\"]*)\".*$/\1/"; }
current="$(field version "$root/version.json")"
[ "$current" != "$version" ] || { echo "Version must change beyond $current" >&2; exit 1; }
awk -v version="$version" -v hash="$(fingerprint_agent "$root")" -v released="$(date -u +"%Y-%m-%dT%H:%M:%SZ")" '
  /"version"[[:space:]]*:/ {sub(/"version"[[:space:]]*:[[:space:]]*"[^"]*"/, "\"version\": \"" version "\"")}
  /"contentSha256"[[:space:]]*:/ {sub(/"contentSha256"[[:space:]]*:[[:space:]]*"[^"]*"/, "\"contentSha256\": \"" hash "\"")}
  /"releasedAt"[[:space:]]*:/ {sub(/"releasedAt"[[:space:]]*:[[:space:]]*"[^"]*"/, "\"releasedAt\": \"" released "\"")}
  {print}
' "$root/version.json" > "$root/version.json.tmp"
mv "$root/version.json.tmp" "$root/version.json"
echo "$(field id "$root/version.json") $version $(field contentSha256 "$root/version.json")"