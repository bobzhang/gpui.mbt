# macOS command palette sample

This native AppKit/Metal sample composes the merged shared command palette,
TextField, CoreText measurement provider, and macOS host. Command+K opens the
palette. Arrow keys move through enabled results, Enter runs the selected
command once, and Escape closes it. The sample displays its action and
background-key counts.

The interactive sample arms the portable `text_host` (`NSTextInputClient`)
transport whenever the palette opens, pumps preedit/commit/cancel/focus-loss
observations between frames through `text_adapter` and `text_session`, and
revokes the transport on close, blur, or teardown. Non-composing committed text
from `insertText` is inserted directly while idle, and IME preedit updates render
live in the search field with Escape cancelling active composition before
dismissing the palette. macOS accessibility transport remains outside its scope,
and automated E2E still uses synthetic AppKit events rather than physical
Kotoeri keystrokes.

The opt-in `--text-host` mode exercises the standalone transport smoke
(`start` / `Preedit` / `Commit` / `Cancel` / `end` -> `StaleHandle`), while
`--e2e` drives the interactive window loop end-to-end across open, direct
search, disabled-row skipping, activation, reopening, live composition preedit
and Metal pixel verification, composition commit filtering, composition Escape
cancellation, palette close, background key routing, and teardown.

Build or run on macOS with the repository MoonBit toolchain:

    ./script/build_macos_command_palette.sh --build
    ./script/build_macos_command_palette.sh --e2e
    ./script/build_macos_command_palette.sh --run
