# Glossary — remdir
<!-- verified: 2026-12-25 @ 5ad66cc -->

Shell history limited to the current folder, for bash 4.4+, zsh 5+ and fish 3+. `remdir.sh` is loaded by the user's shell config; `remdir.fish` calls it through bash.

## Run
- test: `./test.sh` (all shells at once) or `./test.sh bash|zsh|fish` · no build · install or update: `./install.sh` · remove: `./uninstall.sh` · CI: `.github/workflows/test.yml`
- plan page: `BLUEPRINT.html` is generated from `BLUEPRINT.md` by the blueprint skill; don't edit it

## Terms
- **Entry number** — position among its own folder's entries, counted at listing time, not stored; shifts after a delete
- **Tree** — internal name for `-r` (folder plus subfolders). `remdir.sh:135`

## Modules
- **`remdir`** — parses options, prints messages. Returns 1 for an unsafe log, a missing entry or a declined `-c`; 2 for wrong options. `remdir.sh:189`
- **`__remdir_bash_prompt`** — bash recorder, last in `PROMPT_COMMAND`; files the last command under the folder saved at the previous prompt. `remdir.sh:74`
- **`__remdir_zsh_line`** — zsh recorder, a `zshaddhistory` hook; runs before the command. `remdir.sh:93`
- **`__remdir_fish_line`** — fish recorder, on `fish_preexec`; sends the line to `__remdir_record` through stdin. `remdir.fish`
- **`__remdir_record`** — skips blank, space-first and `remdir` lines, then appends. `remdir.sh:52`
- **`__remdir_awk`** — all reading and filtering of the log; exit 3 means no match. `remdir.sh:103`
- **`__remdir_rewrite`** — delete and clear, through `<log>.tmp` and `mv`. `remdir.sh:162`
- **`__remdir_check_log`** — sets the log path and refuses unsafe ones. `remdir.sh:11`

## Data
- **Log** — `~/.remdir_history`, mode 600. Line: `time<tab>folder<tab>command`; backslash, tab and newline are escaped in folder and command. `remdir.sh:66`
- **Lock** — folder `<log>.lock`, held for each append and rewrite; taken over after about 5 s. `remdir.sh:35`

## Config
- `REMDIR_FILE` — absolute path of the log; set before the load line. `remdir.sh:12`
- `BASH_BIN`, `ZSH_BIN`, `FISH_BIN` — shell builds the tests use. `test.sh`
- `REMDIR_URL` — where `install.sh` downloads `remdir.sh` from when it is not run from a checkout. `install.sh`
- `NO_COLOR` — any value turns color off; also off when output is not a terminal. `remdir.sh:105`

## Rules
- Call external tools through `command`, and `pwd`, `printf`, `history` and `read` through `builtin`, so user aliases don't apply.
- Only tools on a base Linux install, and `awk` code that runs in mawk, gawk and busybox.
- No Docker, for running, installing or testing (owner's decision, `SPEC.md`).
- Never print stored text without `safe()` in `awk`, or the `[[:cntrl:]]` replacement in the shell.

## Gotchas
- fish can't parse `remdir.sh`; it must run it with bash.
- `$SHELL` is the login shell, not always the shell in use.
- `install.sh` checks the first line of `remdir.sh` (`# remdir: `) before installing it; keep that line.
- Test names carry the requirement number from `SPEC.md`. `look` in `test.sh` always reads with bash; to test zsh's own `remdir`, type it through `run`.
- Set signal traps only after taking the lock, or an interrupt releases another shell's lock.
- Before bash 5.1, only element 0 of a `PROMPT_COMMAND` array runs.
- Command text must not reach an external program's arguments: other users could read it in the process list.
- Pass values to `awk` through the environment; `awk -v` changes backslashes.
- bash sees a command only after it finishes, so `exit` is never recorded.
- bash history numbers can go down (`history -d`) or stay the same (`erasedups`), so the recorder compares number and text.
- The code runs inside the user's shell: anything set outside a subshell or `local` leaks into it.
