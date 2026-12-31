# Customise

Most settings have a row in the [settings panel](features/settings-panel.md)
(`Super + I`). This page is for the rest, and for editing files by hand.

## Configuration files

| Component | Location |
|-----------|----------|
| Hyprland | `~/.config/hypr/hyprland.lua` |
| Waybar | `~/.config/waybar/config.jsonc` |
| Terminal | `~/.config/ghostty/config` |
| Shell | `~/.config/fish/config.fish` |
| Fuzzy finder (Ctrl+R history, Ctrl+T file, Alt+C cd) | `~/.config/fish/conf.d/fzf.fish` |
| Git diffs (delta; identity stays in `~/.gitconfig`) | `~/.config/git/config` |
| Editor | `~/.config/nvim/` |
| Keybinds | `~/.config/hypr/config/software/keybinds.lua` |

## Quick edits

```bash
# Change default browser
echo "firefox" > ~/.config/options/browser

# Change default terminal
echo "ghostty" > ~/.config/options/terminal

# Change primary monitor. Leave this EMPTY for no preference: hyprlock then
# draws on every monitor, and wallpaper scripts use the first monitor awww
# reports (what a single-monitor machine wants). The settings panel (Super + I)
# writes this file, and the overlay renders the lock screen's monitor from it.
echo "HDMI-A-1" > ~/.config/options/mainmonitor

# Edit keybindings
nvim ~/.config/hypr/config/software/keybinds.lua
```

## Default applications

The settings panel's **Default Apps** page (`Super + I`) sets the apps the
keybindings launch and what opens each kind of link and file. How each choice
reaches programs is in [default-apps.md](internals/default-apps.md).

## User preferences

Simple text files in `~/.config/options/`, mostly written by the settings
panel. A change you make by hand or in the panel is kept as a per-machine
override, and deleting a file resets it to the default.
[options.md](internals/options.md) describes the files, and
[state.md](internals/state.md) how the overlay renders them.

## Visual tweaks

**Blur and rounding:** `~/.config/hypr/config/looks/decor.lua`

```lua
hl.config({
    decoration = {
        rounding = 18,
        blur = { enabled = true, size = 4, passes = 2 },
    },
})
```

**Animations:** `~/.config/hypr/config/looks/animations.lua`

Most of these values also have a row on the settings panel's Appearance,
Windows and Animations pages, which writes per-machine overrides instead of
editing the tracked files.

## Displays

Use the Displays page of the settings panel (`Super + I`). Per-machine rules
are written to `~/.local/state/hypr/monitors.lua`, which
`hypr/config/hardware/monitor.lua` loads; the tracked file itself stays
host-neutral.

## Startup applications

Edit `~/.config/hypr/config/setup/autostart.lua` and add a line to its
`hyprland.start` handler:

```lua
hl.exec_cmd("your-app")
```

A daemon that should come back after a crash goes through
`scripts/hyprland/respawn.sh`, as Waybar, SwayNC, hypridle and hyprsunset do:

```lua
hl.exec_cmd("$HOME/.config/scripts/hyprland/respawn.sh your-daemon")
```

It restarts the daemon when it dies uncleanly, leaves it down after a clean
exit or `pkill`, and stops trying, with a notification, after five crashes in
30 seconds. The packaged systemd user units are not used: when a unit's main
process crashes, systemd kills everything left in its cgroup, which would take
down every window opened from the bar, or a running hyprlock with hypridle.
If the daemon's package also ships D-Bus activation for its unit, as SwayNC's
does, add a drop-in under `systemd/user/<unit>.d/` so the unit skips itself
while your copy runs (see `systemd/user/swaync.service.d/respawn.conf`).

XDG autostart entries are managed on the settings panel's Startup page.

## Waybar modules

Edit `~/.config/waybar/config.jsonc`; `Super + Shift + B` reloads the bar.
Which resource modules show, and the bar's position and style, are set on the
settings panel's Bar page.

## Window rules

Edit `~/.config/hypr/config/software/rules.lua`:

```lua
hl.window_rule({
    name = "float-your-app",
    match = { class = "^(your-app)$" },
    float = true,
})
```

## API keys and environment variables

API keys and secrets are stored in `~/.config/.env` (git-ignored).

### Setup

`install.sh` creates `.env` from the template if it is missing. To do it by
hand:

```bash
cp ~/.config/.env.example ~/.config/.env
nano ~/.config/.env    # fill in your keys
```

### Supported keys

- `GEMINI_API_KEY` - Google Gemini (the AI sidebar's and aichat's default)
- `OPENAI_API_KEY` - OpenAI/ChatGPT (optional)
- `ANTHROPIC_API_KEY` - Claude (optional)
- `GROQ_API_KEY` - Groq (optional)
- `MISTRAL_API_KEY` - Mistral (optional)
- `XAI_API_KEY` - xAI (optional)
- `DEEPSEEK_API_KEY` - DeepSeek (optional)
- `OPENROUTER_API_KEY` - OpenRouter (optional)

`LOCAL_BASE_URL` is the address of an AI server of your own, and
`OLLAMA_BASE_URL` replaces Ollama's if it is not on this computer (see
[AI sidebar](features/ai-sidebar.md#models)).

The `.env` file is loaded by:

- Fish, on startup
- the [AI sidebar](features/ai-sidebar.md) (`Super + A`), each time it asks

### Security

- `.env` is git-ignored and never committed
- `.env.example` is the tracked template; it holds no real keys
- Keep your API keys private
