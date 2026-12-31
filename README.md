# rex-file-router

Click a file link in [Rex](https://www.superlogical.com/rex) and preview it in a floating pane, then
open it in your editor at the linked line.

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
| Editor keys | Open in that editor at the line (see [Editors](#editors)) |
| `o` | Open in the default app |
| `f` | Reveal in Finder |
| Wheel, arrows, `j`/`k` | Scroll |
| `Space`/`b`, PgDn/PgUp | Page down / up |
| `g`/`G` | Top / bottom |
| `Esc`/`q` | Close |

## Requirements

- macOS with Rex and the Xcode command line tools (`swiftc`)
- [`bat`](https://github.com/sharkdp/bat) for syntax highlighting (optional; falls back to plain text)

## Install

```sh
./install.sh
```

The first time you click a `rexopen:` link, Rex asks whether to open it. Choose **Always** to skip
the prompt; this is Rex's "Links That Open Apps" setting.

## Editors

Without a config file, the pane offers whichever of these are installed:

| Key | Editor |
| --- | --- |
| `s` | Sublime Text |
| `v` | VS Code |
| `c` | Cursor |
| `z` | Zed |
| `e` | `$EDITOR`, opened inside the pane (if set in Rex's environment) |

To choose your own, create `~/.config/rex-file-router/editors.zsh`. It sets `editors` to a list of
key, label, and command triples, and replaces the defaults entirely. Commands are evaluated with `$f`
(the file), `$line` (the line, possibly empty), and `$target` (`file:line`) set:

```zsh
editors=(
  v "VS Code" 'open -b com.microsoft.VSCode "$f"'
  n "nvim"    'cleanup; exec nvim ${line:+"+$line"} "$f"'
)
```

`cleanup; exec ...` runs a terminal editor in the pane itself. Avoid keys used for scrolling
(`j k g G b q o` and Space).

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
