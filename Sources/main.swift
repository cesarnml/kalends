// Kalends: a menu bar calendar for Apple silicon, after Qbix's Calendars. docs/design.md says why things are the way they are.
import AppKit

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
