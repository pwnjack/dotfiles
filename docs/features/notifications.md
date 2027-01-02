# Notifications and the password prompt

Popups show under the bar, in the corner you choose. `Super + Shift + N` or the
bar's bell opens the list of everything that arrived.

![The notification list under the bar](../../screenshots/notifications.webp)

## Popups

- A click does what the app offers, such as opening the chat. Without an offer it
  puts the popup away in the list.
- The buttons are the app's own. The cross, or a middle click, removes it.
- They leave after 5 seconds and wait in the list. While the pointer is on one,
  none of them leaves. Urgent ones, with a red edge, stay until you close them.
- At most four show at once; older ones are in the list.

## The list

- One group per app. "2 more" opens the rest.
- **Do not disturb** keeps popups away, except urgent ones, and is remembered after
  a restart. Everything still lands in the list.
- By keyboard: arrows to move, `→` opens a group, `Enter` opens a notification,
  `Delete` removes it, `Shift + Delete` clears everything, `D` switches do not
  disturb, `Esc` closes.

The list is empty again after you log out.

## The password prompt

When an app needs an administrator, a prompt like the lock screen's asks for your
password. `Enter` allows, `Esc` or Cancel refuses. A click beside it does nothing.
**Details** shows the name of the permission.

## Settings

The Notifications page of the [settings panel](settings-panel.md) has the corner,
the times and the widths.

## Going back to SwayNC

Turn off **New notifications** on that page. SwayNC and the old password prompt
take over at once; turning it on switches back. From a terminal:

```bash
echo disabled > ~/.config/options/quickshell-notifications
~/.config/scripts/hyprland/notifications.sh apply
```

The same happens by itself when the new ones stop working, until the next login,
and a notification tells you.

[How it is built](../internals/notifications.md)
