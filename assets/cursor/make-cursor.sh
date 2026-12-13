#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"
OUT="$HOME/gooseos/dotfiles/icons/.local/share/icons/GooseOS"
mkdir -p "$OUT/cursors" build

for s in 24 32 48 64; do
  rsvg-convert -w $s -h $s goose-arrow.svg -o build/$s.png
done

# size  hotspot-x  hotspot-y  file   (the tip is at 4,4 on the 32px grid)
cat > build/left_ptr.cfg <<EOF
24 3 3 build/24.png
32 4 4 build/32.png
48 6 6 build/48.png
64 8 8 build/64.png
EOF

xcursorgen build/left_ptr.cfg "$OUT/cursors/left_ptr"
( cd "$OUT/cursors" && for n in default arrow top_left_arrow; do ln -sf left_ptr "$n"; done )

cat > "$OUT/index.theme" <<EOF
[Icon Theme]
Name=GooseOS
Comment=GooseOS command arrow
Inherits=Bibata-Modern-Classic
EOF
echo "Installed GooseOS cursor theme to $OUT"

# Copy for the login screen: system files must live inside nixos/ (see configuration.nix, gooseCursor).
SYS="$HOME/gooseos/nixos/cursor"
rm -rf "$SYS/GooseOS" && mkdir -p "$SYS" && cp -a "$OUT" "$SYS/"
echo "Copied to $SYS/GooseOS (run 'sudo nixos-rebuild test' to update the login screen)"
