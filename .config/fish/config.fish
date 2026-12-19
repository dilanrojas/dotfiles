### Fish configuration file

# Greeting
set fish_greeting ""

# Aliases
alias fetch pfetch
alias ls "ls -l --color=auto --group-directories-first"
alias cat bat
alias tkn "cat ~/Documents/Files/GitToken.txt"
alias n nvim

alias cputemp "sensors | grep Core"
alias rich "rich --pager --theme one-dark --padding 3,10,3,10"

alias update "sudo pacman -Syu && yay -Syu"
alias i "sudo pacman -S --noconfirm"
alias s "pacman -Ss"
alias r "sudo pacman -Rns"
alias yi "yay -S --noconfirm"
alias ys "yay -Ss"
alias yr "yay -Rns"

# git
alias g git

# Systemd
alias start "sudo systemctl start"
alias startu "systemctl --user start"
alias enable "sudo systemctl enable"
alias enableu "systemctl --user enable"
alias stop "sudo systemctl stop"
alias stopu "systemctl --user stop"
alias disable "sudo systemctl disable"
alias disableu "systemctl --user disable"
alias sstatus "systemctl status"
alias sstatusu "systemctl --user status"

alias mount "udisksctl mount -b"
alias umount "udisksctl unmount -b"

# PATH
fish_add_path ~/.local/bin/

# Prompt
starship init fish | source

if test -f ~/.config/sway/env.fish
    source ~/.config/sway/env.fish
end
