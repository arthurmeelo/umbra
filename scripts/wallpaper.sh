#!/usr/bin/env bash
set -euo pipefail

state="$HOME/.local/state/umbra/wallpaper"
dirs=("$(dirname "$(realpath "$0")")/../assets/wallpapers" "$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")/Wallpapers")

list() {
    find "${dirs[@]}" -maxdepth 1 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) 2>/dev/null | sort
}

apply() {
    [[ -f "$1" ]] || { echo "not a file: $1" >&2; exit 1; }
    mkdir -p "$(dirname "$state")"
    realpath "$1" >"$state"
}

case "${1:-pick}" in
    pick)
        pkill -x fuzzel && exit 0
        files=$(list)
        choice=$(sed 's|.*/||' <<<"$files" | fuzzel --dmenu --prompt '󰸉  ' --placeholder 'Wallpaper') || exit 0
        apply "$(grep -m1 -F "/$choice" <<<"$files")"
        ;;
    random) apply "$(list | shuf -n1)" ;;
    set) apply "$2" ;;
    *) echo "usage: $0 pick|random|set <file>" >&2; exit 2 ;;
esac
