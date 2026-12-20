#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#
# Builds the showcase (and, with a full compiler, the live X11 example).
#
#   scripts/build.sh TOOLCHAIN_OR_RATTLE_CHECKOUT [OUTPUT]
#
# The quickest route is the prebuilt toolchain: scripts/fetch-toolchain.sh
# downloads it to build/toolchain, and `scripts/build.sh build/toolchain`
# builds in under a second.
#
# Otherwise pass a clone of https://github.com/anthropics/rattle. If its
# full compiler (rattle/build/rattle, from ./bootstrap.sh) exists, it is used.
# Otherwise AnTT runs Rattle's reference front end and its verified bootstrap
# backend (reference/stage0), which needs only Cargo and about an hour.
# Both are unproved builds: RPUI has no contracts yet. The X11 example
# (examples/live) needs the full compiler, since stage 0 doesn't lower sockets.

set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
output=$(realpath -m "${2:-$here/build/showcase}")
mkdir -p "$(dirname "$output")"
libs=core,os,access,heap,global,alloc,std

# Builds the showcase and the live example with a full compiler, given the
# compiler and the folder that holds lib/lib.rti for each standard crate.
full_build() {
  local compiler=$1 lib=$2
  local stdlib=$(for c in core os access heap global alloc std; do echo $c=$lib/$c/$c.rti; done)
  "$compiler" build --unproved -O3 --crate-name showcase --output "$output" \
    --library-crates $libs $stdlib \
    rpui="$here/crates/rpui/src/lib.rt",core,std \
    dashboard="$here/examples/dashboard/src/lib.rt",core,std,rpui \
    showcase="$here/examples/showcase/src/main.rt",core,std,rpui,dashboard
  "$compiler" build --unproved -O3 --crate-name live --output "$(dirname "$output")/live" \
    --library-crates $libs $stdlib \
    rpui="$here/crates/rpui/src/lib.rt",core,std \
    rpui_x11="$here/crates/rpui_x11/src/lib.rt",core,std,rpui \
    dashboard="$here/examples/dashboard/src/lib.rt",core,std,rpui \
    live="$here/examples/live/src/main.rt",core,std,rpui,dashboard,rpui_x11
  echo "built $output and $(dirname "$output")/live"
}

if [ -x "$1/bin/rattle" ]; then
  toolchain=$(cd "$1" && pwd)
  full_build "$toolchain/bin/rattle" "$toolchain/lib"
  exit
fi

rattle=$(cd "$1/rattle" && pwd)
cd "$rattle"
source bootstrap/steps.sh

if [ -x build/rattle ]; then
  bazel build --output_groups=code //library/{core,os,access,heap,global,alloc,std}
  full_build "$PWD/build/rattle" "$PWD/bazel-bin/library"
  exit
fi

[ -x build/cargo/release/antt ] || build_antt
work=$here/build/stage0
mkdir -p "$work"
{
  for crate in $(crates library/std); do
    echo "$(name "$crate") $PWD/$(root "$crate")" $(for d in $(dependencies "$crate"); do name "$d"; done)
  done
  echo "rpui $here/crates/rpui/src/lib.rt core std"
  echo "dashboard $here/examples/dashboard/src/lib.rt core std rpui"
  echo "showcase $here/examples/showcase/src/main.rt core std rpui dashboard"
} > "$work/showcase.crates"

ANTT=$PWD/build/cargo/release/antt ANTT_CACHE_DIR=$work/antt-cache WORK=$work/work \
  reference/stage0/stage0.sh --unproved "$work/showcase.crates" "$output"
echo "built $output"
