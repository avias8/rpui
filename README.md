# RPUI

**A GPUI-style UI toolkit written from the ground up in [Rattle](https://github.com/anthropics/rattle).**

Anthropic released Rattle on December 18, 2026. It's a Rust-like systems language whose programs can carry proofs that are checked all the way down to machine code. RPUI is an early, open-source attempt to give Rattle a native UI layer in the style of [GPUI](https://www.gpui.rs/): views are plain state, `render()` builds an element tree every frame, and fluent builders style it.

Rattle has no C graphics stack on its only target (static x86-64 Linux, no glibc), so RPUI owns the whole pipeline. Every stage below is Rattle source in this repository, with no foreign code:

| Stage | File | What it does |
|---|---|---|
| Elements | [`element.rt`](crates/rpui/src/element.rt) | `div()` and `text()` builders: `.flex_row().gap(8.0).p(16.0).bg(..).rounded(8.0).on_click(..)` |
| Layout | [`layout.rt`](crates/rpui/src/layout.rt) | A flexbox engine: rows, columns, gaps, padding, grow, fixed and relative sizes, alignment, justification and text wrapping, plus hit testing |
| Scene | [`scene.rt`](crates/rpui/src/scene.rt) | Flattens the laid-out tree into shadows, quads and glyph runs, applying hover styles |
| Raster | [`raster.rt`](crates/rpui/src/raster.rt) | A software rasterizer using signed distance fields: antialiased rounded rectangles, borders, gradients and soft shadows |
| Text | [`text.rt`](crates/rpui/src/text.rt) | Glyphs from Inter, baked into a plain Rattle source file (no `include_bytes!` in Rattle), with measuring and wrapping |
| PNG | [`png.rt`](crates/rpui/src/png.rt) | A PNG encoder with its own CRC-32, Adler-32 and stored deflate blocks |
| Window | [`window.rt`](crates/rpui/src/window.rt) | Owns the view, draws frames and routes clicks back to the handler that rendered them |
| X11 | [`x11.rt`](crates/rpui/src/x11.rt) | A live window that speaks the X11 wire protocol over TCP directly, with no Xlib or XCB |

## Screenshots

The showcase in [`examples/showcase`](examples/showcase/src/main.rt) is a small dashboard. A single `Dashboard` struct drives the whole UI, and clicks change it through `&mut Self` handlers.

![Overview](docs/screenshots/01-overview.png)

After scripted clicks (toggling a milestone, `+` twice, switching to the Elements page) with the pointer hovering "Verify all":

![After clicks](docs/screenshots/03-after-clicks.png)

> **How these were rendered:** these frames come from the showcase's own `png` mode. They were produced while Rattle's toolchain was still bootstrapping, by compiling the same source files with `rustc` as a cross-check (Rattle's Rust dialect is source-compatible for this code). Frames rendered by the Rattle-compiled binary will replace them as soon as that build finishes. See [Status](#status).

## The API

```rust
struct Counter { count: u32 }

impl Render for Counter {
    fn render(&mut self) -> Div<Counter> {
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
    let mut window = Window::new(Counter { count: 0 }, 400, 120, rgb(0xffffff));
    window.save_png("counter.png");          // headless
    // rpui::x11::run(window, "Counter");   // or a live window
}
```

## Building

RPUI is two Rattle crates: `rpui` (the library) and `showcase` (the demo). Both use Rattle's Rust dialect (`#![dialect(Rust)]`), so Rattle proves them memory safe but they carry no functional contracts yet.

```sh
git clone --depth 1 https://github.com/anthropics/rattle ../rattle
scripts/build.sh ../rattle            # writes build/showcase
build/showcase png docs/screenshots   # renders three frames as PNG
```

`scripts/build.sh` uses Rattle's full compiler if you've bootstrapped it (`rattle/build/rattle`, which takes 4-6 hours on 12 cores and 32 GiB). Otherwise, it builds AnTT with Cargo and has AnTT run Rattle's reference front end and its verified bootstrap backend ([`reference/stage0`](https://github.com/anthropics/rattle/tree/main/rattle/reference)). That route needs no prebuilt Rattle, about 16 GiB of RAM and around an hour on 4 cores.

To open a live window, start an X server that listens on TCP and run the X11 mode:

```sh
Xvfb :1 -screen 0 1280x800x24 -listen tcp -ac &   # or any X server with TCP enabled
DISPLAY=:1 build/showcase x11                     # q or Escape quits
```

## Status

This is a proof of concept, started the day after Rattle's release.

- **Written in Rattle:** the library, the demo and every stage of the pipeline are Rattle source (`.rt` files).
- **Compiling with Rattle:** in progress. AnTT's stage-0 compiler parses, resolves and translates all of `core`, `std`, `rpui` and `showcase` to MIR. The final link currently stops on an item of `core` that the reference front end doesn't lower yet, and a full bootstrap of the optimizing compiler is running. This README will be updated with Rattle-rendered frames as soon as one route produces a binary.
- **Proofs:** none yet. Natural first contracts are that layout keeps children inside their parent's content box and that the rasterizer never writes out of bounds, which would let the `.rt` modules move out of the Rust dialect.

Next steps include a TrueType rasterizer in Rattle (to replace the baked atlas), keyboard input and focus, scrolling and clipping, and incremental re-layout.

## License

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE). The glyph data is derived from Inter, under the SIL Open Font License 1.1. RPUI is an independent project, not affiliated with Anthropic or Zed Industries.
