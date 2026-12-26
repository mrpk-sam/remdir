# Blueprint — remdir
<!-- spec: SPEC.md · updated: 2026-12-25 -->

## Product
The shell's `history` mixes commands from every folder. `remdir` gives a shell user the commands run in the folder they are in. It succeeds when one install command makes it work on any Linux machine with bash, zsh or fish.

## Architecture
bash and zsh load `remdir.sh` at start. fish loads `remdir.fish`, which calls `remdir.sh` through bash. Nothing runs in the background or uses the network. `test.sh` holds the tests and is not installed.

### Parts
```mermaid
flowchart LR
  rc(["Shell config"]):::start -->|loads| file["remdir.sh"]
  file --> hook["Recording hook"]
  file --> cmd["remdir command"]
  hook -->|appends| log[("Log file")]:::store
  cmd -->|reads, deletes| log
```
| Part | Detail |
|---|---|
| Shell config | `~/.bashrc` or `~/.zshrc` |
| Recording hook | bash: runs before each prompt. zsh: `zshaddhistory`, when a line is entered. fish: `fish_preexec`, in `remdir.fish`, which passes the line to `remdir.sh` in bash |
| Log file | `~/.remdir_history`; set `REMDIR_FILE` to move it |

## User flows
All flows run in an interactive shell with `remdir.sh` loaded.

### Record a command (R1, R2, R3, R4)
```mermaid
flowchart TD
  run(["User runs a command"]):::start --> hist{"New command?"}
  hist -->|no| skip["Not recorded"]:::stop
  hist -->|yes| space{"Space first, or remdir?"}
  space -->|yes| skip
  space -->|no| save["Entry added"]:::done
```
- The folder is the one the command started in. In bash, the hook remembers the folder at each prompt and uses it for the next command.
- bash: a command is new when the last history entry's number or text changed. The starting point is taken at the first prompt, because bash loads its history after `.bashrc`.
- bash: `HISTTIMEFORMAT` is blanked while reading the entry. The hook keeps `$?` and any existing `PROMPT_COMMAND`, as text or as an array (5.1+).
- zsh: the hook gets the line as typed, so the space check works with `HIST_REDUCE_BLANKS`. An empty line is not new.
- Each entry is one append, made while holding the lock described in Delete entries.

### List commands (R5, R6, R7, R8)
```mermaid
flowchart TD
  ask(["remdir"]):::start --> sub{"With -r?"}
  sub -->|no| one["Match this folder"]
  sub -->|yes| many["Match subfolders too"]
  one --> any{"Any entries?"}
  many --> any
  any -->|no| none["No commands recorded"]:::stop
  any -->|yes| list["Numbered list"]:::done
```
- Folders reach `awk` through the environment, because `awk -v` changes backslashes.
- `remdir N` keeps the full list's numbers and prints only the last N.
- `-r` and N work together: `remdir -r 20`. With `-r`, each number is the entry's number in its own folder.

### Delete entries (R9, R10)
```mermaid
flowchart TD
  one(["remdir -d N"]):::start --> found{"Entry exists?"}
  found -->|no| miss["No entry N"]:::warn
  found -->|yes| gone["Entries deleted"]:::done
  all(["remdir -c"]):::start --> sure{"Confirmed?"}
  sure -->|no| keep["Nothing deleted"]:::stop
  sure -->|yes| gone
```
- `-d` and `-c` never touch subfolders.
- The log is rewritten to a temporary file beside it, which then replaces it.
- A lock folder (`mkdir`, present everywhere) stops another terminal from recording during the rewrite. A lock left by a killed shell is removed after 5 seconds.

### Install (R11)
```mermaid
flowchart LR
  copy(["Run install.sh"]):::start --> file["remdir.sh downloaded"] --> line["Load line added once"] --> open["Open a new shell"] --> ok["remdir works"]:::done
```

## Screens
- **List** — number and command per line; `-r` adds the folder, relative to the current one. Numbers dimmed, folders cyan, commands in the terminal's own color. Flows: List commands
- **Empty** — "No commands recorded in /tmp/x"
- **Confirm** — "Delete 12 commands recorded in /tmp/x? [y/N]". Flows: Delete entries
- **Errors** — "No entry 40 in /tmp/x", "Unknown option: -z. Run remdir -h for options."
- **Unsafe log** — "Can't use /tmp/log. It must be a regular file that you own, in a folder that you own."
- **Help** — one line per option

## Data model
One text file, one line per entry, three fields separated by tabs.

### Entry
```mermaid
erDiagram
  ENTRY {
    int time "Unix seconds"
    string folder "real path"
    string command "escaped"
  }
```
- Backslashes, tabs and line breaks in the folder and command are escaped, so one entry is always one line.
- File mode is 600, set when it is created and corrected when a shell starts.
- The log and its folder must belong to the user, and the log can't be a symlink. This covers `sudo -s` and shared folders such as `/tmp`.

## Tracker
| ID | Requirement (spec §) | Feature / screen | Status | Notes |
|----|----------------------|------------------|--------|-------|
| R1 | Record command with folder (Recording) | Recording hook | done | |
| R2 | `cd` filed under starting folder (Recording) | Recording hook | done | |
| R3 | Skip commands starting with a space (Recording) | Recording hook | done | |
| R4 | Several open terminals (Recording) | Recording hook | done | |
| R5 | List current folder (Listing) | List | done | |
| R6 | Last N (Listing) | List | done | |
| R7 | Include subfolders (Listing) | List, `-r` | done | |
| R8 | Multi-line commands (Listing) | List, Entry | done | |
| R9 | Delete one entry (Deleting) | `-d N` | done | |
| R10 | Clear the folder (Deleting) | `-c`, Confirm | done | |
| R11 | One-command install and update (Setup and help) | `install.sh` | done | |
| R12 | Help and unknown options (Setup and help) | Help, Errors | done | |
| R13 | Existing history and prompt hooks unaffected (Quality) | Recording hook | done | |
| R14 | Private log file (Quality) | Log file | done | |
| R15 | bash 4.4+, zsh 5+, fish 3+, standard tools (Quality) | `remdir.sh`, `remdir.fish`, `test.sh` | done | |
| R16 | Control codes shown as text (Quality) | List | done | |
| R17 | Unsafe log locations refused (Quality) | Log file, Errors | done | |
| R18 | Recorded text never run (Quality) | `remdir.sh` | done | |
| R19 | Color in a terminal only (Listing) | List | done | |
| R20 | One-command removal (Setup and help) | `uninstall.sh` | done | |

## Build order
1. bash: record and list the current folder (R1–R6, R8, R13, R14), with tests
2. zsh: the same tests
3. `-r`, `-d`, `-c`, `-h` (R7, R9, R10, R12)
4. README with install steps, tested in an empty home folder (R11, R15)

## Decisions
### 2026-12-26
- 2026-12-26 — fish support through a small file that calls `remdir.sh` in bash — one recorder and one log for all shells; costs a few milliseconds per command
- 2026-12-26 — The installer sets up fish whenever fish is installed — `$SHELL` can name bash while the user works in fish

### 2026-12-25
- 2026-12-25 — Public repo, MIT license, install by one `curl` line — no clone needed
- 2026-12-25 — GitHub Actions runs the tests on Ubuntu 22.04 and 24.04 — directly on the runner, no Docker
- 2026-12-25 — `install.sh` copies the file and adds the load line — manual steps were easy to miss on updates
- 2026-12-25 — Color and relative folders in the list (R19, R7) — full paths made `-r` hard to scan
- 2026-12-25 — R16–R18 added — the user asked for security during the build
- 2026-12-25 — The recorder builds each entry inside the shell — command text never appears in the process list
- 2026-12-25 — One shell file, no Docker and no compiled program — works on any processor type with nothing to install
- 2026-12-25 — Plain text log read with `awk` — present on base Linux installs; a database is one more dependency
- 2026-12-25 — bash uses the prompt hook, not the `DEBUG` trap — the trap fires for each part of a pipeline and clashes with other tools
- 2026-12-25 — `REMDIR_FILE` sets the log location — for home folders that are shared or synced
- 2026-12-25 — Tests drive real interactive bash and zsh from `test.sh` — hooks only run in interactive shells

## Out of scope
- See the list in `SPEC.md`
