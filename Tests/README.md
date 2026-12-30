# The apps' tests

Each app has a test, `APP.test.sh`, that uses it as a person does, on a running
Minkar: it opens the app, types, and reads what the app shows.

    Tests/run.sh DRIVER [APP...]

The tests do not know how that system runs or how it is reached. That is the
driver's: a file of shell functions which you write for your machine, and which
is not part of this repository. It defines three:

| Function | What it does |
| --- | --- |
| `guest COMMAND` | runs a shell command line in the system, as an administrator, and prints its output |
| `guest_keys KEY...` | presses and releases each key in turn, on the system's keyboard |
| `guest_combo KEY...` | presses the keys together |

A key is named as QEMU names it (`down`, `ret`, `meta_l`, `c`). The system must
be at Atlas's desktop, with a user logged in and nothing else open.

Never put an address, an account, a password or a key in a test: they belong to
the driver.
