# Media

The **media module** shows the title of what is playing, with the artist when
the player gives one, dimmed while it is paused, and hides when no player has
a title to show. Left-click opens the
media card: album art, a seek bar and previous, play or pause, and next. With
two players open (music and a browser tab, say) a row of chips switches which
one the card controls; the bar goes on choosing its own. Middle-click plays or
pauses and the scroll wheel skips tracks. In the card, `Space` plays or
pauses, the left and right arrows seek five seconds and `Esc` closes.

![The media card under the bar](../../screenshots/media.webp)

Media keys play, pause and skip in the player the bar shows.
`~/.config/scripts/hyprland/mediactl.sh play-pause` (or `next`, `previous`) does
the same from a terminal, where a bare `playerctl` acts on whichever player
registered first.

[How it is built](../internals/media-card.md)
