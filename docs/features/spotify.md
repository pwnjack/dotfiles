# Spotify

[SpotX-Bash](https://github.com/SpotX-Official/SpotX-Bash) patches the Spotify
client so the free tier plays without ads: audio ads are never fetched, and
banner, video and upgrade prompts are hidden. It changes nothing Spotify
checks on its servers (no offline downloads, no higher bitrate). Patching the
client is against Spotify's terms of service; use it at your own risk.

Each patch downloads the current `spotx.sh` from SpotX-Official's `main`
branch and runs it as you, unpinned, so it keeps up with new Spotify builds.
That trusts whatever upstream publishes at that moment. It needs no sudo: the
client directory is yours.

## Using it

Start Spotify from the launcher as usual. Each Spotify update removes the patch,
so the launcher puts it back on the next start, with a notification while it
works. If patching fails, Spotify starts unpatched, a notification says why, and
the next start tries again.

Starting `spotify-launcher` from a terminal skips the patching.

## The wallpaper theme

With [Spicetify](https://spicetify.app) installed, Spotify takes its colours from
the wallpaper like the rest of the desktop, and an open window recolours within
a few seconds. The first time, run `spicetify apply` and restart Spotify once.

## Undo it

```bash
rm ~/.local/share/applications/spotify-launcher.desktop
spotify-launcher --force-update   # a stock client
spicetify backup apply            # only to keep the theme
```

[How it is built](../internals/spotify.md)
