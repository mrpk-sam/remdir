# Spec — remdir
<!-- source: user prompt and follow-up answers · written: 2026-12-25 -->

## Summary
The shell's `history` command lists every command, wherever it was run. `remdir` lists only the commands run in the current folder. It is one shell file that works in bash, zsh and fish with nothing else to install.

## Users and roles
- **Shell user** — sees what they ran in a folder, without searching the full history

## Goals
- `remdir` in a folder shows that folder's commands and no others
- Moving to a new machine takes one file and one line of shell config

## Requirements
### Recording
- **R1** — The system must record each interactive command with the folder it was started in.
  - Done when: after `echo a` in `/tmp/x`, `remdir` in `/tmp/x` lists `echo a`.
- **R2** — The system must file a command that changes folder under the folder it was started in.
  - Done when: after `cd /tmp/y` typed in `/tmp/x`, the command is listed in `/tmp/x` and not in `/tmp/y`.
- **R3** — The system must not record a command that starts with a space.
  - Done when: ` echo secret` is in neither the output nor the log file, in both shells, whatever the shell's own history settings are.
- **R4** — The system must keep commands from terminals that are open at the same time.
  - Done when: two shells each run 50 commands in one folder and `remdir` lists all 100, also when a third shell deletes an older entry meanwhile.

### Listing
- **R5** — The user can run `remdir` to list the current folder's commands, numbered, oldest first.
  - Done when: three commands run in a folder print as 1, 2, 3 in the order they ran.
- **R6** — The user can run `remdir N` to list the last N commands of the folder.
  - Done when: with five commands recorded, `remdir 2` prints numbers 4 and 5.
- **R7** — The user can run `remdir -r` to include subfolders, with the folder shown on each line, relative to the current one (`.`, `./sub`). Each number is the entry's number in its own folder, so `-d` accepts it there.
  - Done when: in `/tmp/x`, `-r` lists commands from `/tmp/x/sub` but not from `/tmp/xy`.
- **R8** — The system must list a multi-line command as one entry.
  - Done when: a three-line `for` loop is one entry: with its three lines in zsh, and as bash's own history holds it (by default one line joined with `;`) in bash.
- **R19** — The system must dim the numbers and color the folders when it lists to a terminal.
  - Done when: a terminal gets color, and a pipe, a file, `NO_COLOR` or a `dumb` terminal gets plain text.

### Deleting
- **R9** — The user can run `remdir -d N` to delete one entry of the current folder.
  - Done when: entry N is gone from the output and the log file, and all other entries remain.
- **R10** — The user can run `remdir -c` to delete all entries of the current folder, after confirming.
  - Done when: answering `y` removes this folder's entries only; any other answer removes nothing.

### Setup and help
- **R11** — The user can install or update it with one command, without a clone and without `sudo`.
  - Done when: following the README in an empty home folder gives a working `remdir` in a new shell. Running it again updates the file and leaves the shell config unchanged.
- **R12** — The user can run `remdir -h` to see the options.
  - Done when: it prints every option. An unknown option prints the cause and exits with a non-zero status.
- **R20** — The user can remove it with one command.
  - Done when: the file and the load line are gone, the rest of the shell config is unchanged, and the recorded history is kept.

## Quality
- **R13** — The system must leave the shell's `history` command, its history file and any existing prompt hooks working. Done when: `history` output is the same with and without `remdir` loaded, and a prompt hook set earlier still runs.
- **R14** — Only the user can read the log file. Done when: its mode is 600.
- **R15** — The system must work on a base Linux install with bash 4.4+, zsh 5+ or fish 3+ (fish also needs bash on the machine). Done when: the tests pass in all shells using only standard tools.
- **R16** — The system must show control codes in commands and folder names as plain characters. Done when: listing a command and a folder that contain an escape character prints none.
- **R17** — The system must not use a log that is a symlink, has a relative path, or is a file or in a folder owned by someone else. Done when: nothing is written in each case, and `remdir` names the cause.
- **R18** — The system must never run recorded text. Done when: listing and deleting entries that contain `$(…)`, backquotes and `;` creates no file.

## Data
- **Entry** — time, folder, command. Stored as text in the user's home folder. Kept until the user deletes it. Never sent anywhere.

## Integrations
- None

## Wording and UI
- Follows the design-rules skill. Empty folder: "No commands recorded in /tmp/x".

## Out of scope
- Docker, for running, installing or testing (dropped by the user, 2026-12-25)
- Commands run before installation: the shell never stored their folder
- Commands run inside scripts
- Showing the time of each command
- Re-running an entry by its number (`!N` still refers to the shell's own history)
- Shells other than bash, zsh and fish

## Assumptions
- fish added 2026-12-26, when the user turned out to work in fish. Its private mode records nothing
- R16–R18 added 2026-12-25, when the user asked to keep security in mind
- Passwords in commands are not detected. The user starts the command with a space, or deletes the entry
- `-d` and `-c` are included because `history` has them — drop them if not wanted
- `-c` asks first, unlike `history -c`, because it can't be undone
- A folder reached through a symlink counts as the real folder
- Renaming or moving a folder does not move its history
- `remdir` commands are not recorded, so looking up the list doesn't add to it
- In bash, a command left out of the shell's history (for example a repeat, with `ignoredups`) is left out here too. zsh records repeats
- In bash, a prompt hook that reloads history from other terminals (`history -c; history -r`) can file their commands under the wrong folder
- In bash, a command is recorded when it finishes, so `exit` and commands cut off by closing the terminal are missing
- The log has no size limit. Its location can be changed, for home folders that are shared or synced

## Open questions
- None
