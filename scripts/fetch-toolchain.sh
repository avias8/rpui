#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#
# Downloads the prebuilt Rattle toolchain (x86-64 Linux, AVX2) to
# build/toolchain and checks its SHA-256. It is an unofficial build of
# anthropics/rattle commit 3237c14, unmodified; see the release notes:
# https://github.com/avias8/rpui/releases/tag/rattle-toolchain-3237c14

set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
name=rattle-toolchain-x86_64-linux-3237c14
sha=c00ac9ccffa94670ccd38252e5e1f41485e220141747a59d6e05fd52631eafa7
url=https://github.com/avias8/rpui/releases/download/rattle-toolchain-3237c14/$name.tar.gz
dest=$here/build/toolchain

if [ -x "$dest/bin/rattle" ]; then
  echo "already have $dest"
  exit
fi
mkdir -p "$here/build"
tarball=$here/build/$name.tar.gz
curl -fL --retry 3 -o "$tarball" "$url"
echo "$sha  $tarball" | sha256sum -c -
tar -xzf "$tarball" -C "$here/build"
rm -rf "$dest"
mv "$here/build/$name" "$dest"
rm "$tarball"
echo "toolchain in $dest"
