# Open in Editor — requirements

An OpenClip extension: select a file path, run the action, the file or folder opens in an editor.

macOS 14+ only. For personal use and the public OpenClip extension catalog.

## Options
| Option | Type | Default |
|---|---|---|
| `editor` — path to the editor | `string` | `/Applications/Zed.app` |
| `window` — where to open | `multiple`: `new`, `reuse` | `new` |

`editor` takes an `.app` bundle or a command-line executable, as an absolute or `~/` path. An empty value means the default. If the default is missing, also try `~/Applications/Zed.app`.

Known editors get line numbers and the window option:

| Editor (`.app` or CLI name) | CLI inside the bundle | Position | `new` | `reuse` |
|---|---|---|---|---|
| Zed / `zed` | `Contents/MacOS/cli` | `path:line:col` | `-n` | `-e` |
| Visual Studio Code / `code` | `Contents/Resources/app/bin/code` | `--goto path:line:col` | `-n` | `-r` |
| Sublime Text / `subl` | `Contents/SharedSupport/bin/subl` | `path:line:col` | `-n` | no flag |

Any other editor:
- an executable receives the path only; line numbers and the window option are ignored;
- an `.app` is opened with `/usr/bin/open -a <app> <path>`, also path only.

## Functional
1. Accept one path: absolute (`/…`), home (`~/…`) or `file://` URL. Read the whole selection (`OPENCLIP_TEXT`), not the detected match, which cuts unquoted paths at a space.
2. Parse in this order:
   - trim surrounding whitespace, then one pair of matching quotes or backticks;
   - for `file://`, accept an empty host or `localhost`, percent-decode, and reject other hosts and malformed escapes;
   - reject newlines and control characters;
   - expand a leading `~/` (or a lone `~`) to `$HOME` without `eval`; `~user` is an error.
3. Try the path as written. Only if it does not exist, strip a `:line` or `:line:column` suffix and try again. Use `--goto` only when a position was stripped.
4. Files and folders both open. A line suffix on a folder is ignored.
5. Never create a file: a path that does not exist is an error.

## Errors
Each shows an error toast naming the cause, and opens nothing:
- empty or multi-line selection
- relative path
- path does not exist
- editor path does not exist or cannot be run
- unsupported `file://` URL

If the editor exits non-zero, show "Could not open in editor".

Success is silent. Discard the editor's stdout and stderr. The script prints nothing or one JSON toast, and exits 0. Toasts are fixed strings without the selected path, so `jq` is not needed.

## Safety
- The selected text is untrusted. Pass it as one quoted argument; never `eval` it or build a command string from it.
- The path handed to the editor must start with `/`, checked immediately before launch.
- No network access, no writes.

## Packaging
- Folder `raw/OpenInEditor.openclipext/` with `openclip.json`, `open.sh` (executable), `README.md`.
- Identifier `com.krk.openineditor`, one action of type `script` with `script: "open.sh"` and `output: "none"`.
- `requirements.content: ["path"]` (singular; `"paths"` rejects the package), `minOpenClipVersion: "1.9.0"`.
- Option default key is `default`. Options reach the script as `OPENCLIP_OPTION_EDITOR` and `OPENCLIP_OPTION_WINDOW`.
- GUI apps do not get the shell's `PATH`, so use full paths.
- Where the website docs disagree, follow the catalog's `AGENTS.md`: https://github.com/ganeshmshetty/openclip-extensions

## Catalog submission
- `README.md` is end-user facing (it is rendered on the store page): what it does, examples, both options, which editors get line numbers.
- `./scripts/validate.sh raw/OpenInEditor.openclipext` passes in a fork of the catalog.
- Contribution is MIT licensed; submit by pull request.

## Acceptance
An automated test with a stub editor checks the exact arguments passed for: plain path, `~`, `file://` with `%20`, quoted path, spaces, `:12`, `:12:3`, folder, both window values, an unknown editor, an existing file whose name ends `:12`, and an existing file named `a$(touch PWNED)b` (passed literally, `PWNED` not created).

Nothing runs for: empty, multi-line, relative, missing (including a missing `$(…)` path), `-flag`, bad editor path.

Then manual runs in OpenClip with Zed: both window values, and a file in Documents or on an external volume (to see whether macOS asks for permission).

## Known limits
- The action is hidden for bare relative paths such as `src/x.ts`.
- VS Code and Sublime Text are not installed on the development Mac, so their rows are from their docs and untested.

## Out of scope
Windows and Linux, relative-path resolution, several paths at once, custom argument templates.
