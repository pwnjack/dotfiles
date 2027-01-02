# AI sidebar

`Super + A` opens a chat with an AI model on the right of the screen, in the
wallpaper's colours. `Super + A` again, `Esc` or the cross closes it. It stays
open while you work beside it: click a window to type there, click the sidebar
to come back.

You need one [API key](../customise.md#api-keys-and-environment-variables), or
a model on your own computer.

![The AI sidebar with a chat about finding large files](../../screenshots/ai-sidebar.webp)

## Asking

- `Enter` sends, `Shift + Enter` starts a new line.
- The square stops a reply. What has arrived is kept.
- **Retry** asks the last question again, with the model that is chosen now.
- **Edit** changes a question; everything after it is replaced. `Up` in an
  empty message field edits the last one.
- Closing the sidebar does not stop a reply: it is there when you come back.
- Code blocks have their own **Copy** button. Links open in your browser, and
  a picture in a reply is shown as a link, never loaded by itself.

## Pictures

Paste one, drop one on the sidebar, or pick a file with the picture button.
The screen button hides the sidebar and lets you drag over a part of the
screen to ask about it. Pictures are shrunk to 2048 pixels and lose their
metadata, such as where a photo was taken, before they are sent. Click a
picture in the chat to open it.

A model that cannot see pictures says so before you send.

## Models

Click the model's name, or press `Ctrl + M`, to pick another one, also in the
middle of a chat. The list comes from each provider that has a key: Google
Gemini, Anthropic, OpenAI, Mistral, Groq, xAI, DeepSeek and OpenRouter. It is
renewed once a day and when the keys change. The chosen model is remembered.

**On your own computer:** models installed in
[Ollama](https://ollama.com) show up by themselves while it is running. For
another server that speaks OpenAI's format (LM Studio, llama.cpp, vLLM), put
its address in `~/.config/.env`:

```bash
LOCAL_BASE_URL=http://127.0.0.1:1234/v1
```

## Saved chats

Every chat is saved by itself. The clock button, or `Ctrl + H`, lists them;
the search looks inside every message. The bin deletes a chat for good, on the
second press. The sidebar opens on your last chat if it is less than eight
hours old, and on a new one otherwise.

Chats and their pictures are in `~/.local/share/ai-chat/chats`, readable only
by you. What you ask is sent to the provider of the chosen model, with the
rest of that chat, and to nobody else; with a local model nothing leaves the
computer.

## Shortcuts

| Keys | Does |
|---|---|
| `Ctrl + N` | New chat |
| `Ctrl + H` | Saved chats |
| `Ctrl + M` | Models |
| `Ctrl + R` | Retry |
| `Esc` | Back, or close |

How it is built: [internals](../internals/ai-chat.md).
