# Building the apps

On Linux, x86-64 (Ubuntu 24.04 is what they are built on). It takes `bmake`,
`python3`, `rsync`, `curl` and `xz`:

    sudo apt-get install bmake python3 rsync curl xz-utils

and the two things the manifests pin: the toolchain, which the build fetches,
and the SDK.

    ./build.sh minkar-sdk-25.5.3-3.tar.xz                     # every app
    ./build.sh minkar-sdk-25.5.3-3.tar.xz SystemInformation   # one

The apps are left in `build/root`, at the place they have in the system
(`build/root/System/Applications/Utilities/SystemInformation.app`), signed ad
hoc. `build.sh` says at its top what else it takes from the environment.

## The SDK

SDKs are published with Minkar's releases, and the first will come with the
next one. Until then the archive is made from Minkar's tree, once built, at the
commit `sdk.manifest` names; it is the same archive, byte for byte:

    python3 -B tools/sdk/package.py 25.5.3-3 \
        <build>/Developer/Platforms/Minkar.platform/Developer/SDKs/Minkar.sdk \
        <build>/Developer/Platforms/Minkar.platform/Developer/Toolchains/Default.xctoolchain OUT

`build.sh` also takes a directory with an SDK unpacked: Minkar's own build
passes the one it has just made.

Each app's `MANIFEST` has the least SDK it builds with. If an app starts to use
an interface a later SDK brings, that line changes in the same commit.

## What an app may use

What the SDK has, and nothing else: it holds only public interfaces. An app
that needs something more asks for it in Minkar, where it becomes a public
interface or does not.
