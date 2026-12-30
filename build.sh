#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# Copyright (c) 2026 The Minkar contributors
# Part of Minkar.
#
# Builds the apps against the Minkar SDK, with the pinned toolchain and
# nothing else of Minkar's (BUILDING.md).
#
#   build.sh SDK [APP...]
#
# SDK is the SDK's archive (minkar-sdk-VERSION.tar.xz: the one sdk.manifest
# pins, by its SHA-256) or a directory with one unpacked, which Minkar's own
# build gives. Without APP, every app: each directory with a MANIFEST.
#
#   OUT        where the apps are built and installed (default: build)
#              OUT/root holds them at their place in the system
#   TOOLCHAIN  a Default.xctoolchain already there; without it the pinned
#              release is fetched into CACHE (default: OUT/cache), where what an
#              app pins goes too (Terminal's libvterm)
#   JOBS       bmake's jobs (default: the processors)
set -eu
top=$(cd "$(dirname "$0")" && pwd)
[ $# -ge 1 ] || { echo "usage: build.sh SDK [APP...]" >&2; exit 2; }
sdk=$1; shift
out=${OUT:-$top/build}
mkdir -p "$out"; out=$(cd "$out" && pwd)
cache=${CACHE:-$out/cache}
mkdir -p "$cache"; cache=$(cd "$cache" && pwd)
jobs=${JOBS:-$(getconf _NPROCESSORS_ONLN)}

die() { echo "build.sh: $*" >&2; exit 1; }
field() { awk -v k="$1" '$1 == k { print $2; exit }' "$2"; }
sha256() { sha256sum "$1" | cut -d' ' -f1; }
# older A B: A is an earlier version than B
older() { [ "$1" != "$2" ] && [ "$(printf '%s\n' "$1" "$2" | sort -V | head -1)" = "$1" ]; }

if [ -f "$sdk" ]; then
	want=$(field sha256 "$top/sdk.manifest")
	[ "$(sha256 "$sdk")" = "$want" ] || die "$sdk is not the SDK sdk.manifest pins ($want)"
	if [ ! -e "$out/sdk/$want" ]; then
		rm -rf "$out/sdk"; mkdir -p "$out/sdk"
		tar -C "$out/sdk" --strip-components=1 -xf "$sdk"
		: > "$out/sdk/$want"
	fi
	sdk=$out/sdk
fi
[ -f "$sdk/BUILDINFO" ] || die "$sdk is not a Minkar SDK"
sdk=$(cd "$sdk" && pwd)
version=$(field version "$sdk/BUILDINFO")

pinned=$(field version "$top/toolchain.manifest")
[ "$(field toolchain "$sdk/BUILDINFO")" = "$pinned" ] ||
	die "SDK $version needs toolchain $(field toolchain "$sdk/BUILDINFO"), and toolchain.manifest pins $pinned"
if [ -z "${TOOLCHAIN:-}" ]; then
	want=$(field sha256 "$top/toolchain.manifest")
	TOOLCHAIN=$cache/toolchain-$pinned/Default.xctoolchain
	if [ ! -e "$cache/toolchain-$pinned/$want" ]; then
		archive=$cache/$(basename "$(field url "$top/toolchain.manifest")")
		mkdir -p "$cache"
		[ -f "$archive" ] || {
			curl -fL --retry 3 -o "$archive.part" "$(field url "$top/toolchain.manifest")"
			mv "$archive.part" "$archive"
		}
		[ "$(sha256 "$archive")" = "$want" ] || die "$archive does not have the SHA-256 toolchain.manifest pins"
		rm -rf "$cache/toolchain-$pinned"; mkdir -p "$cache/toolchain-$pinned"
		tar -C "$cache/toolchain-$pinned" --strip-components=1 -xf "$archive"
		: > "$cache/toolchain-$pinned/$want"
	fi
fi
[ -x "$TOOLCHAIN/usr/bin/clang" ] || die "no toolchain in $TOOLCHAIN"
TOOLCHAIN=$(cd "$TOOLCHAIN" && pwd)

[ $# -gt 0 ] || set -- $(cd "$top" && ls -d */MANIFEST | sed 's,/MANIFEST$,,')
for app; do
	[ -f "$top/$app/MANIFEST" ] || die "no app $app"
	least=$(field sdk "$top/$app/MANIFEST")
	[ -n "$least" ] || die "$app/MANIFEST does not say its least SDK"
	! older "$version" "$least" || die "$app needs SDK $least or later, and this is $version"
	mkdir -p "$out/obj/$app"
	echo "build.sh: $app, SDK $version, toolchain $pinned"
	(cd "$top/$app" && env -i PATH=/usr/bin:/bin HOME="$out" CACHE="$cache" MAKEOBJDIR="$out/obj/$app" \
	    bmake -m "$sdk/mk" -j"$jobs" TOOLCHAIN="$TOOLCHAIN" SYSROOT_DIR="$out/root")
done
