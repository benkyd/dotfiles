if test -d /opt/homebrew/bin
    fish_add_path /opt/homebrew/bin/
end
# the dotfiles' own scripts (pc, keepawake, clip, ...) and pipx/uv tools
fish_add_path $HOME/bin $HOME/.local/bin

if status is-interactive
    alias v 'nvim'
end
