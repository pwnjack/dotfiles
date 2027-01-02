# Weather

The **weather** beside the clock shows the condition and temperature now; its
tooltip adds wind, humidity, pressure and the sun times. Left-click opens the
weather card: the next 21 hours in 3-hour steps and seven days, each with its
low and high on one scale. The card opens on the last forecast for the bar's
place and asks Open-Meteo for a new one only when it has none or that one is
15 minutes old. The place
is the one the bar's `waybar-weather` service found; to set it by hand, put
`<city>,<country>` in `~/.config/waybar-weather/cityname`.

There is nothing to press in the card: `Esc` or a click outside closes it, and
opening it again retries.

![The weather card under the bar](../../screenshots/weather.webp)

[How it is built](../internals/weather-card.md)
