#!/bin/sh
# install.sh — detect this machine's OS/CPU and install the matching prebuilt
# symc + sigil. Runs on Linux, macOS, FreeBSD, and Android (Termux).
#
#   sh install.sh [PREFIX] [--no-modify-path]   # default PREFIX=$HOME/.local
#
# rustup-style: by default writes $PREFIX/env and wires it into your shell rc
# files so sigil is on PATH in new shells. --no-modify-path (or
# SIGIL_NO_MODIFY_PATH=1) skips touching any rc file.
set -eu
DIST="$(cd "$(dirname "$0")" && pwd)"
PREFIX="$HOME/.local"
no_modify_path="${SIGIL_NO_MODIFY_PATH:-}"
for arg in "$@"; do
  case "$arg" in
    --no-modify-path) no_modify_path=1 ;;
    *) PREFIX="$arg" ;;
  esac
done

os="$(uname -s 2>/dev/null || echo unknown)"
arch="$(uname -m 2>/dev/null || echo unknown)"
case "$os" in
  Linux)
    if [ -n "${ANDROID_ROOT:-}" ] || [ -d /system/bin ]; then tgt=android-arm64
    else case "$arch" in
      x86_64|amd64)        tgt=x64-linux ;;
      aarch64|arm64)       tgt=arm64-linux ;;
      riscv64)             tgt=riscv64-linux ;;
      loongarch64|loong64) tgt=loongarch64 ;;
      *) echo "no prebuilt build for Linux/$arch" >&2; exit 1 ;;
    esac; fi ;;
  Darwin)
    case "$arch" in
      x86_64) tgt=x64-macos ;;
      arm64)  tgt=arm64-macos ;;
      *) echo "no prebuilt build for macOS/$arch" >&2; exit 1 ;;
    esac ;;
  FreeBSD)
    case "$arch" in
      amd64|x86_64) tgt=x64-freebsd ;;
      *) echo "no prebuilt build for FreeBSD/$arch" >&2; exit 1 ;;
    esac ;;
  *) echo "unsupported OS: $os — on Windows run install.ps1" >&2; exit 1 ;;
esac

dir="$DIST/$tgt"
[ -d "$dir" ] || { echo "missing builds for $tgt" >&2; exit 1; }
mkdir -p "$PREFIX/bin"
for b in symc sigil; do
  if [ -f "$dir/$b" ]; then
    cp "$dir/$b" "$PREFIX/bin/$b"; chmod +x "$PREFIX/bin/$b"
    echo "installed $b ($tgt) -> $PREFIX/bin/$b"
  fi
done
bin="$PREFIX/bin"
cat > "$PREFIX/env" <<ENV
#!/bin/sh
# Symbolic toolchain environment — source this to put sigil/symc on PATH.
export SYMBOLIC_HOME="$PREFIX"
case ":\${PATH}:" in
  *":$bin:"*) ;;
  *) export PATH="$bin:\$PATH" ;;
esac
export SIGIL_CC="$bin/symc"
ENV
cat > "$PREFIX/env.fish" <<ENVF
# Symbolic toolchain environment (fish) — source this from your fish config.
set -gx SYMBOLIC_HOME "$PREFIX"
if not contains "$bin" \$PATH
    set -gx PATH "$bin" \$PATH
end
set -gx SIGIL_CC "$bin/symc"
ENVF

add_to_path() {  # $1 = posix env file, $2 = fish env file
  envfile="$1"; envfish="$2"; touched=""
  rcs="$HOME/.profile"
  [ -f "$HOME/.bashrc" ]             && rcs="$rcs $HOME/.bashrc"
  [ -f "$HOME/.bash_profile" ]       && rcs="$rcs $HOME/.bash_profile"
  [ -f "${ZDOTDIR:-$HOME}/.zshenv" ] && rcs="$rcs ${ZDOTDIR:-$HOME}/.zshenv"
  case "${SHELL##*/}" in
    zsh) z="${ZDOTDIR:-$HOME}/.zshenv"; case " $rcs " in *" $z "*) ;; *) rcs="$rcs $z";; esac ;;
  esac
  for rc in $rcs; do
    if ! grep -qF "$envfile" "$rc" 2>/dev/null; then
      printf '\n# added by symbolic (dist/install.sh)\n. "%s"\n' "$envfile" >> "$rc"
      touched="$touched $rc"
    fi
  done
  if command -v fish >/dev/null 2>&1 || [ -d "${XDG_CONFIG_HOME:-$HOME/.config}/fish" ]; then
    fconf="${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d"; mkdir -p "$fconf"
    if ! grep -qF "$envfish" "$fconf/sigil.fish" 2>/dev/null; then
      printf '# added by symbolic (dist/install.sh)\nsource "%s"\n' "$envfish" > "$fconf/sigil.fish"
      touched="$touched $fconf/sigil.fish"
    fi
  fi
  echo "$touched"
}

if [ -n "$no_modify_path" ]; then
  echo "add to PATH:  export PATH=\"$bin:\$PATH\"     (or:  . \"$PREFIX/env\")"
else
  touched="$(add_to_path "$PREFIX/env" "$PREFIX/env.fish")"
  [ -n "$touched" ] && echo "added sigil to PATH in:$touched" || echo "PATH already configured"
  case ":$PATH:" in *":$bin:"*) ;; *) echo "start a new shell, or run:  . \"$PREFIX/env\"";; esac
fi
