#!/bin/sh
# Installs or updates remdir for the current user. Safe to run again.
set -eu
src=$(cd "$(dirname "$0")" && pwd)/remdir.sh
new=$HOME/.remdir.sh.new
done_word=Installed
[ ! -e "$HOME/.remdir.sh" ] || done_word=Updated

# Replace in one step, so a shell that starts now never loads half a file.
cp "$src" "$new"
chmod 644 "$new"
mv -f "$new" "$HOME/.remdir.sh"

# $1 config file, $2 shell. Adds the load line to the login shell's config, and
# to the other shell's config only if that file exists.
load_from() {
  if [ ! -e "$1" ] && [ "${SHELL##*/}" != "$2" ]; then return 0; fi
  if [ -e "$1" ] && grep -q '^[^#]*\.remdir\.sh' "$1"; then return 0; fi
  # A last line without a line break would swallow the new one.
  if [ -s "$1" ] && [ -n "$(tail -c 1 "$1")" ]; then echo >>"$1"; fi
  echo '. ~/.remdir.sh' >>"$1"
  echo "Added to $1"
}
SHELL=${SHELL:-/bin/bash}
load_from "$HOME/.bashrc" bash
load_from "${ZDOTDIR:-$HOME}/.zshrc" zsh

echo "$done_word. Open a new terminal, or run: . ~/.remdir.sh"
