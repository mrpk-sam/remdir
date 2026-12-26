#!/bin/sh
# Removes remdir for the current user. The recorded history stays.
set -eu
main() {
  for rc in "$HOME/.bashrc" "${ZDOTDIR:-$HOME}/.zshrc"; do
    [ -f "$rc" ] || continue
    # Only the exact line install.sh adds. Written in place, to keep the file's
    # mode and any symlink to it.
    if grep -qx '\. ~/\.remdir\.sh' "$rc"; then
      # grep returns 1 when no other lines are left. A real error (2) stops here.
      rest=$(grep -vx '\. ~/\.remdir\.sh' "$rc" || [ $? -eq 1 ]; echo x)
      printf '%s' "${rest%x}" >"$rc"
      echo "Removed from $rc"
    fi
  done
  rm -f "$HOME/.remdir.sh" "${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d/remdir.fish"
  log=${REMDIR_FILE:-$HOME/.remdir_history}
  [ ! -e "$log" ] || echo "Recorded history kept in $log. To delete it: rm $log"
  echo 'Removed. Open terminals keep remdir until they close.'
}
main
