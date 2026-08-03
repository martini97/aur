# Personal AUR

A vendored set of AUR packages you can install with pacman, audited and
checksum-verified before anything runs on this machine.

## Why

`yay` and `paru` will download and execute a PKGBUILD from anyone at build
time. AUR packages get hijacked and backdoored. This repo is the middle
ground: the PKGBUILDs are copied here, audited, and their sources
checksum-verified against upstream before they run.

## Security model

- **Vendored, audited PKGBUILDs.** Only the PKGBUILD (plus files it needs to
  build, such as `.install`, `.patch`, local license files) is copied from the
  AUR. Nothing is downloaded and executed from the AUR at install time.
- **Pinned checksums.** Every artifact is verified against the published
  checksum and cross-checked against upstream directly (GitHub release API,
  official `.sha256` sidecars, or the actual download) before merging.
- **HTTPS only.** Sources are fetched over HTTPS from the publisher's official
  domain.
- **No package is added untested.** Each one is reviewed for version currency,
  checksum authenticity, `package()` safety (no eval, no pipe-to-shell, static
  paths), bundled binaries, install-script behaviour, and runtime
  side-effects.
- **`makepkg` runs as an unprivileged user.** `scripts/install.sh` drives the
  build; pacman handles the privileged install step.

## Layout

```
packages/<pkg>/   one directory per package
  PKGBUILD        the (audited) PKGBUILD, copied from the AUR
  *.install       package install script, if any
  *.patch         source patch, if any
  other files     only what the PKGBUILD's source= requires
scripts/install.sh  builds & installs packages in dependency order
scripts/check-updates.sh  reports packages behind the AUR (or ahead of it)
scripts/packages.list  the package list, in install order (single source)
packages/.gitignore ignores everything except PKGBUILD and required build files
```

Build artifacts (`src/`, `pkg/`, `*.pkg.tar.*`, downloaded sources) are
git-ignored.

## Install

`scripts/install.sh` reads the ordered `scripts/packages.list` and runs
`makepkg --syncdeps --install` for each package. The order matters when
packages depend on each other; new packages go at the end.

```sh
./scripts/install.sh
```

## Checking for updates

`scripts/check-updates.sh` reads the same `scripts/packages.list`, compares
each local `pkgver`/`epoch` against the AUR RPC API, and prints a line per
package:

- `OK` — matches the AUR.
- `OUTDATED` — a newer version exists on the AUR; bump the PKGBUILD (and
  re-verify checksums). Exit code 1.
- `AHEAD` — local is newer than the AUR (deliberate, e.g. llmfit-bin tracks
  the current upstream release). Exit code 0.

It also flags AUR packages that are themselves marked out-of-date upstream.

## Adding a package

1. Audit the upstream AUR package and its sources (see Security model).
2. Copy the PKGBUILD (with a `# Copied-From:` header) and any required local
   source files into `packages/<pkg>/`.
3. If the package needs non-PKGBUILD files tracked, whitelist them in
   `packages/.gitignore`.
4. Append the package name to `scripts/packages.list`.
5. Verify with `makepkg --printsrcinfo` and commit.
