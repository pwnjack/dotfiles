# AI sidebar

`quickshell/ai-chat/shell.qml` is the on-demand sidebar started by
`scripts/hyprland/ai-chat.sh` (`Super + A`). IPC target `ai-chat`: `ping`,
`toggle`, `close`, `status` (counts and states only, never a chat's words).
Using it: [the feature page](../features/ai-sidebar.md).

## What owns what

| Piece | Owns |
| --- | --- |
| `scripts/ai-chat/chat.mjs` | The only thing that reaches an AI service, reads a key, or reads and writes a saved chat. One command per run; its header lists them. |
| `scripts/ai-chat/providers.mjs` | The provider table and the four request formats (Gemini, Anthropic Messages, OpenAI Responses, OpenAI-style chat). Free of I/O. |
| `scripts/ai-chat/store.mjs` | Saved chats: one folder per chat in `~/.local/share/ai-chat/chats`, `chat.json` beside its pictures. |
| `scripts/ai-chat/prompt.md` | The system prompt. |
| `markdown.mjs`, `highlight.mjs` | A reply as blocks, and code as coloured HTML. Every character of a reply is escaped here. |
| `model.mjs` | The panel's decisions: the picker's and the history's rows, what can be sent, a draft. |
| `shell.qml` | The controller and the window. |
| `Panel.qml` and the rest | Drawing only. The controller's contract is in `Panel.qml`'s header. |

## Rules

- **Nothing you type is in a process list.** The helper takes one line of JSON
  on stdin and answers in lines of JSON. Keys never leave the helper.
- **`Prose.qml` is the only element that draws markup**, and only what
  `markdown.mjs` and `highlight.mjs` built. A picture in a reply becomes a
  link: loading it would tell its server what the model was made to write.
- **A provider is one row** in `PROVIDERS`, if it speaks a known format.
  `<ID>_BASE_URL` in `.env` replaces its address. Model lists are asked for,
  not written down: only `DEFAULT_MODEL` names one.
- **The cache of model lists** (`~/.cache/ai-chat/models.json`) lasts a day and
  ends when `.env` changes. Local servers are asked every time.
- **Stop is SIGTERM.** The helper saves what has arrived. A retry that brings
  nothing gives the old reply back.
- **Closing hides the window while a reply arrives**; the process exits once
  the reply is saved. Otherwise it exits on close, and nothing runs.
- **A picture's type comes from its bytes**, and ImageMagick is told that type,
  so a file's name never picks a decoder.
- **The screen button closes the window first**, and calls
  `screenshot.sh region --stdout`. The `noanim-ai-chat` layer rule keeps a
  fading sidebar out of the picture.
- **The keyboard is taken on opening, then on demand**: exclusive for 250 ms,
  so typing works at once, then the focused window decides.
- **The log stays at its end until you scroll up.** Only scrolling lets go:
  `contentY` also moves when a finished reply replaces the live one.
- V4, Quickshell's JavaScript engine, lacks object spread, `matchAll` and
  `Array.at`. The `.mjs` files in `quickshell/ai-chat/` avoid them; those in
  `scripts/ai-chat/` run in Node.

## Tests

- `scripts/ai-chat/test-ai-chat.sh`: the helper, against stand-in servers for
  each format, in a private home.
- `quickshell/ai-chat/test/run-tests.sh`: Markdown, highlighting and rows in
  Node, and the real `Panel.qml` offscreen.
- `scripts/hyprland/test-ai-chat.sh`: the launcher.

No test reaches a real service, so a provider that changes its format shows
only in use: the message under the question names the provider and what it said.
