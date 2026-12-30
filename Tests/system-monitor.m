/*
 * SPDX-License-Identifier: BSD-2-Clause
 * Copyright (c) 2026 The Minkar contributors
 * Part of Minkar.
 */
/*
 * System Monitor with a test main: a test
 * process in its table with its PID, the search, the sorting, the
 * network tab, the system's totals, and the process ended from the app
 * (Quit and Force Quit). Built into a bundle with the app's Info.plist and
 * lproj folders.
 */

#import "SMWindowController.h"

static void spin(double seconds)
{
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]];
}

static SMProcess *row(SMWindowController *c, pid_t pid)
{
    for (id r in c.rows)
        if ([r isKindOfClass:[SMProcess class]] && [(SMProcess *)r pid] == pid)
            return r;
    return nil;
}

static NSTask *sleeper(void)
{
    NSTask *task = [NSTask new];
    [task setLaunchPath:@"/bin/sleep"];
    [task setArguments:@[ @"300" ]];
    [task launch];
    return task;
}

int main(int argc, const char *argv[])
{
    @autoreleasepool {
        [NSApplication sharedApplication];
        SMWindowController *c = [SMWindowController new];
        NSTableView *table = nil;
        for (NSView *v in [[[c window] contentView] subviews])
            if ([v isKindOfClass:[NSScrollView class]])
                table = [(NSScrollView *)v documentView];
        printf("window %s columns %s\n", [[[c window] title] UTF8String],
            [[[[table tableColumns] valueForKeyPath:@"headerCell.stringValue"] componentsJoinedByString:@","] UTF8String]);

        NSTask *task = sleeper();
        spin(0.5);
        [c.sampler sample];
        [c refresh];
        SMProcess *p = row(c, [task processIdentifier]);
        printf("found pid=%d name=%s user=%s\n", p.pid, [p.name UTF8String], [p.user UTF8String]);

        [c setSearchString:@"slee"];
        BOOL all = YES;
        for (SMProcess *r in c.rows)
            all = all && [r.name rangeOfString:@"slee" options:NSCaseInsensitiveSearch].location != NSNotFound;
        printf("search rows>0=%d all=%d has=%d\n", [c.rows count] > 0, all, row(c, p.pid) != nil);
        [c setSearchString:@""];

        [c sortByKey:@"pid" ascending:YES];
        BOOL ascending = YES;
        for (NSUInteger i = 1; i < [c.rows count]; i++)
            ascending = ascending && [c.rows[i - 1] pid] < [c.rows[i] pid];
        [c sortByKey:@"memory" ascending:NO];
        BOOL descending = YES;
        for (NSUInteger i = 1; i < [c.rows count]; i++)
            descending = descending && [c.rows[i - 1] memory] >= [c.rows[i] memory];
        printf("sorted pid=%d memory=%d\n", ascending, descending);

        printf("system processors>0=%d memory>0=%d used>0=%d processes>5=%d\n", c.sampler.processors > 0,
            c.sampler.physicalMemory > 0, c.sampler.usedMemory > 0, [c.sampler.processes count] > 5);
        printf("memory used<physical=%d cached>0=%d\n", c.sampler.usedMemory < c.sampler.physicalMemory,
            c.sampler.cachedMemory > 0);

        /* Every column in sight: the name takes what the others leave. */
        CGFloat total = 0;
        for (NSTableColumn *col in [table tableColumns])
            total += [col width] + [table intercellSpacing].width;
        CGFloat seen = NSWidth([[table enclosingScrollView] documentVisibleRect]);
        printf("columns fit=%d name>=220=%d\n", total <= seen + 1, [[table tableColumns][0] width] >= 220);

        /* The history: one point a sample, none for sorting or a search;
           each tab's kept while another is shown. */
        NSUInteger points = [[c historyForTab:SMTabCPU] count];
        [c sortByKey:@"pid" ascending:YES];
        [c setSearchString:@"x"];
        [c setSearchString:@""];
        [c setTab:SMTabMemory];
        [c setTab:SMTabCPU];
        NSUInteger after = [[c historyForTab:SMTabCPU] count];
        spin(c.updateInterval + 0.6);
        printf("history steady=%d sampled=%d memory=%d\n", after == points, [[c historyForTab:SMTabCPU] count] > after,
            [[c historyForTab:SMTabMemory] count] == [[c historyForTab:SMTabCPU] count]);

        /* The View menu's choices, kept in the defaults. */
        printf("interval default=%g\n", c.updateInterval);
        c.updateInterval = 5;
        double five = c.updateInterval, kept = [[NSUserDefaults standardUserDefaults] doubleForKey:@"UpdateInterval"];
        c.updateInterval = 3;
        printf("interval five=%g kept=%g odd=%g\n", five, kept, c.updateInterval);
        c.updateInterval = 2;
        NSUInteger everyone = [c.rows count];
        c.processFilter = SMFilterMine;
        BOOL mine = [c.rows count] > 0;
        for (SMProcess *r in c.rows)
            mine = mine && r.uid == getuid();
        c.processFilter = SMFilterWindowed;
        NSUInteger windowed = [c.rows count];
        c.processFilter = SMFilterAll;
        printf("filter mine=%d windowed<all=%d all=%d\n", mine, windowed < everyone, [c.rows count] == everyone);

        [c setTab:SMTabNetwork];
        BOOL loopback = NO;
        for (SMInterface *i in c.rows)
            loopback = loopback || [i.name isEqual:@"lo0"];
        printf("network interfaces>0=%d lo0=%d\n", [c.rows count] > 0, loopback);
        [c setTab:SMTabCPU];

        printf("force quit sent=%d\n", [c stopProcess:p.pid force:YES]);
        [task waitUntilExit];
        [c.sampler sample];
        [c refresh];
        printf("ended signal=%d gone=%d\n", [task terminationStatus], row(c, p.pid) == nil);

        NSTask *second = sleeper();
        spin(0.3);
        printf("quit sent=%d\n", [c stopProcess:[second processIdentifier] force:NO]);
        [second waitUntilExit];
        printf("quit signal=%d\n", [second terminationStatus]);
    }
    return 0;
}
