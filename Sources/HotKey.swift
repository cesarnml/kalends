// The shortcut that opens Kalends from any app, and the control that records a new one.
import Carbon
import SwiftUI

/// Carbon's hot keys need no permission from the user.
final class HotKey: ObservableObject {
    /// True when another app already has the shortcut.
    @Published private(set) var taken = false
    private static let signature = OSType(0x4B4C4E44)  // "KLND"
    private var ref: EventHotKeyRef?
    private var installed = false
    private let pressed: () -> Void

    init(pressed: @escaping () -> Void) { self.pressed = pressed }

    func set(_ shortcut: Shortcut?) {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
        taken = false
        guard let shortcut else { return }
        install()
        taken = RegisterEventHotKey(UInt32(shortcut.code), shortcut.carbonModifiers, EventHotKeyID(signature: Self.signature, id: 1),
                                    GetApplicationEventTarget(), 0, &ref) != noErr
    }

    private func install() {
        guard !installed else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        installed = InstallEventHandler(GetApplicationEventTarget(), { _, _, info in
            guard let info else { return OSStatus(eventNotHandledErr) }
            Unmanaged<HotKey>.fromOpaque(info).takeUnretainedValue().pressed()
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil) == noErr
    }
}

extension Shortcut {
    private static let names: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦", kVK_LeftArrow: "←", kVK_RightArrow: "→",
        kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10",
        kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19",
    ]

    /// Nil unless it has ⌘, ⌃ or ⌥, or is a function key. Anything else would take a key people type with.
    init?(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .control, .option, .shift]), code = Int(event.keyCode)
        let name = Self.names[code] ?? event.charactersIgnoringModifiers?.uppercased() ?? ""
        // These would stop working in every other app.
        if flags == .command, "QWCVXZASNTOPF".contains(name) { return nil }
        let isFunctionKey = name.count > 1 && name.hasPrefix("F")
        guard !name.isEmpty, isFunctionKey || !flags.isDisjoint(with: [.command, .control, .option]) else { return nil }
        self.init(code: code, modifiers: flags.rawValue, key: name)
    }
}

struct ShortcutRecorder: View {
    @ObservedObject var preferences: Preferences
    @ObservedObject var hotKey: HotKey
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 6) {
            Button { monitor == nil ? record() : stop() } label: {
                Text(monitor != nil ? "Press the new shortcut" : preferences.shortcut?.title ?? "Record Shortcut").frame(minWidth: 90)
            }
            if preferences.shortcut != nil, monitor == nil {
                Button { preferences.shortcut = nil } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                    .buttonStyle(.plain).help("Remove shortcut").accessibilityLabel("Remove shortcut")
            }
        }
        .onDisappear(perform: stop)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    private func record() {
        hotKey.set(nil)  // So that pressing the current shortcut records it again instead of opening the calendar.
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if Int(event.keyCode) == kVK_Escape { stop() }
            else if let shortcut = Shortcut(event) { preferences.shortcut = shortcut; stop() }
            else { NSSound.beep() }
            return nil
        }
    }

    private func stop() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        hotKey.set(preferences.shortcut)
    }
}
