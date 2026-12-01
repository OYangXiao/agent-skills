#!/bin/bash
# Standalone Agent sync. Requires: gh (authenticated), git, bash.
# Versions come from version.json, never filesystem mtimes.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  sync-agents.sh install <owner/repo> [--ref main] [--target PATH]
  sync-agents.sh check   <owner/repo> [--ref main] [--target PATH]
  sync-agents.sh fingerprint <agent-directory>

Default target: ~/.harness-agents/skills/<repo-name>
EOF
}

command -v gh >/dev/null || { echo "gh is required. Install and run gh auth login." >&2; exit 2; }
command -v git >/dev/null || { echo "git is required." >&2; exit 2; }

field() {
  local key="$1" file="$2"
  grep -E "^[[:space:]]*\"${key}\":[[:space:]]*" "$file" | head -1 | sed -E "s/^[[:space:]]*\"${key}\":[[:space:]]*\"([^\"]*)\".*$/\1/"
}

source "$(dirname "$0")/agent-hash.sh"

install() {
  local repo="$1" ref="$2" target="$3" name tmp remote remote_hash current current_id
  name="${repo##*/}"
  [ -n "$target" ] || target="$HOME/.harness-agents/skills/$name"
  if [ -f "$target/version.json" ]; then
    current_id="$(field id "$target/version.json")"
    current="$(field version "$target/version.json")"
    [ "$current_id" = "$name" ] || { echo "Refusing to replace agent $current_id with $name" >&2; exit 1; }
    echo "Installed: $current ($name)"
  fi
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/harness-agent-sync.XXXXXX")"
  trap 'rm -rf "${tmp:-}"' EXIT
  gh repo clone "$repo" "$tmp/source" -- --depth 1 --branch "$ref"
  [ -f "$tmp/source/version.json" ] || { echo "Remote version.json missing" >&2; exit 1; }
  remote="$(field version "$tmp/source/version.json")"
  remote_hash="$(field contentSha256 "$tmp/source/version.json")"
  [ "$(fingerprint_agent "$tmp/source")" = "$remote_hash" ] || { echo "Remote content hash mismatch; aborting." >&2; exit 1; }
  if [ -n "${current:-}" ] && [ "$current" = "$remote" ] && [ "$(fingerprint_agent "$target")" = "$remote_hash" ]; then
    echo "Already up to date ($name $remote)"; exit 0
  fi
  mkdir -p "$(dirname "$target")"
  if [ -d "$target" ]; then
    local backup="${target}.backup"
    rm -rf "$backup"
    cp -R "$target" "$backup"
  fi
  rm -rf "$target"
  cp -R "$tmp/source" "$target"
  echo "Installed $name $remote → $target"
}

check() {
  local repo="$1" ref="$2" target="$3" current remote url
  [ -f "$target/version.json" ] || { echo "Local version.json missing: $target" >&2; exit 1; }
  current="$(field version "$target/version.json")"
  url="https://raw.githubusercontent.com/$repo/$ref/version.json"
  remote="$(gh api -H "Accept: application/vnd.github.raw+json" "repos/$repo/contents/version.json?ref=$ref" | field version /dev/stdin)"
  if [ "$current" = "$remote" ]; then
    echo "$repo: installed=$current available=$remote updateAvailable=false"
  else
    echo "$repo: installed=$current available=$remote updateAvailable=true"
  fi
}

[ "$#" -ge 1 ] || { usage; exit 2; }
action="$1"; shift
if [ "$action" = "fingerprint" ]; then
  [ "$#" -eq 1 ] || { usage; exit 2; }
  [ -d "$1" ] || { echo "Not a directory: $1" >&2; exit 1; }
  fingerprint "$1"; exit 0
fi
[ "$#" -ge 1 ] || { usage; exit 2; }
repo="$1"; shift
ref="main"; target=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --ref) ref="$2"; shift 2;;
    --target) target="$2"; shift 2;;
    *) echo "Unknown option: $1" >&2; usage; exit 2;;
  esac
done
case "$action" in
  install) install "$repo" "$ref" "$target";;
  check) [ -n "$target" ] || target="$HOME/.harness-agents/skills/${repo##*/}"; check "$repo" "$ref" "$target";;
  *) usage; exit 2;;
esac