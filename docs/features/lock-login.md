# Lock and login screens

`Super + L` locks the screen. By default that is Hyprlock, and the login screen
is whatever SDDM theme you have. The dotfiles bring their own version of both,
drawn alike. They are separate switches, and both are off until you want them.

## The new lock screen

Switch on **New lock screen** in the [settings panel](settings-panel.md) under
Power, Lock & sleep (`options/quickshell-lock`). The next lock uses it.

- The desktop blurs away and the [desktop clock](desktop-clock.md) grows into the
  middle. After the right password it goes back to its place.
- A wrong password shakes the field and says so. After three, the account is
  blocked for ten minutes, as before, and the screen counts them down.
- The keyboard button at the bottom opens an **on-screen keyboard**, so you can
  type a password with only a mouse or a touchscreen.
- With more than one keyboard layout, the button beside it shows the one in use
  and switches. Caps Lock is pointed out under the field and in it.
- What is playing can be paused or skipped. The power button offers Sleep,
  Restart and Shut down; the last two ask once more.
- With a fingerprint enrolled (`fprintd-enroll`), touching the reader unlocks.
- Your picture is `~/.face`, or the one the system has for your account.

**It cannot lock you out.** Hyprlock waits behind it. If the new screen does not
start, crashes or freezes, Hyprlock takes its place within seconds, the
session stays locked all the time, and a notification tells you afterwards.

## The new login screen

```bash
~/.config/sddm/setup-theme.sh preview    # look at it in a window
~/.config/sddm/setup-theme.sh install    # test it, install it, switch to it
~/.config/sddm/setup-theme.sh remove     # back to the theme you had
```

`install` asks for your password, and refuses a theme SDDM cannot load. The
wallpaper, colours, fonts and clock then follow the desktop. Should an update of
SDDM ever break it, SDDM shows its own plain login screen instead. Run
`install` again after an update of the dotfiles; `doctor.sh` tells you when.

After the password there is a moment of black while Hyprland starts. The clock
cannot cross that gap, so on login it only sets off towards its place.

## More keyboard layouts

The on-screen keyboard knows Italian and US; with any other it shows the US
letters. A layout is one line in `quickshell/greet/layouts.mjs`.

[How it is built](../internals/lock-login.md)
