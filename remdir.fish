# remdir: shell history for the current folder, for fish 3+. fish loads this
# from ~/.config/fish/conf.d. The work is done by ~/.remdir.sh, run with bash.

if status is-interactive
    # fish calls this with the line as typed, before it runs. The command goes
    # through stdin, because arguments show in the process list.
    function __remdir_fish_line --on-event fish_preexec
        # Private mode (fish --private) asks for no history.
        test -z "$fish_private_mode"; or return
        printf '%s' $argv[1] | command bash -c '
            . ~/.remdir.sh || exit
            IFS= read -r -d "" line
            __remdir_pwd
            __remdir_record "$__remdir_here" "$line"' 2>/dev/null
    end

    function remdir --description 'Commands run in this folder'
        command bash -c '. ~/.remdir.sh && remdir "$@"' remdir $argv
    end

    complete -c remdir -f
    complete -c remdir -s r -d 'Include subfolders'
    complete -c remdir -s d -x -d 'Delete an entry'
    complete -c remdir -s c -d 'Delete all entries of this folder'
    complete -c remdir -s h -d 'Show options'
end
