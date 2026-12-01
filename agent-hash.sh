#!/bin/bash
# Canonical content hash shared by sync and release. Bash + standard shell tools only.
fingerprint_agent() {
  local root="$1" f rel
  while IFS= read -r f; do
    rel="${f#"$root"/}"
    [ "$rel" = "version.json" ] && continue
    printf '%s\0' "$rel"
    cat "$f"
    printf '\0'
  done < <(find "$root" -type f ! -path "*/.git/*" ! -path "*/__pycache__/*" | LC_ALL=C sort) | (command -v shasum >/dev/null && shasum -a 256 || sha256sum) | awk '{print $1}'
}