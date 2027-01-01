# Kalends design

Agreed with Cesar on January 1, 2027.

## Why
Qbix's Calendars had the best design of the small menu bar calendars, but it is Intel only and abandoned. Staying true to its look matters more than adding features. The one real addition is world clocks, because Cesar works with people in several time zones.

## Decided
- Red is the default theme and comes first. Six more follow it: Midnight, Forest, Ocean, Grape, Graphite and Paper. A theme covers every month: no themes per month, photo backgrounds or opacity.
- World clocks show live times and the gap from here. No slider for trying other hours.
- Events come from Apple Calendar only. No accounts of our own, and nothing is changed there except by adding an event.
- Three ways to get it from one codebase: a notarized download with Sparkle, Homebrew, and the App Store (built without Sparkle).
- Adding an event is one typed line, not a form: Apple Calendar already has the form. A city right after the time means that city's time.
- A pin keeps the calendar open, and events with a video call get a Join button. No tasks and no other views.
- Changing how the calendar looks in Settings shows the calendar, and it stays up until Settings closes.
- The name is Kalends, for the first day of the Roman month and the root of "calendar". It lives at trykalends.vercel.app: Kalends is free, so no domain to buy (Cesar, 2027-01-01).

- The menu bar icon starts as the weekday over the number (Cesar, 2027-01-01). It says the day and date, so the Mac's clock can go back to only telling the time. The wall calendar is the homage to Calendars.
- The page sells with a short claim and something to try, not with lists. No history of the name, no clothing jokes ("dressed"), and examples have to sell Kalends too.

## Left to the builder
- Out of the box Kalends is red with dark days and a solid chosen day (Cesar, 2027-01-01): minimal, with the red month heading for a little pop. White days, as in the original, and matching macOS are settings.
- Week numbers are ISO weeks. The original repeated week 1 in January 2027.
- A click never turns the page, so the second click of a double-click lands on the same day.
- The app is sandboxed from the start because the App Store requires it. Opening Calendar on a day needs the Apple Events exception in `Kalends.entitlements`. If App Review objects, that build opens Calendar without going to the day.
- Weather comes from Open-Meteo. The plan was Apple's WeatherKit, but Apple doesn't offer it to Developer ID apps, so the direct and Homebrew versions couldn't use it. Open-Meteo is free for apps without subscriptions or ads; charging for Kalends would need their paid plan. Its license requires the credit in Settings.
- Nothing runs while the calendar is closed: no timers and no fetching.

## Decided at launch (2027-01-01)
- Flat over textured. Cesar turned down the first, textured DMG window, and the brushed chosen day looked to him like laminate. Solid is the default now, with outline and brushed in Settings.
- The app asks trykalends.vercel.app for updates and `vercel.json` passes it on, so the files can move without breaking installed copies.
- Sparkle runs its installer outside the sandbox through `Installer.xpc`. Its downloader isn't included because Kalends can already go online.

## Order
1. The app in red (done). 2. Weather and more themes (done). 3. DMG, Sparkle and Homebrew (done, 1.0 on 2027-01-01). 4. App Store.
