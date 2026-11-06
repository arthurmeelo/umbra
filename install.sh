#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"

command -v pacman >/dev/null || { echo "install.sh só funciona no Arch (pacman)" >&2; exit 1; }

pkgs=(
    hyprlock hyprsunset hyprshot grim slurp wl-clipboard cliphist fuzzel
    libqalculate brightnessctl libnotify imagemagick tesseract tesseract-data-eng
    kitty python iproute2 xdg-utils qt6-imageformats qt6-multimedia ttf-jetbrains-mono-nerd
    docker github-cli go
)
command -v qs >/dev/null || pkgs+=(quickshell)
aur=(otf-space-grotesk ttf-material-symbols-variable-git)

sudo pacman -S --needed "${pkgs[@]}"

helper=$(command -v yay || command -v paru || true)
if [[ -n $helper ]]; then
    "$helper" -S --needed "${aur[@]}"
else
    echo "Sem yay/paru: instale do AUR ${aur[*]}" >&2
fi

(cd bridge/wa && go build -o umbra-wa .)
[[ -x bridge/ig/.venv/bin/python ]] || python3 -m venv bridge/ig/.venv
bridge/ig/.venv/bin/pip install -q -r bridge/ig/requirements.txt

compgen -G "assets/wallpapers/*.jpg" >/dev/null || assets/gen-wallpapers.sh

echo "Pronto. Falta: hl.env(\"qsConfig\", \"umbra\") em ~/.config/hypr/custom/variables.lua, os binds do README e gh auth login."
