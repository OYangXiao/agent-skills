#!/bin/bash
# Version and hash an Agent package. Requires gh, git and standard shell tools.
set -euo pipefail

[ "$#" -eq 2 ] || { echo "Usage: release-agent.sh <agent-directory> <version>" >&2; exit 2; }
command -v gh >/dev/null || { echo "gh is required. Install and run gh auth login." >&2; exit 2; }
root="$(cd "$1" && pwd)"; version="$2"
[ -f "$root/version.json" ] || { echo "version.json missing" >&2; exit 1; }
case "$version" in
  0|[1-9]*.[0-9]*.[0-9]*) ;;
  *) echo "Version must be semver major.minor.patch" >&2; exit 1;;
esac

field() { grep -E "^[[:space:]]*\"$1\":[[:space:]]*" "$2" | head -1 | sed -E "s/^[[:space:]]*\"$1\":[[:space:]]*\"([^\"]*)\".*$/\1/"; }
source "./agent-hash.sh"

current="$(field version "$root/version.json")"
[ "$current" != "$version" ] || { echo "Version must increase beyond $current" >&2; exit 1; }

awk -v version="$version" -v hash="$(fingerprint "$root")" -v released="$(date -u +"%Y-%m-%dT%H:%M:%SZ")" '
  /"version"[[:space:]]*:/ {sub(/"version"[[:space:]]*:[[:space:]]*"[^"]*"/, "\"version\": \"" version "\"")}
  /"contentSha256"[[:space:]]*:/ {sub(/"contentSha256"[[:space:]]*:[[:space:]]*"[^"]*"/, "\"contentSha256\": \"" hash "\"")}
  /"releasedAt"[[:space:]]*:/ {sub(/"releasedAt"[[:space:]]*:[[:space:]]*"[^"]*"/, "\"releasedAt\": \"" released "\"")}
  {print}
' "$root/version.json" > "$root/version.json.tmp"
mv "$root/version.json.tmp" "$root/version.json"
echo "$(field id "$root/version.json") $version $(field contentSha256 "$root/version.json")"