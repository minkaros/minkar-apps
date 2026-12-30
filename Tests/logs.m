/*
 * SPDX-License-Identifier: BSD-2-Clause
 * Copyright (c) 2026 The Minkar contributors
 * Part of Minkar.
 */
/*
 * Logs with a test main: an os_log message from a test
 * program (logs-post) appears with its subsystem, type and process; the
 * filters; the errors level; a crash report listed and read. Built into a
 * bundle with the app's Info.plist and lproj folders.
 */

#import "LGWindowController.h"

static void spin(double seconds)
{
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]];
}

static LGMessage *find(NSArray *messages, NSString *part, NSString *type)
{
    for (LGMessage *m in messages)
        if ([m.message rangeOfString:part].location != NSNotFound && (type == nil || [m.type isEqual:type]))
            return m;
    return nil;
}

int main(int argc, const char *argv[])
{
    @autoreleasepool {
        [NSApplication sharedApplication];
        LGWindowController *c = [LGWindowController new];
        spin(1);
        /* Nothing read until Start. */
        printf("idle streaming=%d messages=%lu\n", c.streaming, (unsigned long)[c.messages count]);
        [c startStreaming:nil];
        spin(2);
        printf("window %s\n", [[[c window] title] UTF8String]);

        NSString *token = [NSString stringWithFormat:@"t%d", getpid()];
        system([[NSString stringWithFormat:@"/tmp/logs-post %@", token] UTF8String]);
        LGMessage *m = nil, *e = nil;
        for (int i = 0; i < 40 && (m == nil || e == nil); i++) {
            spin(0.25);
            m = find(c.visibleMessages, token, @"Default");
            e = find(c.visibleMessages, token, @"Error");
        }
        printf("found default=%d error=%d subsystem=%s category=%s process=%s\n", m != nil, e != nil,
            [m.subsystem UTF8String], [m.category UTF8String], [m.process UTF8String]);

        /* The time column: the time of day to the millisecond; the
           message's column ends where the table's sight does. */
        NSMutableArray *views = [NSMutableArray arrayWithObject:[[c window] contentView]];
        NSTableView *messages = nil;
        while ([views count] && messages == nil) {
            NSView *v = views[0];
            [views removeObjectAtIndex:0];
            if ([v isKindOfClass:[NSTableView class]] && [(NSTableView *)v tableColumnWithIdentifier:@"message"])
                messages = (NSTableView *)v;
            [views addObjectsFromArray:[v subviews]];
        }
        NSString *time = nil;
        if (messages != nil && [messages numberOfRows] > 0)
            time = [c tableView:messages objectValueForTableColumn:[messages tableColumnWithIdentifier:@"timestamp"] row:0];
        CGFloat total = 0;
        for (NSTableColumn *col in [messages tableColumns])
            total += [col width] + [messages intercellSpacing].width;
        CGFloat seen = NSWidth([[messages enclosingScrollView] documentVisibleRect]);
        BOOL clock = [time length] == 12 && [time characterAtIndex:2] == ':' && [time characterAtIndex:8] == '.';
        printf("columns time=%d fit=%d\n", clock, messages != nil && fabs(total - seen) <= 2);

        c.subsystemFilter = @"org.minkar.test.logs";
        BOOL sameSubsystem = [c.visibleMessages count] > 0;
        for (LGMessage *v in c.visibleMessages)
            sameSubsystem = sameSubsystem && [v.subsystem isEqual:@"org.minkar.test.logs"];
        c.subsystemFilter = @"";
        c.processFilter = @"logs-post";
        BOOL sameProcess = [c.visibleMessages count] > 0;
        for (LGMessage *v in c.visibleMessages)
            sameProcess = sameProcess && [v.process isEqual:@"logs-post"];
        c.processFilter = @"";
        c.searchString = token;
        printf("filters subsystem=%d process=%d search=%lu\n", sameSubsystem, sameProcess,
            (unsigned long)[c.visibleMessages count]);
        c.searchString = @"";

        c.level = LGChoiceErrors;
        BOOL errorsOnly = YES;
        for (LGMessage *v in c.visibleMessages)
            errorsOnly = errorsOnly && ([v.type isEqual:@"Error"] || [v.type isEqual:@"Fault"]);
        printf("errors only=%d has error=%d has default=%d\n", errorsOnly,
            find(c.visibleMessages, token, @"Error") != nil, find(c.visibleMessages, token, @"Default") != nil);
        c.level = LGChoiceDefault;

        NSString *dir = @"/Library/Logs/DiagnosticReports";
        NSString *report = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"LogsTest_%@.crash", token]];
        [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
        [[NSString stringWithFormat:@"Process: LogsTest\nException Type: EXC_BAD_ACCESS\nMarker: %@\n", token]
            writeToFile:report atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        c.source = LGSourceCrashReports;
        [c showFile:report];
        printf("report listed=%d first=%d read=%d\n", [c.files containsObject:report],
            [[c.files firstObject] isEqual:report], [c.shownText rangeOfString:token].location != NSNotFound);
        [[NSFileManager defaultManager] removeItemAtPath:report error:NULL];
        [c.reader stop];
    }
    return 0;
}
