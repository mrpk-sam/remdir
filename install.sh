#!/bin/sh
# Installs or updates remdir for the current user. Safe to run again.
#
#   curl -fsSL https://raw.githubusercontent.com/mrpk-sam/remdir/main/install.sh | sh
#
# Run from a checkout, it installs that copy. Otherwise it downloads remdir.sh
# from REMDIR_URL, by default the main branch.
set -eu

# $1 config file, $2 shell. Adds the load line to the login shell's config, and
# to the other shell's config only if that file exists.
load_from() {
  if [ ! -e "$1" ] && [ "${SHELL##*/}" != "$2" ]; then return 0; fi
  shells="$shells, $2"
  if [ -e "$1" ] && grep -q '^[^#]*\.remdir\.sh' "$1"; then return 0; fi
  # A last line without a line break would swallow the new one.
  if [ -s "$1" ] && [ -n "$(tail -c 1 "$1")" ]; then echo >>"$1"; fi
  echo '. ~/.remdir.sh' >>"$1"
  echo "Added to $1"
}

# $1 file name in the repo, $2 where it goes. Replaces the file in one step, so
# a shell that starts now never loads half of it.
put() {
  new=$2.new
  if [ -n "$here" ]; then
    cp "$here/$1" "$new"
  elif command -v curl >/dev/null; then
    curl -fsSL "$url/$1" -o "$new" || fail "Couldn't download $url/$1. Check the connection and try again."
  elif command -v wget >/dev/null; then
    wget -qO "$new" "$url/$1" || fail "Couldn't download $url/$1. Check the connection and try again."
  else
    fail 'curl or wget is needed. Install one and try again.'
  fi
  # A proxy or login page can answer with something else.
  case $(head -n 1 "$new") in
    '# remdir: '*) ;;
    *) fail "$url/$1 is not remdir. Nothing changed." ;;
  esac
  chmod 644 "$new"
  mv -f "$new" "$2"
}

fail() { echo "$1" >&2; exit 1; }

# Everything runs from here, so a download that stops halfway does nothing.
main() {
  url=${REMDIR_URL:-https://raw.githubusercontent.com/mrpk-sam/remdir/main}
  SHELL=${SHELL:-/bin/bash}
  new=
  shells=
  result=Installed
  [ ! -e "$HOME/.remdir.sh" ] || result=Updated
  trap '[ -z "$new" ] || rm -f "$new"' EXIT

  # When piped into sh, $0 is "sh" and files in the current folder are not ours.
  here=
  case $0 in */install.sh | install.sh) here=$(cd "$(dirname "$0")" && pwd) ;; esac
  [ -f "$here/remdir.sh" ] || here=

  put remdir.sh "$HOME/.remdir.sh"
  load_from "$HOME/.bashrc" bash
  load_from "${ZDOTDIR:-$HOME}/.zshrc" zsh
  # $SHELL may name another shell when fish is started from a terminal setting
  # or from .bashrc, so go by whether fish is there.
  if command -v fish >/dev/null; then
    command -v bash >/dev/null || fail 'fish support needs bash. Install it and try again.'
    conf=${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d
    mkdir -p "$conf"
    put remdir.fish "$conf/remdir.fish"
    shells="$shells, fish"
  fi
  echo "$result for ${shells#, }. Open a new terminal to use it."
}

main
