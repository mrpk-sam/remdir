# remdir

Shell history for the current folder. Works in bash 4.4+, zsh 5+ and fish 3+.

```
~/projects/site$ remdir
    1  npm install
    2  npm run build
    3  git push
```

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/mrpk-sam/remdir/main/install.sh | sh
```

Open a new terminal. Recording starts here: older history has no folder information. Run the same line again to update.

The installer needs no `sudo`. It saves `remdir.sh` as `~/.remdir.sh` and adds `. ~/.remdir.sh` to `~/.bashrc` or `~/.zshrc`. If fish is installed, it also adds `~/.config/fish/conf.d/remdir.fish`, which needs bash on the machine but not as your shell. All shells share one history. In bash, keep that line after anything else that sets `PROMPT_COMMAND`.

To read the code first:

```sh
git clone https://github.com/mrpk-sam/remdir
remdir/install.sh
```

## Use

| Command | Result |
|---|---|
| `remdir` | Commands run in this folder, oldest first |
| `remdir 20` | The last 20 |
| `remdir -r` | Includes subfolders. Each number is the entry's number in its own folder |
| `remdir -d 5` | Deletes entry 5 |
| `remdir -c` | Deletes all entries of this folder, after asking |
| `remdir -h` | Options |

- With `-r`, `.` is this folder and `./api` is a subfolder.
- Color shows only in a terminal. Set `NO_COLOR=1` to turn it off.
- `cd` is listed in the folder it was typed in.
- In bash, `exit` and commands cut off by closing the terminal are not recorded.
- Renaming a folder does not move its history.

## Security

- The log, `~/.remdir_history`, is plain text that only you (and root) can read. Commands are stored as typed, **including any password in them**.
- Start a command with a space to keep it out of the log. The shell's own history has separate settings for this: `HISTCONTROL=ignorespace` in bash, `setopt HIST_IGNORE_SPACE` in zsh. fish always leaves such commands out.
- Nothing is recorded in fish's private mode.
- `remdir -d N` removes an entry from this log only. Remove it from the shell's own history too, and change the password.
- Only the installer uses the network. `remdir` itself never does.
- Recorded text is never run.
- Control codes in commands and folder names are shown as plain characters, so they can't alter the terminal.
- A log that is a symlink, or that is owned by someone else or in a folder owned by someone else, is not used.

To keep the log elsewhere, set an absolute path before the load line: `REMDIR_FILE=/path/to/log`. In fish: `set -Ux REMDIR_FILE /path/to/log`.

## Remove

```sh
curl -fsSL https://raw.githubusercontent.com/mrpk-sam/remdir/main/uninstall.sh | sh
```

The recorded history stays in `~/.remdir_history` until you delete it.

## Test

`./test.sh` needs all three shells. `./test.sh bash`, `./test.sh zsh` or `./test.sh fish` tests one. It needs `script` and `curl`.

## License

MIT
