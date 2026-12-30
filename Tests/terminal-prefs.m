/*
 * SPDX-License-Identifier: BSD-2-Clause
 * Copyright (c) 2026 The Minkar contributors
 * Part of Minkar.
 */
/*
 * Terminal's preferences: the factory values, the
 * Preferences window's controls writing them (clamped), the schemes and
 * colors reaching a terminal at once, the window's size in columns and
 * rows, the scrollback, the shell, and what happens when it exits.
 */

#import "TMPreferences.h"
#import "TMPreferencesController.h"
#import "TMWindowController.h"

static void spin(double seconds)
{
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]];
}

static void spinUntil(BOOL (^done)(void), double seconds)
{
    NSDate *end = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while (!done() && [end timeIntervalSinceNow] > 0)
        spin(0.05);
}

static NSString *hexOfIndex(TMSession *s, int index)
{
    VTermColor c;
    uint8_t r, g, b;

    vterm_color_indexed(&c, index);
    [s getRed:&r green:&g blue:&b ofColor:c];
    return [NSString stringWithFormat:@"#%02X%02X%02X", r, g, b];
}

int main(int argc, const char *argv[])
{
    @autoreleasepool {
        [NSApplication sharedApplication];
        TMPreferences *prefs = [TMPreferences sharedPreferences];
        __block int posted = 0;

        [prefs restoreDefaults];
        printf("factory size=%g columns=%d rows=%d scrollback=%ld scheme=%s shell=%s exit=%ld bell=%ld\n",
            prefs.fontSize, prefs.columns, prefs.rows, (long)prefs.scrollbackLines, [prefs.scheme UTF8String],
            [prefs.shell length] ? [prefs.shell UTF8String] : "-", (long)prefs.shellExitAction, (long)prefs.bell);
        printf("factory font=%s cursor=%ld blink=%d\n", [prefs.fontName UTF8String], (long)prefs.cursorShape,
            prefs.cursorBlink);
        [[NSNotificationCenter defaultCenter] addObserverForName:TMPreferencesDidChangeNotification object:nil
            queue:nil usingBlock:^(NSNotification *n) { posted++; }];

        TMPreferencesController *pc = [TMPreferencesController sharedController];
        [pc showWindow:nil];
        spin(0.3);
        NSMutableArray *tabs = [NSMutableArray array];
        for (NSTabViewItem *item in [pc.tabView tabViewItems])
            [tabs addObject:[item label]];
        printf("window %s tabs %s exit=%s scheme=%s\n", [[[pc window] title] UTF8String],
            [[tabs componentsJoinedByString:@","] UTF8String],
            [[[pc.exitPopUp itemTitles] componentsJoinedByString:@","] UTF8String],
            [[[pc.schemePopUp itemTitles] componentsJoinedByString:@","] UTF8String]);

        /* A click on a tab picks it past its label's text too: 2 points at each side and 3 below. */
        NSTabViewItem *text = [pc.tabView tabViewItemAtIndex:1];
        NSRect all = [pc.tabView bounds];
        BOOL (^on)(CGFloat, CGFloat) = ^BOOL(CGFloat x, CGFloat y) {
            return NSPointInRect(NSMakePoint(x, y), all) && [pc.tabView tabViewItemAtPoint:NSMakePoint(x, y)] == text;
        };
        NSRect hit = NSZeroRect;
        for (CGFloat y = NSMinY(all) + 4.5; y < NSMaxY(all) && NSIsEmptyRect(hit); y += 8)
            for (CGFloat x = NSMinX(all) + 4.5; x < NSMaxX(all) && NSIsEmptyRect(hit); x += 8)
                if (on(x, y)) {
                    CGFloat x0 = x, x1 = x, y0 = y, y1 = y;
                    while (on(x0 - 1, y)) x0--;
                    while (on(x1 + 1, y)) x1++;
                    while (on(x, y0 - 1)) y0--;
                    while (on(x, y1 + 1)) y1++;
                    hit = NSMakeRect(x0 - 0.5, y0 - 0.5, x1 - x0 + 1, y1 - y0 + 1);
                }
        NSSize label = [text sizeOfLabel:NO];
        BOOL past = NSWidth(hit) >= label.width + 4 && NSHeight(hit) >= label.height + 3;
        printf("tab hit=%s\n", past ? [[text identifier] description].UTF8String : "none");

        /* Controls write their preference; a value out of range is clamped. */
        [pc.columnsField setStringValue:@"100"];
        [pc.columnsField sendAction:[pc.columnsField action] to:[pc.columnsField target]];
        [pc.rowsField setStringValue:@"2"];
        [pc.rowsField sendAction:[pc.rowsField action] to:[pc.rowsField target]];
        [pc.bellPopUp selectItemAtIndex:1];
        [pc.bellPopUp sendAction:[pc.bellPopUp action] to:[pc.bellPopUp target]];
        printf("controls columns=%d rows=%d field=%s bell=%ld posted>=3=%d\n", prefs.columns, prefs.rows,
            [[pc.rowsField stringValue] UTF8String], (long)prefs.bell, posted >= 3);
        prefs.rows = 30;

        /* A window of 100 × 30, and its terminal following the scheme. */
        TMWindowController *wc = [[TMWindowController alloc] initWithArguments:nil];
        [wc showWindow:nil];
        spin(0.5);
        TMTerminalView *t = wc.currentTerminal;
        printf("window size=%dx%d\n", t.session.columns, t.session.rows);
        [pc.schemePopUp selectItemAtIndex:1];
        [pc.schemePopUp sendAction:[pc.schemePopUp action] to:[pc.schemePopUp target]];
        printf("dark scheme=%s background=%s red=%s\n", [prefs.scheme UTF8String],
            [TMHexOfColor(prefs.backgroundColor) UTF8String], [hexOfIndex(t.session, 1) UTF8String]);
        NSColorWell *well = pc.paletteWells[1];
        [well setColor:[NSColor colorWithSRGBRed:1 green:0 blue:0 alpha:1]];
        [well sendAction:[well action] to:[well target]];
        printf("custom scheme=%s red=%s popup=%ld\n", [prefs.scheme UTF8String],
            [hexOfIndex(t.session, 1) UTF8String], (long)[pc.schemePopUp indexOfSelectedItem]);
        /* A new size or font: the window keeps its rows and columns. */
        prefs.fontSize = 16;
        spin(0.3);
        printf("font size=%g grid=%dx%d\n", t.fontSize, t.session.columns, t.session.rows);
        NSInteger dejavu = [pc.fontPopUp indexOfItemWithTitle:@"DejaVu Sans Mono"];
        BOOL weights = NO;
        for (NSString *title in [pc.fontPopUp itemTitles])
            weights |= [title hasSuffix:@"Medium"] || [title hasSuffix:@"Light"] || [title hasSuffix:@"Bold"];
        printf("fonts agave=%d dejavu=%d weights=%d\n", [pc.fontPopUp indexOfItemWithTitle:@"Agave"] >= 0,
            dejavu >= 0, weights);
        prefs.fontSize = 12;
        if (dejavu >= 0) {
            [pc.fontPopUp selectItemAtIndex:dejavu];
            [pc.fontPopUp sendAction:[pc.fontPopUp action] to:[pc.fontPopUp target]];
            spin(0.3);
        }
        printf("font name=%s grid=%dx%d\n", [prefs.fontName UTF8String], t.session.columns, t.session.rows);
        [pc.cursorShapePopUp selectItemAtIndex:2];
        [pc.cursorShapePopUp sendAction:[pc.cursorShapePopUp action] to:[pc.cursorShapePopUp target]];
        [pc.cursorBlinkButton setState:NSOffState];
        [pc.cursorBlinkButton sendAction:[pc.cursorBlinkButton action] to:[pc.cursorBlinkButton target]];
        printf("cursor shape=%ld blink=%d\n", (long)prefs.cursorShape, prefs.cursorBlink);
        prefs.scrollbackLines = 50;
        printf("scrollback limit=%lu\n", (unsigned long)t.session.scrollbackLimit);
        prefs.fontSize = 99;
        printf("font clamped=%g\n", prefs.fontSize);

        /* The shell from the preferences: in the title. */
        prefs.shell = @"/bin/sh";
        TMWindowController *shellWindow = [[TMWindowController alloc] initWithArguments:nil];
        printf("shell title=%s\n", [[[shellWindow window] title] rangeOfString:@" — sh — "].location != NSNotFound ? "sh" :
            [[[shellWindow window] title] UTF8String]);
        [[shellWindow window] close];

        /* When the shell exits: kept with a line, or closed. */
        prefs.shellExitAction = TMShellExitKeepOpen;
        TMWindowController *keep = [[TMWindowController alloc] initWithArguments:@[ @"/bin/sh", @"-c", @"exit 3" ]];
        [keep showWindow:nil];
        spinUntil(^{ return keep.currentTerminal.session.exited; }, 10);
        spin(0.3);
        NSString *last = @"";
        for (NSString *line in [[keep.currentTerminal.session screenText] componentsSeparatedByString:@"\n"])
            if ([line length])
                last = line;
        printf("keep open tabs=%lu message=%s\n", (unsigned long)[keep.terminals count], [last UTF8String]);
        prefs.shellExitAction = TMShellExitCloseIfClean;
        TMWindowController *clean = [[TMWindowController alloc] initWithArguments:@[ @"/bin/sh", @"-c", @"exit 0" ]];
        [clean showWindow:nil];
        spinUntil(^{ return (BOOL)([clean.terminals count] == 0); }, 10);
        printf("close if clean tabs=%lu\n", (unsigned long)[clean.terminals count]);

        /* Closed and shown again: the same window. */
        NSWindow *before = [pc window];
        [[pc window] close];
        spin(0.2);
        [pc showWindow:nil];
        spin(0.2);
        printf("reopened same=%d visible=%d\n", [pc window] == before, [[pc window] isVisible]);

        [pc restoreDefaults:nil];
        printf("restored scheme=%s columns=%d shell=%s field=%s\n", [prefs.scheme UTF8String], prefs.columns,
            [prefs.shell length] ? [prefs.shell UTF8String] : "-", [[pc.columnsField stringValue] UTF8String]);
    }
    return 0;
}
