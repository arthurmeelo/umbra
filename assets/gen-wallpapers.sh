#!/usr/bin/env bash
set -euo pipefail
out="$(dirname "$(realpath "$0")")/wallpapers"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$out"

render() { # name width height glow_x glow_y seed
    local name=$1 w=$2 h=$3 gx=$4 gy=$5 seed=$6
    local r=$(( (w > h ? w : h) ))
    magick -size $((w/6))x$((h/6)) -seed "$seed" plasma:fractal -colorspace gray -blur 0x10 -auto-level \
        -resize "${w}x${h}!" -blur 0x6 "$tmp/field.png"
    magick "$tmp/field.png" -fx 'abs(sin(u*3.14159*18)) < 0.05 ? 1 : 0' -blur 0x0.7 "$tmp/lines.png"
    magick -size "${w}x${h}" -define gradient:center="$gx,$gy" -define gradient:radii="$((r*7/10)),$((r*6/10))" \
        radial-gradient:white-black -evaluate pow 2.2 "$tmp/glow.png"
    magick -size "${w}x${h}" -define gradient:center="$gx,$gy" -define gradient:radii="$((r*9/10)),$((r*8/10))" \
        radial-gradient:'#1f1610'-'#0c0d0f' "$tmp/base.png"
    magick "$tmp/lines.png" "$tmp/glow.png" -compose multiply -composite -level 0,60% "$tmp/mask.png"
    magick "$tmp/base.png" \( -size "${w}x${h}" xc:'#d9a066' "$tmp/mask.png" -alpha off -compose copyopacity -composite -channel A -evaluate multiply 0.42 +channel \) \
        -compose over -composite \
        \( -size "${w}x${h}" xc:gray50 -seed "$seed" +noise gaussian -colorspace gray -channel A -evaluate set 5% +channel \) -compose softlight -composite \
        -quality 92 "$out/$name.jpg"
}

render umbra-ember 3840 2160 2900 1700 7
render umbra-ember-portrait 2160 3840 1500 3000 7
render umbra-ash 3840 2160 900 400 23
echo "wallpapers in $out"
