#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Optional Rust comparison lane. Rattle sources and native build remain authoritative.
set -euo pipefail
cd "$(dirname "$0")/.."
toolchain=${RPUI_RUST_TOOLCHAIN:-nightly-2026-08-15}
backend=${1:-cranelift}
opt=${2:-0}
case "$backend" in llvm|cranelift) ;; *) echo "usage: $0 [llvm|cranelift] [0|1|2|3]" >&2; exit 2;; esac
case "$opt" in 0|1|2|3) ;; *) echo "invalid optimization level" >&2; exit 2;; esac
out="$PWD/build/rust-$backend-O$opt"
mkdir -p "$out"
# Translate the dialect marker and file extension only; do not fork the source.
for crate in crates/rpui examples/dashboard examples/showcase; do
  name=${crate##*/}
  mkdir -p "$out/src/$name"
  for f in "$crate"/src/*.rt; do
    sed '/^#!\[dialect(Rust)\]$/d' "$f" > "$out/src/$name/$(basename "${f%.rt}").rs"
  done
done
flags=(+"$toolchain" --edition=2021 -C "opt-level=$opt" -C panic=abort -C codegen-units=1)
if [ "$backend" = cranelift ]; then flags+=(-Z codegen-backend=cranelift); fi
rustc "${flags[@]}" --crate-type rlib --crate-name rpui "$out/src/rpui/lib.rs" -o "$out/librpui.rlib"
rustc "${flags[@]}" --crate-type rlib --crate-name dashboard "$out/src/dashboard/lib.rs" --extern "rpui=$out/librpui.rlib" -L "dependency=$out" -o "$out/libdashboard.rlib"
rustc "${flags[@]}" --crate-name showcase "$out/src/showcase/main.rs" --extern "rpui=$out/librpui.rlib" --extern "dashboard=$out/libdashboard.rlib" -L "dependency=$out" -o "$out/showcase"
echo "built $out/showcase"
