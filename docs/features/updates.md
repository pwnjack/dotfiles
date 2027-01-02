# Updates

The bar shows a count when repository, AUR or Flatpak updates are waiting, and
nothing when there are none. It also stays while an update runs, and until the
card has shown a result that needs you (a restart, a failure, an upgrade pacman
cannot resolve).

![The update card under the bar](../../screenshots/updates.webp)

Left-click opens the update card. It lists what is pending and installs the
repository and Flatpak updates with a progress bar; you can close it and the
update carries on. When a new kernel needs a restart, the card says so. AUR
updates, and Flatpak updates on their own, open a terminal instead.

Right-click checks again. The AUR helper comes from `options/aurhelper`, and
repository checks need `pacman-contrib` (`checkupdates`). The settings panel's
Bar page can hide the count.

## Setting it up

```bash
bash ~/.config/updates/setup-sudo.sh
```

Run it in your own terminal; it asks for your sudo password itself. It
installs `updates/system-update-root.sh` as the root-owned
`/usr/local/bin/system-update`, writes `/etc/sudoers.d/system-update` and
installs the bar's refresh hook as `/etc/pacman.d/hooks/zz-waybar-updates.hook`. It is
idempotent and verifies the NOPASSWD entry by reading `sudo -n -l`, without
running the update.

**Re-run it only after reviewing `updates/system-update-root.sh`.** Setup
copies that user-writable file to a path that runs as root, so anything able to
change the source gains root the next time setup is run. The installed copy is
what runs between setups.

Until the grant exists the card says "One-click updates are not set up" and
offers a terminal update. `sudo -l` lists the empty-argument rule as
`/usr/local/bin/system-update ""`, and the setup script checks for exactly that
spelling.

What the grant allows, and why AUR updates stay in a terminal, is in the
[privilege model](../internals/update-card.md#privilege-model).
