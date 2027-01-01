// Updates with Sparkle. ./build.sh --store leaves Sparkle out, because the App Store does its own updating.
import AppKit
#if canImport(Sparkle)
import Sparkle

/// A daily check that finds an update says so in Settings and the icon's menu, and puts a dot on the calendar's gear.
/// It never opens a window over what the user is doing.
final class Updates: NSObject, ObservableObject, SPUStandardUserDriverDelegate {
    static let included = true
    /// The version waiting for the user.
    @Published private(set) var ready: String?
    private lazy var controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: nil, userDriverDelegate: self)

    func start() { controller.startUpdater() }

    var automatic: Bool {
        get { controller.updater.automaticallyChecksForUpdates }
        set { objectWillChange.send(); controller.updater.automaticallyChecksForUpdates = newValue }
    }

    /// Also brings up an update that a daily check already found.
    func check() {
        NSApp.activate(ignoringOtherApps: true)
        controller.checkForUpdates(nil)
    }

    var supportsGentleScheduledUpdateReminders: Bool { true }
    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool { false }
    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        if !handleShowingUpdate { ready = update.displayVersionString }
    }
    func standardUserDriverWillFinishUpdateSession() { ready = nil }
}
#else
final class Updates: ObservableObject {
    static let included = false
    @Published private(set) var ready: String?
    var automatic = false
    func start() {}
    func check() {}
}
#endif
