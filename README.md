# Kalends

Your menu bar has a date.

Kalends is a menu bar calendar for Apple silicon Macs, macOS 14 or later. It brings back the look of Calendars, the Intel app by Qbix that stops opening in macOS 28. Kalends is a new app with its own code and artwork, and isn't connected to Qbix.

- **Four icons:** a red-topped wall calendar, or the weekday over the number like Calendar in the Dock, each in color or monochrome.
- **The month, or two weeks:** with week numbers and a dot for each calendar that has something on.
- **The day's events:** from Apple Calendar, so your Google and iCloud accounts are already there. Double-click a day to open it in Calendar.
- **Add an event by typing it:** "Call with Luca Tue 3pm Munich" goes in at your own time. It knows the cities in your clocks, plus UTC, CET, EST, PST and the like.
- **Join:** events with a Zoom, Meet, Teams, Webex or FaceTime link get a button that opens the call.
- **Pin:** keeps Kalends open while you work in other apps.
- **World clocks:** up to eight cities, each with its gap from you. Click a day after the clocks change and you see the new gap.

- **Weather:** the temperature and sky in each of those cities.
- **Seven themes:** Red, like the original, then Midnight, Forest, Ocean, Grape, Graphite and Paper. Each has white or dark days.

Your events stay on your Mac. Kalends goes online for two things: the weather, which sends the rough location of the cities you picked to [Open-Meteo](https://open-meteo.com/), and looking up a city you add, which asks Apple Maps.

## Keys

⇧⌘K opens Kalends from any app. You can change it in Settings.

| Key | What it does |
| --- | --- |
| ← → ↑ ↓ | Move by a day or a week |
| ⌘← ⌘→ | Move by a month |
| ⌘↑ ⌘↓ | Move by a year |
| Space | Go to today |
| ↩ | Open the day in Calendar |
| 1 to 9 | Show one calendar on its own. Press the number again for all of them |
| ⌘1 ⌘2 | Full or compact view |
| ⌘N | Add an event |
| ⌘, | Settings |
| Esc | Close |

## Build

```bash
./test.sh              # checks; ./test.sh build/shots also draws every screen
./build.sh install     # builds, signs and copies to /Applications
```
