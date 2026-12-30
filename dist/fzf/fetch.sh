#!/bin/sh
# Downloads fzf's official darwin arm64 release build, checks its sha256 and
# puts the binary at zig-out/helpers/fzf. The Xcode build copies it from there
# into Termi.app/Contents/Helpers and signs it; without it, Termi builds
# without fzf. To update fzf, change both lines below (the sha256 is in the
# release's fzf_<version>_checksums.txt).
set -eu

FZF_VERSION=0.77.0
FZF_SHA256=f43e590fdba241a84b4414fce7d81dba0dce74fd03a4e58ce27f9598940d9483

root=$(cd "$(dirname "$0")/../.." && pwd)
out="$root/zig-out/helpers"
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT

name="fzf-$FZF_VERSION-darwin_arm64.tar.gz"
curl -fsSL -o "$tmp/$name" "https://github.com/junegunn/fzf/releases/download/v$FZF_VERSION/$name"
echo "$FZF_SHA256  $tmp/$name" | shasum -a 256 -c - >/dev/null
tar -xzf "$tmp/$name" -C "$tmp" fzf

mkdir -p "$out"
mv "$tmp/fzf" "$out/fzf"
chmod 755 "$out/fzf"
echo "fzf $FZF_VERSION -> $out/fzf"
