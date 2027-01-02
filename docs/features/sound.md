# Sound

The bar's **volume icon** opens the sound popover: output and input devices,
volume per app, and which output each app plays on. Scroll on the icon to change
the volume, right-click to mute.

![The sound popover under the bar](../../screenshots/sound.webp)

Changing the volume, muting, or switching the microphone shows a small display
at the bottom of the screen for a moment, over fullscreen windows too. It stays
away while the sound popover is open, which shows the same thing.

To send one app somewhere else, open **Apps** and click its route label. The
choice is remembered for that app; **Default (follows Devices)** undoes it.

Rename devices, or hide the ones you never use, on the settings panel's Sound
page. For 7.1 sound on headphones, see [virtual surround](virtual-surround.md).

How it is built: [popover](../internals/sound-popover.md),
[volume display](../internals/volume-display.md)
