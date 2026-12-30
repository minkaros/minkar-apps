/*
 * SPDX-License-Identifier: BSD-2-Clause
 * Copyright (c) 2026 The Minkar contributors
 * Part of Minkar.
 */
/*
 * Terminal: its sessions on libvterm, with no
 * window. Colors, UTF-8, cursor movement, the alternate screen, the
 * scrollback, the keyboard into a program, and a resize the program
 * hears (SIGWINCH).
 */

#import "TMSession.h"

@interface Watcher : NSObject <TMSessionDelegate>
@property BOOL exited;
@end

@implementation Watcher
- (void)session:(TMSession *)s didDamageRect:(VTermRect)r {}
- (void)sessionDidMoveCursor:(TMSession *)s {}
- (void)session:(TMSession *)s didChangeTitle:(NSString *)t {}
- (void)sessionDidRing:(TMSession *)s {}
- (void)sessionScrollbackDidChange:(TMSession *)s {}
- (void)session:(TMSession *)s didExitWithStatus:(int)status { self.exited = YES; }
@end

static void spinUntil(BOOL (^done)(void), double seconds)
{
    NSDate *end = [NSDate dateWithTimeIntervalSinceNow:seconds];
    while (!done() && [end timeIntervalSinceNow] > 0)
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
}

static TMSession *run(NSString *script, Watcher *w, int rows, int columns)
{
    TMSession *s = [[TMSession alloc] initWithRows:rows columns:columns
        arguments:@[ @"/bin/sh", @"-c", script ] directory:@"/tmp"];
    s.delegate = w;
    return s;
}

int main(int argc, const char *argv[])
{
    @autoreleasepool {
        Watcher *w = [Watcher new];
        VTermScreenCell cell;
        uint8_t r, g, b;

        TMSession *s = run(@"printf '\\033[31mR\\033[0mN \\303\\261and\\303\\272\\n'; printf '\\033[5;10HX'; sleep 1", w, 24, 80);
        spinUntil(^{ return w.exited; }, 10);
        [s getCell:&cell row:0 column:0];
        [s getRed:&r green:&g blue:&b ofColor:cell.fg];
        printf("color char=%c red=%d default=%d\n", (char)cell.chars[0], r > 128 && g < 64 && b < 64,
            VTERM_COLOR_IS_DEFAULT_FG(&cell.fg));
        [s getCell:&cell row:0 column:1];
        printf("after char=%c default=%d\n", (char)cell.chars[0], VTERM_COLOR_IS_DEFAULT_FG(&cell.fg));
        [s getCell:&cell row:0 column:3];
        printf("utf8 U+%04X\n", cell.chars[0]);
        [s getCell:&cell row:4 column:9];
        printf("moved %c\n", (char)cell.chars[0]);

        /* The cursor shape a program asks for (DECSCUSR); the block a
           session starts with is not one. */
        w.exited = NO;
        int before = -1;
        s = run(@"sleep 0.5; printf '\033[6 q'; sleep 1", w, 24, 80);
        before = s.cursorShape;
        spinUntil(^{ return w.exited; }, 10);
        printf("cursor shape before=%d after=%d\n", before, s.cursorShape);

        w.exited = NO;
        s = run(@"printf 'main\\n\\033[?1049h'; printf 'ALT'; sleep 1; printf '\\033[?1049l'; sleep 1", w, 24, 80);
        __block BOOL sawAlternate = NO;
        __block NSString *alternateText = @"";
        spinUntil(^{
            NSString *text = [s screenText];
            if (s.alternateScreen && !sawAlternate && [text rangeOfString:@"ALT"].location != NSNotFound) {
                sawAlternate = YES;
                alternateText = [text rangeOfString:@"main"].location == NSNotFound ? @"ALT" : @"ALT+main";
            }
            return w.exited;
        }, 10);
        printf("alternate seen=%d text=%s back=%s\n", sawAlternate, [alternateText UTF8String],
            [[[s screenText] componentsSeparatedByString:@"\n"][0] UTF8String]);

        w.exited = NO;
        s = run(@"seq 1 100; sleep 1", w, 24, 80);
        spinUntil(^{ return w.exited; }, 10);
        printf("scrollback lines>=77=%d first=%s\n", s.scrollbackCount >= 77,
            [[s textFromLine:0 column:0 toLine:0 column:79] UTF8String]);

        w.exited = NO;
        s = run(@"read x; echo got:$x", w, 24, 80);
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
        [s sendCharacter:'h' modifiers:VTERM_MOD_NONE];
        [s sendCharacter:'i' modifiers:VTERM_MOD_NONE];
        [s sendKey:VTERM_KEY_ENTER modifiers:VTERM_MOD_NONE];
        spinUntil(^{ return w.exited; }, 10);
        printf("keyboard %d\n", [[s screenText] rangeOfString:@"got:hi"].location != NSNotFound);

        w.exited = NO;
        s = run(@"trap 'stty size' WINCH; stty size; sleep 2; sleep 2", w, 24, 80);
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.7]];
        [s resizeToRows:30 columns:100];
        spinUntil(^{ return w.exited; }, 15);
        NSArray *lines = [[s screenText] componentsSeparatedByString:@"\n"];
        printf("resize before=%s after=%s size=%dx%d\n", [lines[0] UTF8String],
            [lines count] > 1 ? [lines[1] UTF8String] : "", s.columns, s.rows);
    }
    return 0;
}
