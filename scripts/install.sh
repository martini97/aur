#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES_DIR="$SCRIPT_DIR/../packages"

packages=(
    paru-bin
    librewolf-bin
    shellcheck-bin
    opencode-bin
    claude-code
    cursor-cli
    slack-desktop
    llmfit-bin
)

for pkg in "${packages[@]}"; do
  pkg_dir="$PACKAGES_DIR/$pkg"
  if [[ ! -f "$pkg_dir/PKGBUILD" ]]; then
    echo "Error: no PKGBUILD found for '$pkg' in $pkg_dir" >&2
    exit 1
  fi

  echo "==> Installing $pkg"
  makepkg --syncdeps --install --dir "$pkg_dir"
done

echo "All packages installed."
