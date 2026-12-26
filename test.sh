#!/usr/bin/env bash
# Runs remdir.sh in real interactive shells, each test in a new temporary home.
# Usage: ./test.sh [bash|zsh|fish]   Default: all. BASH_BIN, ZSH_BIN and FISH_BIN
# pick a build.
src=$(cd "$(dirname "$0")" && pwd -P)/remdir.sh

if [ $# -ne 1 ]; then
  "$0" bash & b=$!
  "$0" zsh & z=$!
  "$0" fish & f=$!
  status=0
  wait $b || status=1
  wait $z || status=1
  wait $f || status=1
  exit $status
fi

kind=$1 fails=0 count=0 nl=$'\n'
T=$(mktemp -d /tmp/remdir-test.XXXXXX) || exit 1
trap 'rm -rf "${T:?}"' EXIT

fresh() { # new home with x, x/sub, xy, y; $1 = config before the load line
  H=$(mktemp -d "$T/home.XXXXXX") || exit 1
  H=$(cd "$H" && pwd -P)
  mkdir -p "$H/x/sub" "$H/y" "$H/xy"
  LOG=$H/.remdir_history
  cp "$src" "$H/.remdir.sh"
  printf '%s\n. ~/.remdir.sh\n' "${1-}" >"$H/.bashrc"
  cp "$H/.bashrc" "$H/.zshrc"
}
run() { # feeds stdin to an interactive shell that starts in $H/x
  if [ "$kind" = bash ]; then set -- "${BASH_BIN:-bash}" --noprofile --rcfile "$H/.bashrc" --noediting -i
  else set -- "${ZSH_BIN:-zsh}" -d -i; fi
  (cd "$H/x" && env -i HOME="$H" ZDOTDIR="$H" PATH="$PATH" TERM=dumb LANG=C.UTF-8 "$@" 2>"$H/err")
}
look() { # folder, remdir arguments
  (cd "$1" && shift && HOME=$H "${BASH_BIN:-bash}" -c '. ~/.remdir.sh; remdir "$@"' _ "$@" 2>&1)
}
bad() { fails=$((fails + 1)); printf 'FAIL %s: %s\n--- got\n%s\n--- %s\n%s\n' "$kind" "$@"; }
is() { count=$((count + 1)); [ "$2" = "$3" ] || bad "$1" "$2" want "$3"; }
has() { count=$((count + 1)); case $2 in *"$3"*) ;; *) bad "$1" "$2" missing "$3" ;; esac; }
hasnt() { count=$((count + 1)); case $2 in *"$3"*) bad "$1" "$2" 'should not contain' "$3" ;; esac; }
mode() { ls -l "$1" | cut -c1-10; }

finish() {
  printf '%s: %d checks, %d failed\n' "$kind" "$count" "$fails"
  [ "$fails" -eq 0 ]
  exit
}

if [ "$kind" = fish ]; then
  # fish reports typed lines only in a real terminal, so these tests send the
  # same event that it sends.
  fish=$(command -v "${FISH_BIN:-fish}") || { echo 'fish is not installed'; exit 1; }
  mkdir "$T/bin"
  ln -s "$fish" "$T/bin/fish"
  fresh
  rm "$H/.remdir.sh" "$H/.bashrc" "$H/.zshrc"
  CONF=$H/.config/fish/conf.d/remdir.fish
  script() { # installer or uninstaller, in $H, where bash is the login shell
    env -u ZDOTDIR -u XDG_CONFIG_HOME -u REMDIR_FILE HOME="$H" SHELL=/bin/bash PATH="$T/bin:$PATH" "${src%/*}/$1"
  }
  go() { # fish code, run in $H/x; $2 = extra fish option
    (cd "$H/x" && env -i HOME="$H" PATH="$PATH" TERM=dumb LANG=C.UTF-8 "$fish" ${2-} -i -c "$1" 2>&1 </dev/null)
  }
  has 'R11 install' "$(script install.sh)" 'Installed for bash, fish.'
  is 'R11 file' "$(cmp "${src%/*}/remdir.fish" "$CONF" 2>&1)" ''
  go "emit fish_preexec 'echo a'
    emit fish_preexec ' echo secret'
    emit fish_preexec 'for i in 1 2
echo \$i
end'
    emit fish_preexec 'cd ../y'; cd ../y; emit fish_preexec 'echo in-y'; emit fish_preexec remdir
    emit fish_preexec 'echo (touch ~/pwned) \\n \"q\"'" >/dev/null
  is 'R1 R2 R8 list' "$(go remdir)" "    1  echo a${nl}    2  for i in 1 2${nl}echo \$i${nl}end${nl}    3  cd ../y"
  is 'R2 other folder' "$(go 'cd ../y; remdir')" "    1  echo in-y${nl}    2  echo (touch ~/pwned) \\n \"q\""
  hasnt 'R3 log' "$(cat "$LOG")" secret
  is 'R14 mode' "$(mode "$LOG")" -rw-------
  is 'R7 options' "$(go 'cd ..; remdir -r 1')" "    2  ./y  echo (touch ~/pwned) \\n \"q\""
  is 'R9 delete' "$(go 'remdir -d 2; remdir')" "    1  echo a${nl}    2  cd ../y"
  is 'R12 status' "$(go 'remdir -z; echo $status')" "Unknown option: -z. Run remdir -h for options.${nl}2"
  is 'R18 nothing ran' "$(find "$H" -name pwned)" ''
  go "emit fish_preexec 'echo hidden-private'" --private >/dev/null
  hasnt 'private mode' "$(cat "$LOG")" hidden-private
  is 'R5 same history as bash' "$(look "$H/x")" "    1  echo a${nl}    2  cd ../y"
  has 'R11 update' "$(script install.sh)" 'Updated for bash, fish.'
  script uninstall.sh >/dev/null
  is 'R20 removed' "$(ls "$CONF" "$H/.remdir.sh" 2>/dev/null)" ''
  finish
fi

fresh
run >/dev/null <<'X'
echo a
echo 'b\n	c'
 echo secret
cd ../y
echo in-y
remdir
cd ../xy
echo in-xy
cd ../x/sub
echo in-sub
X
is 'R1 R2 R5 list' "$(look "$H/x")" "    1  echo a${nl}    2  echo 'b\\n	c'${nl}    3  cd ../y"
is 'R2 R5 other folder, remdir left out' "$(look "$H/y")" "    1  echo in-y${nl}    2  cd ../xy"
hasnt 'R3 log' "$(cat "$LOG")" secret
is 'R6 last 2' "$(look "$H/x" 2)" "    2  echo 'b\\n	c'${nl}    3  cd ../y"
is 'R6 last 0' "$(look "$H/x" 0)" ''
is 'R7 subfolders' "$(look "$H/x" -r 2)" "    3  .  cd ../y${nl}    1  ./sub  echo in-sub"
hasnt 'R7 similar name' "$(look "$H/x" -r)" in-xy
has 'R7 from /' "$(look / -r)" "  .$H/xy  echo in-xy"
tty() { # settings, remdir arguments; lists in a terminal of its own
  if [ "$kind" = bash ]; then set -- "$@" "${BASH_BIN:-bash}"; else set -- "$@" "${ZSH_BIN:-zsh} -f"; fi
  (cd "$H/x" && env TERM=xterm HOME="$H" $1 script -qec "$3 -c '. ~/.remdir.sh; remdir $2'" /dev/null </dev/null | tr -d '\r')
}
e=$(printf '\033')
is 'R19 color' "$(tty '' '-r 1')" "$e[2m    1$e[0m  $e[36m./sub$e[0m  echo in-sub"
is 'R19 NO_COLOR' "$(tty NO_COLOR=1 '-r 1')" '    1  ./sub  echo in-sub'
is 'R19 dumb terminal' "$(tty TERM=dumb '-r 1')" '    1  ./sub  echo in-sub'
hasnt 'R19 piped' "$(tty '' '-r | cat')" "$e"
is 'R14 mode' "$(mode "$LOG")" -rw-------
is 'R9 missing entry' "$(look "$H/x" -d 9)" "No entry 9 in $H/x"
before=$(wc -l <"$LOG")
is 'R9 delete' "$(look "$H/x" -d 2)" ''
is 'R9 rest kept' "$(look "$H/x")" "    1  echo a${nl}    2  cd ../y"
is 'R9 others kept' "$(($(wc -l <"$LOG") + 1))" "$((before))"
has 'R10 asks' "$(echo n | look "$H/x" -c)" "Delete 2 commands recorded in $H/x? [y/N]"
is 'R10 no' "$(look "$H/x" | grep -c .)" 2
echo y | look "$H/x" -c >/dev/null
is 'R10 yes' "$(look "$H/x")" "No commands recorded in $H/x"
has 'R10 others kept' "$(look "$H/y")" in-y
is 'R14 mode after rewrite' "$(mode "$LOG")" -rw-------
is 'no leftovers' "$(ls -d "$LOG".* 2>/dev/null)" ''
for o in N -r '-d N' -c -h; do has "R12 $o" "$(look "$H/x" -h)" "  $o  "; done
is 'R12 unknown' "$(look "$H/x" -z; echo $?)" "Unknown option: -z. Run remdir -h for options.${nl}2"
is 'R12 -d alone' "$(look "$H/x" -d; echo $?)" "Option -d needs an entry number. Run remdir -h for options.${nl}2"

# R3 with the history settings that could matter
for c in HISTCONTROL= HISTCONTROL=ignoreboth HISTCONTROL=erasedups; do
  [ "$kind" = bash ] || c='setopt HIST_REDUCE_BLANKS NO_HIST_IGNORE_SPACE'
  fresh "$c"
  printf '%s\n' 'echo one' ' echo secret' 'echo two' 'echo one' | run >/dev/null
  hasnt "R3 $c" "$(cat "$LOG")" secret
  is "R1 $c" "$(look "$H/x")" "    1  echo one${nl}    2  echo two${nl}    3  echo one"
done

# R8
fresh
printf '%s\n' 'for i in 1 2; do' 'echo $i' 'done' | run >/dev/null
if [ "$kind" = bash ]; then want='    1  for i in 1 2; do echo $i; done'
else want="    1  for i in 1 2; do${nl}echo \$i${nl}done"; fi
is 'R8 multi-line' "$(look "$H/x")" "$want"

# R4: two shells record while a third deletes
fresh
echo 'echo old' | run >/dev/null
seq -f 'echo p1-%g' 50 | run >/dev/null &
p1=$!
seq -f 'echo p2-%g' 50 | run >/dev/null &
p2=$!
sleep 0.3
look "$H/x" -d 1 >/dev/null
wait $p1 $p2
is 'R4 both terminals' "$(look "$H/x" | grep -c 'echo p')" 100
hasnt 'R4 deleted' "$(look "$H/x")" 'echo old'

# R13: history, exit status and earlier hooks, with and without remdir
if [ "$kind" = bash ]; then hook='PROMPT_COMMAND="echo hook:\$?;"' list=history
else hook='precmd() { echo hook:$?; }' list='fc -l 1'; fi
typed=$(printf '%s\n' true false 'cd ../y' "$list" 'echo st:$?')
fresh "$hook"
with=$(run <<<"$typed")
fresh "$hook"
: >"$H/.remdir.sh"
is 'R13 same output' "$with" "$(run <<<"$typed")"
has 'R13 hook ran' "$with" hook:1
if [ "$kind" = bash ]; then
  fresh 'HISTTIMEFORMAT="%F %T "; PROMPT_COMMAND=(true)'
  echo 'echo timed' | run >/dev/null
  is 'R13 array hook, time format' "$(look "$H/x")" '    1  echo timed'
  fresh
  echo 'echo previous-session' >"$H/.bash_history"
  echo 'echo now' | run >/dev/null
  is 'R1 earlier session left out' "$(look "$H/x")" '    1  echo now'
  fresh
  printf '%s\n' 'echo one' 'echo two' ' history -d -1' '' | run >/dev/null
  hasnt 'R1 no repeat after history -d' "$(look "$H/x")" '    3  '
fi

# R13: the user's aliases, options and umask don't leak in or out
fresh "alias rm='echo ALIAS' mkdir='echo ALIAS' awk='echo ALIAS'; umask 022; set -u; set -o noclobber"
out=$(printf '%s\n' 'echo a' 'echo b' 'remdir -d 1' remdir umask | run)
[ "$kind" = bash ] && want=0022 || want=022
is 'R13 aliases, options, umask' "$out" "a${nl}b${nl}    1  echo b${nl}$want"
is 'R13 no errors' "$(grep -e unbound -e "parameter not set" -e 'No such' -e 'not found' "$H/err")" ''

# R16: text that would control the terminal
fresh
esc=$(printf '\033')
mkdir "$H/x/${esc}[31mevil"
printf 'echo "%s[31mred"\ncd *evil\necho in\n' "$esc" | HISTFILE= run >/dev/null
out=$(look "$H/x" -r; look "$H/x/${esc}[31mevil" -d 7)
hasnt 'R16 control codes' "$out" "$esc"
has 'R16 folder still shown' "$out" '[31mevil'

# R17: unsafe log locations
fresh
echo keep >"$H/target"
ln -s "$H/target" "$LOG"
echo 'echo a' | run >/dev/null
is 'R17 symlink not written' "$(cat "$H/target")" keep
has 'R17 symlink refused' "$(look "$H/x")" "Can't use $LOG."
fresh REMDIR_FILE=log
echo 'echo a' | run >/dev/null
is 'R17 relative path not written' "$(ls "$H/x")" sub
fresh
echo 'echo a' | run >/dev/null
chmod 644 "$LOG"
echo 'echo b' | run >/dev/null
is 'R14 open mode corrected' "$(mode "$LOG")" -rw-------
if [ "$(id -u)" = 0 ]; then
  fresh
  echo x >"$LOG"
  chown 12345 "$LOG"
  echo 'echo a' | run >/dev/null
  is "R17 other user's file" "$(cat "$LOG")" x
fi

# R18: recorded text is never run
fresh
printf '%s\n' "true '\$(touch $H/pwned)' '\`touch $H/pwned\`'" "true '; touch $H/pwned'" remdir 'remdir -r' 'remdir -d 1' | run >/dev/null
mkdir "$H/x/\$(touch pwned)"
look "$H/x/\$(touch pwned)" >/dev/null
look "$H/x/\$(touch pwned)" -r >/dev/null
is 'R18 nothing ran' "$(find "$H" -name pwned)" ''

# R11: install in an empty home, then update
also=
! command -v fish >/dev/null || also=', fish'
fresh
rm "$H/.remdir.sh" "$H/.bashrc" "$H/.zshrc"
[ "$kind" = bash ] && rc=$H/.bashrc || rc=$H/.zshrc
printf 'alias zz=true' >"$rc"
setup() { env -u ZDOTDIR -u XDG_CONFIG_HOME HOME="$H" SHELL="/bin/$kind" "${src%/*}/install.sh"; }
is 'R11 install' "$(setup)" "Added to $rc${nl}Installed for $kind$also. Open a new terminal to use it."
is 'R11 config' "$(cat "$rc")" "alias zz=true${nl}. ~/.remdir.sh"
is 'R11 works' "$(printf 'zz\nremdir\n' | run)" '    1  zz'
echo old >"$H/.remdir.sh"
is 'R11 update' "$(setup)" "Updated for $kind$also. Open a new terminal to use it."
is 'R11 new file' "$(cmp "$src" "$H/.remdir.sh" 2>&1)" ''
is 'R11 one load line' "$(grep -c remdir "$rc")" 1
is 'R11 other shell left alone' "$(ls -d "$H/.bashrc" "$H/.zshrc" 2>/dev/null)" "$rc"

# R11, R20: piped from the web, then removed
fresh
rm "$H/.remdir.sh" "$H/.bashrc" "$H/.zshrc"
printf 'alias zz=true\n\n' >"$H/${rc##*/}"
rc=$H/${rc##*/}
echo 'echo WRONG' >"$H/x/remdir.sh"
piped() { (cd "$H/x" && env -u ZDOTDIR -u REMDIR_FILE -u XDG_CONFIG_HOME HOME="$H" SHELL="/bin/$kind" REMDIR_URL="$1" sh 2>&1 <"${src%/*}/$2"); }
has 'R11 piped' "$(piped "file://${src%/*}" install.sh)" "Installed for $kind"
is 'R11 piped file' "$(cmp "$src" "$H/.remdir.sh" 2>&1)" ''
is 'R11 piped works' "$(printf 'zz\nremdir\n' | run)" '    1  zz'
has 'R11 download fails' "$(piped file:///nowhere install.sh; echo "$?")" "Couldn't download"
has 'R11 wrong content' "$(piped "file://$H/x" install.sh)" 'Nothing changed.'
is 'R11 old copy kept' "$(cmp "$src" "$H/.remdir.sh" 2>&1; ls "$H/.remdir.sh.new" 2>/dev/null)" ''
has 'R20 removed' "$(piped '' uninstall.sh)" "Recorded history kept in $LOG"
is 'R20 config restored' "$(cat "$rc"; echo x)" "alias zz=true${nl}${nl}x"
is 'R20 file gone, history kept' "$(cd "$H" && ls -d .remdir*)" .remdir_history

# R20: the load line is the only line
fresh
rm "$H/.bashrc" "$H/.zshrc"
piped "file://${src%/*}" install.sh >/dev/null
has 'R20 only line' "$(piped '' uninstall.sh; echo "exit $?")" "exit 0"
is 'R20 only line, nothing left' "$(cat "$H/${rc##*/}"; cd "$H" && ls -d .remdir* 2>/dev/null)" ''

# A lock left by a killed shell
fresh
mkdir "$LOG.lock"
echo 'echo after' | run >/dev/null
is 'stale lock' "$(look "$H/x")" '    1  echo after'

# Interrupted while waiting: another shell's lock stays
fresh
echo 'echo a' | run >/dev/null
mkdir "$LOG.lock"
(cd "$H/x" && HOME=$H timeout 1 "${BASH_BIN:-bash}" -c '. ~/.remdir.sh; remdir -d 1' 2>/dev/null)
sleep 0.5
is 'lock kept on interrupt' "$(ls -d "$LOG.lock" 2>&1)" "$LOG.lock"

finish
