#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES_DIR="$SCRIPT_DIR/../packages"

for cmd in curl python3 vercmp; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Error: '$cmd' is required" >&2
    exit 1
  fi
done

mapfile -t packages < <(grep -Ev '^\s*(#|$)' "$SCRIPT_DIR/packages.list")

args=()
for pkg in "${packages[@]}"; do
  args+=(--data-urlencode "arg[]=$pkg")
done

resp="$(curl -fsSL --get "https://aur.archlinux.org/rpc/" \
  --data-urlencode "v=5" --data-urlencode "type=info" "${args[@]}" 2>/dev/null || true)"

if [[ -z "$resp" ]]; then
  echo "Error: failed to query the AUR RPC API" >&2
  exit 1
fi

parsed="$(python3 -c '
import json, sys
data = json.load(sys.stdin)
for r in data.get("results", []):
    ood = "out-of-date" if r.get("OutOfDate") else ""
    print(r["Name"] + "\t" + r.get("Version", "") + "\t" + ood)
' <<<"$resp")"

exit_status=0

for pkg in "${packages[@]}"; do
  pkg_dir="$PACKAGES_DIR/$pkg"
  if [[ ! -f "$pkg_dir/PKGBUILD" ]]; then
    echo "ERROR   $pkg    no PKGBUILD in $pkg_dir" >&2
    exit_status=1
    continue
  fi

  local_epoch="$(sed -nE 's/^epoch=([0-9]+).*/\1/p' "$pkg_dir/PKGBUILD" | head -n1)"
  local_epoch="${local_epoch:-0}"
  local_pkgver="$(sed -nE 's/^pkgver=["'"'"']?([^"'"'"'#[:space:]]+).*/\1/p' "$pkg_dir/PKGBUILD" | head -n1)"

  aur_line="$(printf '%s\n' "$parsed" | awk -F'\t' -v p="$pkg" '$1 == p' | head -n1 || true)"
  if [[ -z "$aur_line" ]]; then
    echo "ERROR   $pkg    not found on AUR"
    exit_status=1
    continue
  fi

  aur_version="$(printf '%s\n' "$aur_line" | cut -f2)"
  aur_ood="$(printf '%s\n' "$aur_line" | cut -f3)"

  aur_epoch_ver="${aur_version%-*}"
  aur_epoch="0"
  if [[ "$aur_epoch_ver" == *:* ]]; then
    aur_epoch="${aur_epoch_ver%%:*}"
    aur_epoch_ver="${aur_epoch_ver#*:}"
  fi

  local_full="${local_epoch}:${local_pkgver}"
  aur_full="${aur_epoch}:${aur_epoch_ver}"

  cmp="$(vercmp "$local_full" "$aur_full")"

  if (( cmp == 0 )); then
    status="OK"
  elif (( cmp < 0 )); then
    status="OUTDATED"
    exit_status=1
  else
    status="AHEAD"
  fi

  printf '%-8s %-16s local=%s AUR=%s%s%s\n' \
    "$status" "$pkg" "$local_pkgver" "$aur_epoch_ver" \
    "${aur_ood:+, $aur_ood}" ""
done

exit "$exit_status"
