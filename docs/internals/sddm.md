# SDDM greeter wallpaper sync

`sddm/watch_wallpaper.sh` follows awww changes and asks `sddm/update_sddm.sh` to
refresh the greeter background. The passwordless-sudo target is a root-owned
copy of `sddm/update_sddm_root.sh` in `/usr/local/bin`, never a user-writable
script; never point a sudo rule at one, and review the source before re-running
setup. The sudo rule pins the sole argument to the invoking username, and the
decode-as-user, temporary-file and atomic-rename flow is in
[sddm/README.md](../../sddm/README.md#setup).

- The helper holds one lock (`/run/lock/sddm-wallpaper.lock`) from wallpaper discovery to publication, so two helpers started by the watcher cannot publish out of order.
- The helper sets its own `PATH` and runs with `bash -p`: sudo passes the caller's `PATH` through when sudoers sets no `secure_path`, and root would then run whatever sits first in a user-writable directory. The decode is bounded to a minute, because it holds the lock.
- The resolved theme and `Backgrounds` directories must be root-owned and not writable by group or others, so an unprivileged user cannot substitute either side of the rename.
- The doctor's `check_sddm` mirrors the helper's rules (the `[Theme]` `Current` grammar and this ownership and mode test), using the effective `sudo -l` grant; a change to one lands in the other and in `scripts/doctor/test/test-sddm.sh` (the doctor) and `sddm/test-sddm.sh` (the scripts), or the doctor reports healthy while every sync fails.
- The helper's wallpaper discovery runs as the user and duplicates `scripts/lib/wallpaper.sh` on purpose, since root must not source a user-writable file; `sddm/test-sddm-discovery.sh` pins it.
- For the dotfiles' own login screen the helper also copies colours, fonts and clock settings from the user's cache; how, and what it lets through, is in [lock-login.md](lock-login.md#the-login-theme).
