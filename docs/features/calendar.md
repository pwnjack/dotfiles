# Calendar

Your iCloud calendars on the bar and in a card. The bar shows the next event
beside the clock; the card has the month, the coming week and each day, and
adds, edits and deletes events. Changes sync both ways with your iPhone.

![The calendar card under the bar](../../screenshots/calendar.webp)

Only iCloud is supported.

## Sign in

Apple requires an app-specific password for other calendar apps. Create one at
account.apple.com, under Sign-In and Security. Then open the settings panel's
Calendar page (`Super + I`), enter your Apple ID and that password, and choose
*Sign in*. The password is kept in the GNOME keyring.

In a terminal, `~/.config/scripts/calendar/setup.sh --sign-in` does the same.

The same page signs you out, hides calendars, and sets the calendar, alert and
duration a new event starts with. Events sync every 15 minutes, when the card
opens and after each change you make.

## Open it

| Do this | Get this |
|---|---|
| Click the clock | The month |
| Click the next event | The coming week |
| `Super + Shift + E` | A new event |
| Right-click the next event | Sync now |

`Esc` goes back one level at a time; a click outside closes the card. A new
event you had given a title is kept as a draft.

In the month, a dot marks a day with events. Click a day to see its timeline,
scroll to change month, and click the month's name for the whole year.

## The next event on the bar

The Bar page sets the mode in `options/bar-agenda`:

| Mode | Shows |
|---|---|
| `soon` (default) | In progress, or starting within 12 hours |
| `today` | In progress, or starting before midnight |
| `next` | In progress, or the next timed event in the snapshot |
| `hidden` | Nothing |

An event later than seven days from today never shows there, whichever mode is
set.

## Add an event

Press **+** in the card, or `Super + Shift + E`. Only a title is required. Times
can be typed as `18`, `18:00`, `18.30` or `6pm`, or stepped by a quarter of an
hour with the wheel. The timeline shows what else is on that day: click a free
gap to move the event there. Overlaps are pointed out, never blocked.

## Edit or delete

Click an event to open it. A repeating event asks whether you mean *This event
only* or *All events*. Invitations and events in read-only calendars open
without being editable. Declined invitations are hidden unless the Calendar
page's *Show declined invitations* is on.

## When something is off

- **Offline:** the card keeps showing the last copy and says how old it is.
- **Sign-in rejected:** sign in again on the settings panel's Calendar page.
- **"This event changed elsewhere":** it was edited on another device while you
  had it open. Open it again.

Every error state, the sync path and the files are in
[how it is built](../internals/calendar.md).
