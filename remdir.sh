# remdir: shell history for the current folder. Works in bash 4.4+ and zsh 5+.
# Load it from the end of ~/.bashrc or ~/.zshrc:  . ~/.remdir.sh
#
# Log: ~/.remdir_history, or the absolute path in REMDIR_FILE.
# One entry per line: time <tab> folder <tab> command, with \ tab newline escaped.
#
# "command" and "builtin" below keep the user's aliases and functions out.

# Sets __remdir_log. Fails when the log is not safe to use: a relative path, a
# symlink, or a file or folder that belongs to someone else (sudo -s, /tmp).
__remdir_check_log() {
  __remdir_log=${REMDIR_FILE:-$HOME/.remdir_history}
  case $__remdir_log in /*) ;; *) return 1 ;; esac
  [[ -O ${__remdir_log%/*}/ && ! -L $__remdir_log ]] || return 1
  [[ ! -e $__remdir_log || ( -f $__remdir_log && -O $__remdir_log ) ]]
}

# Sets __remdir_text to $1 on a single line.
__remdir_escape() {
  local bs='\' tab=$'\t' nl=$'\n'
  __remdir_text=${1//"$bs"/"$bs$bs"}
  __remdir_text=${__remdir_text//"$tab"/"${bs}t"}
  __remdir_text=${__remdir_text//"$nl"/"${bs}n"}
}

# Sets __remdir_here to the real path of the current folder.
# The x keeps line breaks at the end of a folder name.
__remdir_pwd() {
  __remdir_here=$(builtin pwd -P 2>/dev/null && builtin printf x)
  __remdir_here=${__remdir_here%?x}
  [[ -n $__remdir_here ]] || __remdir_here=$PWD
}

# Waits up to 5 seconds, then takes over a lock left by a killed shell.
__remdir_lock() {
  local tries=0
  until command mkdir "$__remdir_log.lock" 2>/dev/null; do
    [[ -d $__remdir_log.lock || $tries -lt 5 ]] || return 1
    tries=$((tries + 1))
    [[ $tries -le 60 ]] || return 1
    if [[ $tries -eq 50 ]]; then
      command rmdir "$__remdir_log.lock" 2>/dev/null
    else
      command sleep 0.1
    fi
  done
}

__remdir_unlock() { command rmdir "$__remdir_log.lock" 2>/dev/null; }

# $1 folder, $2 command
__remdir_record() {
  local now folder
  case $2 in
    '' | [[:space:]]* | remdir | remdir[[:space:]]*) return 0 ;;
  esac
  __remdir_check_log || return 0
  now=${EPOCHSECONDS-}
  [[ -n $now ]] || builtin printf -v now '%(%s)T' -1
  __remdir_escape "$1"; folder=$__remdir_text
  __remdir_escape "$2"
  (
    umask 077
    __remdir_lock || exit 0
    trap '__remdir_unlock; exit 1' INT TERM HUP
    builtin printf '%s\t%s\t%s\n' "$now" "$folder" "$__remdir_text" >>"$__remdir_log"
    __remdir_unlock
  ) 2>/dev/null
  return 0
}

# bash: runs before each prompt, so the last command started in the folder saved
# at the previous prompt. The first prompt only sets the starting point.
__remdir_bash_prompt() {
  local entry num cmd first=${__remdir_num-first}
  entry=$(HISTTIMEFORMAT= builtin history 1)
  entry=${entry#"${entry%%[![:space:]]*}"}
  num=${entry%%[!0-9]*}
  cmd=${entry#"$num"}
  cmd=${cmd:2}
  num=${num:-0}
  if [[ $first != first ]] &&
    { [[ $num -gt $__remdir_num ]] || [[ $num -eq $__remdir_num && $cmd != "$__remdir_last" ]]; }; then
    __remdir_record "$__remdir_from" "$cmd"
  fi
  __remdir_num=$num
  __remdir_last=$cmd
  __remdir_pwd
  __remdir_from=$__remdir_here
}

# zsh: gets each line as typed, before it runs.
__remdir_zsh_line() {
  emulate -L zsh
  __remdir_pwd
  __remdir_record "$__remdir_here" "${1%$'\n'}"
  return 0
}

# Lists or filters the log. Values go through the environment because awk -v
# changes backslashes. $1 is list, tree, count, delete or clear.
# Exits 3 when nothing matches. Color only in a terminal, and not with NO_COLOR.
__remdir_awk() {
  local color=''
  [[ ! -t 1 || -n ${NO_COLOR-} || ${TERM:-dumb} == dumb ]] || color=1
  LC_ALL=C REMDIR_COLOR=$color REMDIR_DO=$1 REMDIR_DIR=$2 REMDIR_N=$3 command awk '
    function plain(s,   out, i, c) {
      out = ""
      while ((i = index(s, "\\")) > 0) {
        c = substr(s, i + 1, 1)
        out = out substr(s, 1, i - 1) (c == "n" ? "\n" : c == "t" ? "\t" : c)
        s = substr(s, i + 2)
      }
      return out s
    }
    # Control codes could move the cursor, change the title or hide text.
    function safe(s,   i) {
      if (s ~ /[\001-\010\013-\037\177]/) {
        for (i = 1; i < 32; i++)
          if (i != 9 && i != 10) gsub(sprintf("%c", i), "^" sprintf("%c", i + 64), s)
        gsub(/\177/, "^?", s)
      }
      gsub(/\302[\200-\237]/, "?", s)
      return s
    }
    BEGIN {
      FS = "\t"
      act = ENVIRON["REMDIR_DO"]; dir = ENVIRON["REMDIR_DIR"]; n = ENVIRON["REMDIR_N"]
      under = (dir == "/" ? "/" : dir "/")
      found = 0
      if (ENVIRON["REMDIR_COLOR"]) { dim = "\033[2m"; cyan = "\033[36m"; off = "\033[0m" }
    }
    {
      hit = ($2 == dir)
      if (act == "tree" && index($2, under) == 1) hit = 1
      if (hit) num = ++seen[$2]
    }
    act == "delete" || act == "clear" {
      if (hit && (act == "clear" || num == n + 0)) found++
      else print
      next
    }
    hit {
      found++
      if (act == "count") next
      line = dim sprintf("%5d", num) off "  "
      if (act == "tree") line = line cyan ($2 == dir ? "." : "./" safe(substr($2, length(under) + 1))) off "  "
      line = line safe(plain(substr($0, length($1) + length($2) + 3)))
      if (n == "") print line
      else if (n + 0 > 0) { keep[found] = line; delete keep[found - n] }
    }
    END {
      if (act == "count") print found
      else if (n != "" && act != "delete" && act != "clear")
        for (i = (found > n + 0 ? found - n + 1 : 1); i <= found; i++) print keep[i]
      if (!found) exit 3
    }
  ' "$__remdir_log"
}

# $1 delete or clear, $2 folder, $3 entry number
__remdir_rewrite() (
  umask 077
  __remdir_lock || exit 1
  trap 'command rm -f "$__remdir_log.tmp"; __remdir_unlock; exit 1' INT TERM HUP
  command rm -f "$__remdir_log.tmp"
  __remdir_awk "$1" "$2" "$3" >"$__remdir_log.tmp"
  result=$?
  if [[ $result -eq 0 ]]; then
    command mv -f "$__remdir_log.tmp" "$__remdir_log" || result=1
  fi
  [[ $result -eq 0 ]] || command rm -f "$__remdir_log.tmp"
  __remdir_unlock
  exit $result
)

__remdir_usage() { builtin printf '%s Run remdir -h for options.\n' "$1" >&2; }

__remdir_help() {
  builtin printf '%s\n' \
    'Usage: remdir [-r] [N]' \
    '  N      List the last N commands' \
    '  -r     Include subfolders' \
    '  -d N   Delete entry N' \
    '  -c     Delete all entries of this folder' \
    '  -h     Show options'
}

remdir() {
  [[ -z ${ZSH_VERSION-} ]] || emulate -L zsh
  local act=list n='' folder shown count answer='' result where file
  while [[ $# -gt 0 ]]; do
    case $1 in
      -h | --help) __remdir_help; return 0 ;;
      -r)
        [[ $act == list || $act == tree ]] || { __remdir_usage "Can't combine -r with -d or -c."; return 2; }
        act=tree ;;
      -c | -d)
        [[ $act == list && -z $n ]] || { __remdir_usage "Use $1 on its own."; return 2; }
        if [[ $1 == -c ]]; then act=clear; else act=delete; fi ;;
      *[!0-9]* | '') __remdir_usage "Unknown option: ${1//[[:cntrl:]]/?}."; return 2 ;;
      *)
        [[ -z $n && $act != clear ]] || { __remdir_usage 'Too many numbers.'; return 2; }
        n=$1 ;;
    esac
    shift
  done
  [[ $act != delete || -n $n ]] || { __remdir_usage 'Option -d needs an entry number.'; return 2; }

  __remdir_check_log
  result=$?
  file=${__remdir_log//[[:cntrl:]]/?}
  if [[ $result -ne 0 ]]; then
    builtin printf "Can't use %s. It must be a regular file that you own, in a folder that you own.\n" "$file" >&2
    return 1
  fi
  __remdir_pwd
  shown=${__remdir_here//[[:cntrl:]]/?}
  __remdir_escape "$__remdir_here"
  folder=$__remdir_text
  where=$shown
  [[ $act != tree ]] || where="$shown or its subfolders"

  if [[ ! -e $__remdir_log ]]; then
    result=3
  elif [[ $act == list || $act == tree ]]; then
    __remdir_awk "$act" "$folder" "$n"
    result=$?
  elif [[ $act == delete ]]; then
    __remdir_rewrite delete "$folder" "$n"
    result=$?
  else
    count=$(__remdir_awk count "$folder" '')
    result=$?
    if [[ $result -eq 0 ]]; then
      if [[ $count -eq 1 ]]; then count='1 command'; else count="$count commands"; fi
      builtin printf 'Delete %s recorded in %s? [y/N] ' "$count" "$shown" >&2
      builtin read -r answer
      case $answer in
        y | Y | yes) __remdir_rewrite clear "$folder" ''; result=$? ;;
        *) return 1 ;;
      esac
    fi
  fi

  if [[ $result -eq 3 && $act == delete ]]; then
    builtin printf 'No entry %s in %s\n' "$n" "$shown" >&2
    return 1
  elif [[ $result -eq 3 ]]; then
    builtin printf 'No commands recorded in %s\n' "$where" >&2
    return 0
  elif [[ $result -ne 0 && ( $act == delete || $act == clear ) ]]; then
    builtin printf "Couldn't change %s. Check free space and permissions.\n" "$file" >&2
  fi
  return "$result"
}

# Setup, in interactive shells only.
case $- in
  *i*)
    if __remdir_check_log && [[ -e $__remdir_log ]]; then command chmod 600 "$__remdir_log"; fi
    if [[ -n ${ZSH_VERSION-} ]]; then
      zmodload zsh/datetime
      autoload -Uz add-zsh-hook
      add-zsh-hook zshaddhistory __remdir_zsh_line
    elif [[ -n ${BASH_VERSION-} && ${PROMPT_COMMAND[*]-} != *__remdir_bash_prompt* ]]; then
      # Last, so other hooks still see the exit status. Before 5.1 only element 0 runs.
      if [[ ${BASH_VERSINFO[0]}${BASH_VERSINFO[1]} -ge 51 && $(declare -p PROMPT_COMMAND 2>/dev/null) == 'declare -a'* ]]; then
        PROMPT_COMMAND+=(__remdir_bash_prompt)
      else
        PROMPT_COMMAND=${PROMPT_COMMAND:+$PROMPT_COMMAND$'\n'}__remdir_bash_prompt
      fi
    fi
    ;;
esac
