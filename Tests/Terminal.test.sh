# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# Terminal (Atlas, A1): its sessions on libvterm, built from
# its sources with a test main (libvterm's from $CACHE): colors, UTF-8, cursor movement, the alternate
# screen, scrollback, the keyboard into a program, a resize (SIGWINCH);
# its preferences, in English and Spanish; and open -a Terminal.

tm_tests=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
app_src=$tm_tests/../Terminal
vterm=$(sh "$app_src/libvterm/fetch.sh" "${CACHE:-$WORK/cache}" 2>/dev/null)
bin=$WORK/terminal-test
if [ -d "$vterm" ] && guest_cc "$bin" "$tm_tests/terminal.m" "$app_src/TMSession.m" \
    "$vterm"/src/*.c -I"$app_src" -I"$vterm/include" -I"$vterm/src" \
    -fobjc-arc -framework Foundation -lobjc 2> "$WORK/terminal.cc.txt"; then
	ok "the terminal's sessions build"
	guest_put "$bin" /tmp/terminal-test
	out=$(guest 'cd /tmp; timeout 90 /tmp/terminal-test 2>/dev/null')
	expect_match "a red character, then the default color" '^color char=R red=1 default=0$' "$out"
	expect_match "the character after it in the default color" '^after char=N default=1$' "$out"
	expect_match "UTF-8 (ñ)" '^utf8 U\+00F1$' "$out"
	expect_match "cursor movement (CUP)" '^moved X$' "$out"
	expect_match "the cursor shape a program asks for (DECSCUSR 6: a bar)" '^cursor shape before=0 after=3$' "$out"
	expect_match "the alternate screen, and the main one back after it" '^alternate seen=1 text=ALT back=main$' "$out"
	expect_match "lines scrolled off the top are kept" '^scrollback lines>=77=1 first=1$' "$out"
	expect_match "the keyboard reaches the program" '^keyboard 1$' "$out"
	expect_match "a resize: the program hears SIGWINCH and the new size" \
	    '^resize before=24 80 after=30 100 size=100x30$' "$out"

	app=$WORK/Terminal.app
	rm -rf "$app"
	mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
	cp "$app_src/Info.plist" "$app/Contents/"
	cp -R "$app_src/en.lproj" "$app_src/es.lproj" "$app/Contents/Resources/"
	if guest_cc "$app/Contents/MacOS/Terminal" "$tm_tests/terminal-prefs.m" \
	    "$app_src/TMPreferences.m" "$app_src/TMPreferencesController.m" "$app_src/TMWindowController.m" \
	    "$app_src/TMTerminalView.m" "$app_src/TMSession.m" "$vterm"/src/*.c -I"$app_src" "$app_src/../AppsCommon/BarToolbar.m" -I"$app_src/../AppsCommon" \
	    -I"$vterm/include" -I"$vterm/src" -fobjc-arc -framework Cocoa -framework CoreText -framework CoreGraphics -lobjc \
	    2> "$WORK/terminal-prefs.cc.txt"; then
		ok "the preferences build"
		tar -C "$WORK" -cf "$WORK/Terminal.tar" Terminal.app
		guest_put "$WORK/Terminal.tar" /tmp/Terminal.tar
		guest 'rm -rf /tmp/Terminal.app; tar -C /tmp -xf /tmp/Terminal.tar'
		run() { guest "cd /tmp; timeout 90 /tmp/Terminal.app/Contents/MacOS/Terminal $1 2>/dev/null"; }
		# A frame saved with other rows and columns, as an earlier window
		# leaves: the preferences' win (28 Dec 2026).
		guest 'defaults write org.minkar.Terminal "NSWindow frame Terminal Window {{0, 0}, {1024, 768}}" "{{218, 204}, {587, 360}}"
defaults delete org.minkar.Terminal "Terminal Window Grid" 2>/dev/null; true'
		out=$(run "")
		expect_match "the factory values" \
		    '^factory size=13 columns=80 rows=24 scrollback=10000 scheme=Light shell=- exit=0 bell=0$' "$out"
		expect_match "the factory font and cursor" '^factory font=Agave-Regular cursor=0 blink=1$' "$out"
		expect_match "the Preferences window, its tabs and menus" \
		    '^window Preferences tabs General,Text exit=Close the tab,Close if it exited cleanly,Don.t close scheme=Light,Dark,Custom$' "$out"
		expect_match "a click on a tab's edge selects it (NSTabView)" '^tab hit=Text$' "$out"
		expect_match "the controls write their preferences, clamped" \
		    '^controls columns=100 rows=5 field=5 bell=1 posted>=3=1$' "$out"
		expect_match "a new window has the columns and rows asked for" '^window size=100x30$' "$out"
		expect_match "the Dark scheme reaches an open terminal" '^dark scheme=Dark background=#1C2023 red=#E5605A$' "$out"
		expect_match "a color picked by hand: Custom, at once" '^custom scheme=Custom red=#FF0000 popup=2$' "$out"
		expect_match "the text size reaches an open terminal, which keeps its grid" '^font size=16 grid=100x30$' "$out"
		expect_match "the font menu: fixed-pitch families, one item each" '^fonts agave=1 dejavu=1 weights=0$' "$out"
		expect_match "another font reaches an open terminal, which keeps its grid" '^font name=DejaVu.* grid=100x30$' "$out"
		expect_match "the cursor's shape and blink from the preferences" '^cursor shape=2 blink=0$' "$out"
		expect_match "the scrollback's length" '^scrollback limit=50$' "$out"
		expect_match "a text size out of range is clamped" '^font clamped=36$' "$out"
		expect_match "the shell from the preferences" '^shell title=sh$' "$out"
		expect_match "Don't close: the tab stays with how the program ended" '^keep open tabs=1 message=\[Process exited with status 3\]$' "$out"
		expect_match "Close if it exited cleanly: closed after exit 0" '^close if clean tabs=0$' "$out"
		expect_match "the Preferences window opens again after it is closed" '^reopened same=1 visible=1$' "$out"
		expect_match "Restore Defaults" '^restored scheme=Light columns=80 shell=- field=80$' "$out"
		out=$(run "-AppleLanguages '(es)'")
		expect_match "in Spanish: the window, its tabs and menus" \
		    '^window Preferencias tabs General,Texto exit=Cerrar la pestaña,Cerrar si terminó sin errores,No cerrar scheme=Claro,Oscuro,Personalizado$' "$out"
		expect_match "in Spanish: the program's end" '^keep open tabs=1 message=\[El proceso terminó con el estado 3\]$' "$out"
		guest 'rm -rf /tmp/Terminal.app /tmp/Terminal.tar; defaults delete org.minkar.Terminal 2>/dev/null; true'
	else
		fail "the preferences build ($(head -3 "$WORK/terminal-prefs.cc.txt"))"
	fi

	guest 'killall Terminal 2>/dev/null; open -a Terminal </dev/null >/dev/null 2>&1; sleep 4'
	expect_match "open -a Terminal starts it" 'Terminal' "$(guest 'ps -axo comm | grep -m1 Terminal.app')"
	guest 'killall Terminal 2>/dev/null; true'
else
	fail "the terminal's sessions build ($(head -3 "$WORK/terminal.cc.txt" 2>/dev/null))"
fi
