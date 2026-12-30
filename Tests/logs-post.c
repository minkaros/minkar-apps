/*
 * SPDX-License-Identifier: BSD-2-Clause
 * Copyright (c) 2026 The Minkar contributors
 * Part of Minkar.
 */
/* Writes two os_log messages with a subsystem: default and error, the
 * given token in both. */
#include <os/log.h>
#include <unistd.h>

int main(int argc, char *argv[])
{
    os_log_t log = os_log_create("org.minkar.test.logs", "check");
    const char *token = argc > 1 ? argv[1] : "token";

    os_log(log, "logs check %{public}s default", token);
    os_log_error(log, "logs check %{public}s error", token);
    usleep(200000);
    return 0;
}
