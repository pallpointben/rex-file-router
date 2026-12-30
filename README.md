# rex-file-router

Click a file link in [Rex](https://www.superlogical.com/rex) and preview it in a floating pane, then
open it in Sublime Text or VS Code at the linked line.

![Clicking a main.swift:69 link in a Claude Code reply opens a floating preview pane with line 69 highlighted](screenshot.png)

Links use a custom `rexopen:` scheme:

```
rexopen:///absolute/path/to/file.swift:42
```

Clicking one opens a floating pane in the Rex tab you're viewing. It shows the file with syntax
highlighting and line numbers, with the linked line highlighted. Additional panes are staggered so
they don't stack exactly on top of each other.

| Key | Action |
| --- | --- |
| `s` | Open in Sublime Text at the line |
| `v` | Open in VS Code at the line |
| `o` | Open in the default app |
| Wheel, arrows, `j`/`k` | Scroll |
| `Space`/`b`, PgDn/PgUp | Page down / up |
| `g`/`G` | Top / bottom |
| `Esc`/`q` | Close |

## Requirements

- macOS with Rex and the Xcode command line tools (`swiftc`)
- [`bat`](https://github.com/sharkdp/bat) for syntax highlighting (optional; falls back to plain text)
- Sublime Text and/or VS Code in `/Applications`

## Install

```sh
./install.sh
```

The first time you click a `rexopen:` link, Rex asks whether to open it. Choose **Always** to skip
the prompt; this is Rex's "Links That Open Apps" setting.

## Using it with Claude Code

Add something like this to `~/.claude/CLAUDE.md` so Claude writes file references as `rexopen:`
links when it runs in Rex:

```markdown
- **File links**: When running in Rex, write file references in chat replies as `rexopen:` links
  with an absolute path and optional line, e.g. `[main.swift:42](rexopen:///path/to/main.swift:42)`.
  Only in chat replies, never in files, commits, or anything published.
```

## How it works

`RexFileRouter.app` is a background app that handles the `rexopen:` URL scheme. For each link it
asks the Rex CLI for the session shown in the Rex app, picks a free staggered position in the active
tab, and calls `session.new_layer` to open a floating pane running `picker.sh`.

It logs to `~/Library/Application Support/RexFileRouter/router.log`.

## Uninstall

```sh
rm -rf ~/Applications/RexFileRouter.app
```
