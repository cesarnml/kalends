# Kalends

There are other menu bar calendars. Kalends is the pretty one.

Kalends is a menu bar calendar for Apple silicon Macs, macOS 14 or later. It's a homage to Calendars by Qbix, which never made the move to Apple silicon and stops opening in macOS 28. The code and artwork are new.

- **Four icons:** the weekday over the number, like Calendar in the Dock, or a red-topped wall calendar, each in color or monochrome. The first one tells you the day and date, so your Mac's clock doesn't have to.
- **The month, or two weeks:** with week numbers and a dot for each calendar that has something on.
- **The day's events:** from Apple Calendar, so your Google and iCloud accounts are already there. Double-click a day to open it in Calendar.
- **Add an event by typing it:** "Call with Luca Tue 3pm Munich" goes in at your own time. It knows the cities in your clocks, plus UTC, CET, EST, PST and the like.
- **Join:** events with a Zoom, Meet, Teams, Webex or FaceTime link get a button that opens the call.
- **Pin:** keeps Kalends open while you work in other apps.
- **World clocks:** up to eight cities, each with its gap from you. Click a day after the clocks change and you see the new gap.
- **Weather:** the temperature and sky in each of those cities.
- **Seven themes:** Red, like the original, then Midnight, Forest, Ocean, Grape, Graphite and Paper. Each has dark or white days, and Kalends starts with Red and dark.
- **The day you pick:** solid, outlined or brushed.
- **Updates:** Kalends checks once a day and puts a gold dot on the gear when there's a new version.

Your events stay on your Mac. Kalends goes online for three things: the weather, which sends the rough location of the cities you picked to [Open-Meteo](https://open-meteo.com/), looking up a city you add, which asks Apple Maps, and checking for a new version of itself.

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
./build.sh --store     # the App Store build, without Sparkle, in build/store
./release.sh --build "What changed"   # notarized DMG, zip and update feed in build/release
./release.sh "What changed"           # the same, then published on GitHub and Homebrew
```

The first build downloads Sparkle and checks its hash. `assets/dmg/make-background.sh` redraws the DMG window.

## Website

`site/` is [trykalends.vercel.app](https://trykalends.vercel.app), plain HTML, CSS and JavaScript. The calendar on it reads typed events with a copy of the app's rules, and `bun site-tests.js` runs the app's own examples through it.

## License

Kalends is free and open source under the [MIT license](LICENSE).
