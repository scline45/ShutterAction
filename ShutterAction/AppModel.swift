import SwiftUI
import UIKit
import LockedCameraCapture

/// Decides what happens when the app opens:
/// - Camera Control press, Home Screen tap, or unlock from the Lock Screen → run the chosen shortcut.
/// - Long-press icon → "Choose Shortcut", or no shortcut chosen yet → show setup.
/// After handing off to Shortcuts the app quits, so every button press is a fresh launch.
final class AppModel: ObservableObject {
    static let shared = AppModel()

    static let setupQuickActionType = "com.scottcline.ShutterAction.setup"
    static let syncShortcutName = "Shutter Action Sync"

    private enum LaunchIntent { case run, setup }
    private enum Keys {
        static let selected = "selectedShortcut"
        static let known = "knownShortcuts"
    }

    @Published var selectedShortcut: String {
        didSet { UserDefaults.standard.set(selectedShortcut, forKey: Keys.selected) }
    }
    @Published var knownShortcuts: [String] {
        didSet { UserDefaults.standard.set(knownShortcuts, forKey: Keys.known) }
    }
    @Published var showSetup = false
    @Published var statusMessage: String?

    private var launchIntent: LaunchIntent = .run
    private var handledLaunch = false
    private var awaitingCallback = false
    private var lastRun = Date.distantPast

    private init() {
        selectedShortcut = UserDefaults.standard.string(forKey: Keys.selected) ?? ""
        knownShortcuts = UserDefaults.standard.stringArray(forKey: Keys.known) ?? []
    }

    // MARK: Launch handling

    func noteLaunchOptions(_ options: UIScene.ConnectionOptions) {
        if options.shortcutItem?.type == Self.setupQuickActionType {
            launchIntent = .setup
        } else if let url = options.urlContexts.first?.url {
            launchIntent = (url.host == "run") ? .run : .setup
        } else if options.userActivities.contains(where: { $0.activityType == NSUserActivityTypeLockedCameraCapture }) {
            launchIntent = .run
        }
    }

    func scenePhaseChanged(_ phase: ScenePhase) {
        switch phase {
        case .active:
            guard !handledLaunch else { return }
            handledLaunch = true
            switch launchIntent {
            case .setup: showSetup = true
            case .run: requestRun()
            }
        case .background:
            // Quit whenever we leave (except while waiting for the sync callback),
            // so the next Camera Control press is always a clean launch that runs the shortcut.
            if !awaitingCallback { exit(0) }
        default:
            break
        }
    }

    func handle(shortcutItem: UIApplicationShortcutItem) {
        if shortcutItem.type == Self.setupQuickActionType { showSetup = true }
    }

    func handle(url: URL) {
        guard url.scheme == "shutteraction" else { return }
        switch url.host {
        case "run":
            requestRun()
        case "setup":
            showSetup = true
        case "sync":
            awaitingCallback = false
            let result = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "result" })?.value ?? ""
            let names = result
                .split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && $0 != Self.syncShortcutName }
            let unique = Array(NSOrderedSet(array: names)) as? [String] ?? names
            if unique.isEmpty {
                statusMessage = "The sync shortcut didn't send any names back. Check that it ends with Stop and Output."
            } else {
                knownShortcuts = unique.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
                statusMessage = "Synced \(unique.count) shortcuts."
            }
            showSetup = true
        case "sync-error":
            awaitingCallback = false
            statusMessage = "Couldn't run “\(Self.syncShortcutName)”. Create it in Shortcuts first (see below)."
            showSetup = true
        default:
            break
        }
    }

    // MARK: Actions

    func requestRun() {
        let name = selectedShortcut.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else {
            statusMessage = "Pick a shortcut for Camera Control to run."
            showSetup = true
            return
        }
        guard Date().timeIntervalSince(lastRun) > 2 else { return }
        lastRun = Date()

        var components = URLComponents()
        components.scheme = "shortcuts"
        components.host = "run-shortcut"
        components.queryItems = [URLQueryItem(name: "name", value: name)]
        guard let url = components.url else { return }

        UIApplication.shared.open(url) { [weak self] success in
            if !success {
                self?.statusMessage = "Couldn't open Shortcuts."
                self?.showSetup = true
            }
        }
    }

    func syncShortcutList() {
        var components = URLComponents()
        components.scheme = "shortcuts"
        components.host = "x-callback-url"
        components.path = "/run-shortcut"
        components.queryItems = [
            URLQueryItem(name: "name", value: Self.syncShortcutName),
            URLQueryItem(name: "x-success", value: "shutteraction://sync"),
            URLQueryItem(name: "x-error", value: "shutteraction://sync-error"),
            URLQueryItem(name: "x-cancel", value: "shutteraction://sync-error"),
        ]
        guard let url = components.url else { return }
        awaitingCallback = true
        UIApplication.shared.open(url) { [weak self] success in
            if !success {
                self?.awaitingCallback = false
                self?.statusMessage = "Couldn't open Shortcuts."
            }
        }
    }

    func addShortcut(named raw: String) {
        let name = raw.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        if !knownShortcuts.contains(name) {
            knownShortcuts.append(name)
            knownShortcuts.sort { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        }
        selectedShortcut = name
    }
}
