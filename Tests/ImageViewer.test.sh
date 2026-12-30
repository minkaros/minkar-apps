# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# Image Viewer (Atlas, A6a): one picture (red, green, blue and white
# quarters) made with ffmpeg as PNG, JPEG, TIFF, GIF, BMP and WebP, each
# opened in the viewer and its quarters read off the screen; turned right,
# the blue quarter is top left; the slideshow on the whole screen, ended
# with Escape.

iv_tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# The viewer's image window (its utility panels are smaller).
iv_window() { guest '/usr/local/bin/wsctl windows' | awk '$NF == "ImageViewer" && $4 == "yes" && $3 == 0 { print $5, $6; exit }'; }
iv_whole() { guest '/usr/local/bin/wsctl windows' | awk '$NF == "ImageViewer" && $4 == "yes" && $5 == "0,0" && $6 == "1024x768" { n++ } END { print n + 0 }'; }
# iv_quarters DX DY: the colours DX and DY away from the image's middle,
# the image centred in the window below its 22-point title bar: top left,
# top right, bottom left, bottom right.
iv_quarters() {
	local frame origin size x y
	frame=$(iv_window); origin=${frame% *}; size=${frame#* }
	x=$((${origin%,*} + ${size%x*} / 2)); y=$((${origin#*,} + 22 + (${size#*x} - 22) / 2))
	guest_screen "$WORK/iv.ppm" > /dev/null
	python3 -I "$iv_tests/pixels.py" "$WORK/iv.ppm" $((x - $1)),$((y - $2)) $((x + $1)),$((y - $2)) \
	    $((x - $1)),$((y + $2)) $((x + $1)),$((y + $2))
}
# Each component near what it should be (JPEG's are close, not exact).
iv_near() {
	python3 -I - "$1" "$2" <<'EOF'
import sys
got, want = ([tuple(map(int, q.split(','))) for q in a.split()] for a in sys.argv[1:])
print('yes' if len(got) == len(want) and all(abs(a - b) <= 40 for g, w in zip(got, want) for a, b in zip(g, w)) else 'no')
EOF
}

geq="r='if(eq(lt(X,W/2),lt(Y,H/2)),255,0)':g='if(gte(X,W/2),255,0)':b='if(gte(Y,H/2),255,0)'"
mkdir -p "$WORK/iv"
made=1
for f in png:png jpg:mjpeg tiff:tiff gif:gif bmp:bmp webp:libwebp; do
	extra=
	case $f in
	webp:*) extra="-lossless 1" ;;
	jpg:*) extra="-q:v 2" ;;
	esac
	ffmpeg -v error -y -f lavfi -i color=black:s=160x120 -vf "format=rgb24,geq=$geq" -frames:v 1 \
	    -c:v "${f#*:}" $extra "$WORK/iv/quarters.${f%%:*}" 2> "$WORK/iv/ffmpeg-${f%%:*}.txt" || made=0
done
expect_eq "ffmpeg makes the picture in the six formats" "1" "$made"
guest 'rm -rf /tmp/iv; mkdir -p /tmp/iv' > /dev/null
for ext in png jpg tiff gif bmp webp; do
	guest_put "$WORK/iv/quarters.$ext" /tmp/iv/quarters.$ext
done
guest "chmod 644 /tmp/iv/*; for i in \$(seq 30); do pgrep -x Dock >/dev/null && break; sleep 1; done; sleep 2" > /dev/null

for ext in png jpg tiff gif bmp webp; do
	guest "open -a /System/Applications/ImageViewer.app /tmp/iv/quarters.$ext; sleep 4" > /dev/null
	got=$(iv_quarters 40 30)
	expect_eq "$ext: its quarters on the screen ($got)" "yes" \
	    "$(iv_near "$got" "255,0,0 0,255,0 0,0,255 255,255,255")"
	if [ "$ext" = png ]; then
		guest_combo meta_l r > /dev/null; sleep 1.5
		got=$(iv_quarters 30 40)
		expect_eq "turned right: blue top left, red top right ($got)" "yes" \
		    "$(iv_near "$got" "0,0,255 255,0,0 255,255,255 0,255,0")"
		expect_match "and its window as tall as the turned image" ' [0-9]+x182$' "$(iv_window)"
	fi
	guest_combo meta_l w > /dev/null; sleep 1
done

# The slideshow: the folder's images on the whole screen, over black.
guest "open -a /System/Applications/ImageViewer.app /tmp/iv/quarters.png; sleep 4" > /dev/null
guest_combo shift meta_l f > /dev/null; sleep 2
expect_eq "the slideshow covers the screen" "1" "$(iv_whole)"
guest_keys esc > /dev/null; sleep 1.5
expect_eq "Escape ends it" "0" "$(iv_whole)"
guest_combo meta_l w > /dev/null
guest 'pkill -x ImageViewer; rm -rf /tmp/iv' > /dev/null
