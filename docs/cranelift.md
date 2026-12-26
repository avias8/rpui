# Experimental Cranelift development lane

RPUI remains a Rattle toolkit. This optional lane builds the same Rust-dialect
sources using rustc and either LLVM or Cranelift. It removes only the dialect
attribute and translates .rt to .rs in the ignored build directory. The
explicit Sized bound on Render is accepted by both compilers. No separate UI
source, dependencies, proof claims, or runtime changes are introduced.

On x86-64 Linux:
```sh
rustup toolchain install nightly-2026-08-15 --profile minimal
rustup component add rustc-codegen-cranelift --toolchain nightly-2026-08-15
scripts/build-rust.sh cranelift 3
scripts/test.sh build/rust-cranelift-O3/showcase
scripts/build-rust.sh llvm 3
scripts/test.sh build/rust-llvm-O3/showcase
```
Override the nightly only with RPUI_RUST_TOOLCHAIN; use a nightly that provides
the rustc-codegen-cranelift component. The comparison only builds the headless
showcase, not the native X11 window. The default Rattle build remains unchanged.

## Initial measured comparison
Measured on Ryzen 9 5900X (x86-64 Ubuntu WSL2), RPUI base ae40c40,
Rattle toolchain 3237c14, rustc 1.99.0-nightly d453bdd8f, three runs per setting.
Warm-cache full three-crate build and six golden-image checks. Median times
and max RSS of the timed process tree (not summed memory):

| Backend | Build s | Golden run s | Binary bytes | Median run peak RSS KiB |
|---|---:|---:|---:|---:|
| LLVM O0 | 0.35 | 0.30 | 4,842,424 | 19,352 |
| Cranelift O0 | 0.34 | 0.33 | 4,947,968 | 19,516 |
| LLVM O3 | 0.88 | 0.11 | 4,650,224 | 19,244 |
| Cranelift O3 | 0.39 | 0.15 | 4,884,872 | 19,488 |
| Rattle O3 | not measured | 0.07 | 428,408 | 23,368 |

Every golden check passed byte-for-byte. The unstripped Rust binaries include
a different standard library and runtime; sizes and RSS are not strictly
equivalent. Timings are coarse wall-clock readings, not a frame-rate benchmark.
Cranelift O3 builds 2.26x faster than LLVM O3 here, but runs 36% slower.
Rattle remains the preferred native release path, with the smallest binary
and fastest measured golden run. Rust backends provide an independent reference
and a portable development lane, not Rattle's executable refinement theorem.
Neither RPUI's current Rattle builds nor Rust comparison builds claim proof.
