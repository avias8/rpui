# RPUI

[![golden tests](https://github.com/avias8/rpui/actions/workflows/golden.yml/badge.svg)](https://github.com/avias8/rpui/actions/workflows/golden.yml)

**A GPUI-style UI toolkit written from the ground up in [Rattle](https://github.com/anthropics/rattle).**

Anthropic released Rattle on December 18, 2026. It's a Rust-like systems language whose programs can carry proofs that are checked all the way down to machine code. RPUI is an early, open-source attempt to give Rattle a native UI layer in the style of [GPUI](https://www.gpui.rs/): views are plain state, `render()` builds an element tree every frame, and fluent builders style it.

Rattle has no C graphics stack on its only target (static x86-64 Linux, no glibc), so RPUI owns the whole pipeline. Every stage below is Rattle source in this repository, with no foreign code:

| Stage | File | What it does |
|---|---|---|
| Elements | [`element.rt`](crates/rpui/src/element.rt) | `div()` and `text()` builders: `.flex_row().gap(8.0).p(16.0).bg(..).rounded(8.0).on_click(..)` |
| Layout | [`layout.rt`](crates/rpui/src/layout.rt) | A flexbox engine: rows, columns, gaps, padding, grow and shrink, fixed and relative sizes, alignment, justification, text wrapping, clipping and vertical scrolling, plus hit testing. Measurements are cached, so each element is measured once per width limit |
| Scene | [`scene.rt`](crates/rpui/src/scene.rt) | Flattens the laid-out tree into shadows, quads and glyph runs, applying hover styles, and diffs consecutive scenes into damage rectangles |
| Raster | [`raster.rt`](crates/rpui/src/raster.rt) | A software rasterizer using signed distance fields: antialiased rounded rectangles, borders, gradients and soft shadows. Solid interiors skip the distance field, blending is integer-only, and drawing is clipped to the damaged regions |
| Text | [`text.rt`](crates/rpui/src/text.rt) | Reads an 8-bit glyph atlas of Inter ([`assets/inter.rpfont`](assets/inter.rpfont), 85 KB) at startup, then selects faces, measures and wraps |
| PNG | [`png.rt`](crates/rpui/src/png.rt) | A PNG encoder with its own CRC-32, Adler-32 and stored deflate blocks |
| Input | [`input.rt`](crates/rpui/src/input.rt) | Key events. The window keeps focus and scroll state by element id, moves focus with Tab, and sends keys to the innermost `on_key` handler on the focus path |
| Widgets | [`widgets.rt`](crates/rpui/src/widgets.rt) | `button`, `checkbox`, and `text_input` with a cursor, editing keys and a placeholder. Its text lives in a `TextEdit` in your view |
| Window | [`window.rt`](crates/rpui/src/window.rt) | Owns the view, draws frames, repaints only what changed, resizes, and routes clicks, keys and the wheel back to the handlers that rendered them |
| X11 | [`rpui_x11`](crates/rpui_x11/src/lib.rt) | A live window that speaks the X11 wire protocol over TCP directly, with no Xlib or XCB: drawing, clicks, the wheel, the keyboard map and resizes |

## Screenshots

These frames were rendered and written to disk by a **Rattle-compiled binary**. The dashboard view is in [`examples/dashboard`](examples/dashboard/src/lib.rt), and [`examples/showcase`](examples/showcase/src/main.rt) drives it with scripted input. A single `Dashboard` struct holds all the UI state, and handlers change it through `&mut Self`.

![Overview](docs/screenshots/01-overview.png)

Typing into the text field. A click focused it (see the focus ring), the cursor was moved back with the Left key, and the window repainted only the field:

![Typing](docs/screenshots/04-typing.png)

After Enter added the milestone and the wheel scrolled the list to the end. The list clips its rows and draws a scrollbar:

![Scrolled](docs/screenshots/05-scrolled.png)

The same window resized to 880 px wide. Rows shrink, text wraps, rows grow taller to fit, and the scroll position is kept:

![Resized](docs/screenshots/06-resized.png)

Frames [02](docs/screenshots/02-hover.png) and [03](docs/screenshots/03-after-clicks.png) show a hover and a few clicks.

> **How these were made:** `showcase` was compiled by Rattle's AnTT-hosted bootstrap compiler, which uses the reference front end and the verified stage-0 backend (see [Building](#building)). It lays out and rasterizes each frame, injects the input, and encodes the PNGs with RPUI's own encoder. The files in `docs/screenshots` are its output, byte for byte, which is why they're uncompressed. The same source built with `rustc` gives pixel-identical frames.

The same view in a live X11 window, from `examples/live` built by the full Rattle compiler with `-O3`. The window speaks the X11 wire protocol over TCP itself (here to Xvfb):

![Live X11 window](docs/screenshots/live-x11.png)

## The API

```rust
struct Counter { count: u32 }

impl Render for Counter {
    fn render(&mut self, _cx: &Context) -> Div<Counter> {
        div().flex_row().items_center().gap(12.0).p(24.0)
            .child(text(format!("{}", self.count)).size(28.0))
            .child(
                div().px(14.0).py(8.0).rounded(8.0).bg(rgb(0xd97757)).text_color(rgb(0xffffff))
                    .hover_bg(rgb(0xc15f3c))
                    .child("Increment")
                    .on_click(|this: &mut Counter| this.count += 1),
            )
    }
}

fn main() {
    let fonts = Fonts::load("assets/inter.rpfont");
    let mut window = Window::new(Counter { count: 0 }, 400, 120, rgb(0xffffff), fonts);
    window.save_png("counter.png");          // headless
    // rpui_x11::run(window, "Counter");  // or a live window
}
```

A text field keeps its state in your view, and keys reach it while it has focus:

```rust
struct Form { name: TextEdit, names: Vec<String> }

impl Render for Form {
    fn render(&mut self, cx: &Context) -> Div<Form> {
        let mut list = div().id("names").overflow_y_scroll().h(200.0).flex_col();
        for n in &self.names {
            list = list.child(text(n.clone()));
        }
        div().flex_col().gap(8.0).p(16.0)
            .child(text_input("name", &self.name, cx.is_focused("name"), "Your name").on_key(
                |this: &mut Form, key: &KeyEvent| {
                    if this.name.apply(key) {
                        let name = this.name.take();
                        this.names.push(name);
                    }
                },
            ))
            .child(list)
    }
}
```

## Building

RPUI is a library crate, `rpui`, plus `rpui_x11` and the examples. They're written in Rattle's Rust dialect (`#![dialect(Rust)]`), where a proved build would show memory safety without contracts. So far every build uses `--unproved`, so nothing about RPUI is proved yet, not even memory safety.

The quickest way is the [prebuilt Rattle toolchain](https://github.com/avias8/rpui/releases/tag/rattle-toolchain-3237c14) (x86-64 Linux with AVX2). It's an unofficial build of Rattle commit `3237c14`, unmodified, and the release notes say what trusting it means. With it, both examples build in about a second:

```sh
scripts/fetch-toolchain.sh            # downloads it to build/toolchain and checks its SHA-256
scripts/build.sh build/toolchain      # writes build/showcase and build/live
scripts/test.sh                       # golden tests: each frame must match docs/screenshots byte for byte
build/showcase /tmp/frames            # or write the frames somewhere; run from the repo root, so it finds assets/inter.rpfont
```

CI runs the same steps on every push and pull request.

To build without trusting a prebuilt compiler, pass a Rattle checkout instead:

```sh
git clone --depth 1 https://github.com/anthropics/rattle ../rattle
scripts/build.sh ../rattle
```

With a checkout, `scripts/build.sh` uses Rattle's full compiler if you've bootstrapped it (`rattle/build/rattle`, which takes 4-6 hours on 12 cores and 32 GiB). Otherwise, it builds AnTT with Cargo and has AnTT run Rattle's reference front end and its verified bootstrap backend ([`reference/stage0`](https://github.com/anthropics/rattle/tree/main/rattle/reference)). That route needs no prebuilt Rattle, about 16 GiB of RAM and around an hour on 4 cores.

The live window is in [`examples/live`](examples/live/src/main.rt), which uses the `rpui_x11` crate. The stage-0 backend doesn't lower socket system calls, so this example needs the full compiler. Start an X server that listens on TCP, then run it:

```sh
Xvfb :1 -screen 0 1280x800x24 -listen tcp -ac &   # or any X server with TCP enabled
DISPLAY=:1 build/live                             # Ctrl+Q quits
```

## Performance

Every frame re-runs `render()` and layout, but only repaints what changed. `Scene::damage` walks the old and new primitive lists together, resynchronizing after an insertion, and the window clears and redraws just those rectangles. The X11 backend uploads only those regions. Moving the pointer onto a milestone repaints a single row.

| Showcase run (3 frames, 1200×700), stage-0 Rattle binary | Time |
|---|---|
| First version: full repaint of every frame, float blending | 34.8 s |
| Layout cache, partial repaint, solid interiors, integer blending | 2.5 s |
| The same code, built by the full Rattle compiler | 0.06 s |
| The same code, full compiler with `-O3` | 0.04 s |

With the full compiler and the prebuilt standard library, building the showcase takes 0.035 s (0.19 s with `-O3`), and the binary is 323 KB. The full-compiler numbers were measured on a Ryzen 9 5900X under WSL2, and the stage-0 numbers on a 4-core cloud VM. Every build produces byte-identical frames, and incremental frames match full redraws pixel for pixel. SIMD rows (Rattle's `Simd<T, N>`) are next, but neither compiler available here could test them yet.

## Status

This is a proof of concept, started the day after Rattle's release.

- **Written in Rattle:** the library, the demo and every stage of the pipeline are Rattle source (`.rt` files).
- **Compiled by Rattle:** yes, by both compilers. AnTT's stage-0 compiler takes `core`, `std`, `rpui`, `dashboard` and `showcase` to an x86-64 executable with no stubbed functions. That backend has no integer/float casts, `floor`, `round` or `sqrt`, so [`num.rt`](crates/rpui/src/num.rt) builds them from plain float arithmetic. The full compiler builds everything, `examples/live` included.
- **X11:** works as a Rattle binary built by the full compiler (screenshot above). Stage 0 can't make TCP sockets, so it can't build `examples/live`.
- **Input:** clicks, the wheel, keys with Shift and Ctrl, focus with Tab and Escape, and resizes. There's no text selection, clipboard, IME or mouse drag yet, and only ASCII typing.
- **Proofs:** none yet. All builds so far are `--unproved`. The dashboard's counter is just demo state. Natural first contracts are that layout keeps children inside their parent's content box and that the rasterizer never writes out of bounds, which would let the `.rt` modules move out of the Rust dialect.

Next steps include a TrueType rasterizer in Rattle (to replace the baked atlas), text selection and the clipboard, horizontal scrolling, virtualized lists, and animations and timers.

## License

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE). The glyph data is derived from Inter, under the SIL Open Font License 1.1. RPUI is an independent project, not affiliated with Anthropic or Zed Industries.

See [experimental Rust/Cranelift comparison](docs/cranelift.md) for an opt-in, byte-identical golden-test development lane.
