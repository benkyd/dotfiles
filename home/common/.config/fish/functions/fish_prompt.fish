# ⋊> [user@host ⋊>] cwd [on branch ⨯|↑|↓|⥄|◦]
# Oh My Fish's default theme, without needing OMF. Red ⋊> after a failed command.
function fish_prompt
    set -l last_status $status
    set -l normal (set_color normal)
    set -l prompt_colour (set_color cyan)
    if test $last_status -ne 0
        set prompt_colour (set_color $fish_color_error 2>/dev/null; or set_color red --bold)
    end
    set -l dir_colour (set_color $fish_color_quote 2>/dev/null; or set_color brown)
    set -l repo_colour (set_color $fish_color_cwd 2>/dev/null; or set_color green)

    set -l prompt "⋊>"
    if test -n "$SSH_CLIENT$SSH_TTY"
        set prompt "⋊> $USER@"(prompt_hostname)" ⋊>"
    end
    echo -n -s $prompt_colour $prompt $normal " " $dir_colour (prompt_pwd) $normal

    set -l branch (command git symbolic-ref --short HEAD 2>/dev/null; or command git rev-parse --short HEAD 2>/dev/null)
    if test -n "$branch"
        echo -n -s " on " $repo_colour $branch $normal " "
        if not command git diff-index --cached --quiet HEAD -- 2>/dev/null
            or not command git diff --no-ext-diff --quiet --exit-code 2>/dev/null
            echo -n "⨯"
        else
            set -l counts (command git rev-list --count --left-right "@{upstream}...HEAD" 2>/dev/null)
            switch "$counts"
                case "0"\t"0"
                    echo -n "◦"
                case "*"\t"0"
                    echo -n "↓"
                case "0"\t"*"
                    echo -n "↑"
                case "*"\t"*"
                    echo -n "⥄"
            end
        end
    end
    echo -n " "
end
