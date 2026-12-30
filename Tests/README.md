# The apps' tests

Each app has a test, `APP.test.sh`, that uses it as a person does, on a running
Minkar: it opens the app, types, and reads what the app shows.

    Tests/run.sh DRIVER [APP...]

The tests do not know how that system runs or how it is reached. That is the
driver's: a file of shell functions which you write for your machine, and which
is not part of this repository. It defines these:

| Function | What it does |
| --- | --- |
| `guest COMMAND` | runs a shell command line in the system, as an administrator, and prints its output |
| `guest_keys KEY...` | presses and releases each key in turn, on the system's keyboard |
| `guest_combo KEY...` | presses the keys together |
| `guest_type TEXT` | types the text |
| `guest_pointer X Y [1\|0]` | puts the pointer at that point of the screen, from its top left; then, with 1, presses the left button, and with 0 releases it |
| `guest_screen FILE` | saves the screen in FILE, on your machine, as a binary PPM |
| `guest_put FILE PATH` | copies FILE, of your machine, to PATH in the system |
| `guest_cc FILE SOURCE... [FLAG...]` | builds a program for the system from the sources, in FILE, with the SDK and the toolchain `build.sh` uses; the flags are clang's |

A key is named as QEMU names it (`down`, `ret`, `meta_l`, `c`). The system must
be at Atlas's desktop, with a user logged in and nothing else open, on a screen
of 1024x768. Your machine needs `python3`, `ffmpeg` for Image Viewer's test, and
`gzip`, `bzip2` and `xz` for Archive Manager's.
A test keeps its files in the directory `$WORK`, which `run.sh` makes and
removes. Terminal's builds libvterm, the release `Terminal/libvterm/MANIFEST`
pins: from `$CACHE`, as `build.sh` leaves it, or fetched into `$WORK`.

Never put an address, an account, a password or a key in a test: they belong to
the driver.
