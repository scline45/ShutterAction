import SwiftUI
import UIKit
import LockedCameraCapture
import AVFoundation

/// Decides what happens when the app opens:
/// - Camera Control press, Home Screen tap, or unlock from the Lock Screen → run the chosen shortcut,
///   or open the chosen app link directly (no stop in Shortcuts).
/// - Long-press icon → "Choose Shortcut", or no shortcut chosen yet → show setup.
/// After handing off to Shortcuts the app quits, so every button press is a fresh launch.
final class AppModel: ObservableObject {
    static let shared = AppModel()

    static let setupQuickActionType = "com.scottcline.ShutterAction.setup"
    static let syncShortcutName = "Shutter Action Sync"
    /// iCloud share link for the sync shortcut, so it can be added in one tap.
    static let syncShortcutShareURL = URL(string: "https://www.icloud.com/shortcuts/cf2c3dae03044021accf83c0d4d8348e")!

    /// `.open`: a plain launch (Home Screen tap, app switcher) — runs only if auto-run is on.
    /// `.run`: an explicit request (Camera Control from the Lock Screen, shutteraction://run) — always runs.
    private enum LaunchIntent { case open, run, setup }
    private enum Keys {
        static let selected = "selectedShortcut"
        static let known = "knownShortcuts"
        static let kind = "selectedKind"
        static let linkID = "selectedLinkID"
        static let customLink = "customLink"
        static let pendingTest = "pendingLinkTest"
        static let testResults = "linkTestResults.v2"
        static let oldTestResults = "linkTestResults"
        static let autoRun = "autoRunOnOpen"
        static let onboarded = "onboardingComplete"
        static let testedOnce = "testedOnce"
        static let cameraControlSet = "cameraControlConfirmed"
    }

    /// How a tested link behaved, as reported by the user after trying it.
    enum LinkResult: String, CaseIterable {
        case rightScreen, appOnly, failed
        var title: String {
            switch self {
            case .rightScreen: return "Right screen"
            case .appOnly: return "App only"
            case .failed: return "Didn't open"
            }
        }
        var symbol: String {
            switch self {
            case .rightScreen: return "checkmark.circle.fill"
            case .appOnly: return "exclamationmark.circle.fill"
            case .failed: return "xmark.circle.fill"
            }
        }
    }

    /// What Camera Control does: run a named shortcut, or open a link straight into an app.
    enum TargetKind: String { case shortcut, link }
    static let customLinkID = "custom"

    @Published var selectedShortcut: String {
        didSet { UserDefaults.standard.set(selectedShortcut, forKey: Keys.selected) }
    }
    @Published var knownShortcuts: [String] {
        didSet { UserDefaults.standard.set(knownShortcuts, forKey: Keys.known) }
    }
    @Published var targetKind: TargetKind {
        didSet { UserDefaults.standard.set(targetKind.rawValue, forKey: Keys.kind) }
    }
    /// A `LinkPresets` id, or `customLinkID` for `customLink`.
    @Published var selectedLinkID: String {
        didSet { UserDefaults.standard.set(selectedLinkID, forKey: Keys.linkID) }
    }
    @Published var customLink: String {
        didSet { UserDefaults.standard.set(customLink, forKey: Keys.customLink) }
    }
    /// Link results keyed by the exact link tried; kept between launches.
    @Published var linkResults: [String: LinkResult] {
        didSet {
            UserDefaults.standard.set(linkResults.mapValues(\.rawValue), forKey: Keys.testResults)
        }
    }
    /// The link the user just tried; set when they come back so the app asks how it went.
    @Published var linkAwaitingVerdict: String?
    @Published var showLinkTester = false
    /// When off, opening the app shows setup instead of running the Camera Control action.
    /// Handy while testing; Camera Control presses still run.
    @Published var autoRunOnOpen: Bool {
        didSet { UserDefaults.standard.set(autoRunOnOpen, forKey: Keys.autoRun) }
    }
    /// iOS greys Shutter Action out in Settings › Camera › Camera Control until it has
    /// camera access. The app never uses the camera; it only needs the permission.
    @Published var cameraAccess: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    /// First-run checklist state. Until setup is finished, opening the app always shows setup.
    @Published var onboardingComplete: Bool {
        didSet { UserDefaults.standard.set(onboardingComplete, forKey: Keys.onboarded) }
    }
    @Published var didTestOnce: Bool {
        didSet { UserDefaults.standard.set(didTestOnce, forKey: Keys.testedOnce) }
    }
    /// iOS doesn't tell apps whether they're the Camera Control app, so the user confirms it.
    @Published var confirmedCameraControl: Bool {
        didSet { UserDefaults.standard.set(confirmedCameraControl, forKey: Keys.cameraControlSet) }
    }
    @Published var showSetup = false
    @Published var statusMessage: String?

    private var launchIntent: LaunchIntent = .open
    private var handledLaunch = false
    private var awaitingCallback = false
    private var lastRun = Date.distantPast

    private init() {
        selectedShortcut = UserDefaults.standard.string(forKey: Keys.selected) ?? ""
        knownShortcuts = UserDefaults.standard.stringArray(forKey: Keys.known) ?? []
        targetKind = TargetKind(rawValue: UserDefaults.standard.string(forKey: Keys.kind) ?? "") ?? .shortcut
        selectedLinkID = UserDefaults.standard.string(forKey: Keys.linkID) ?? ""
        customLink = UserDefaults.standard.string(forKey: Keys.customLink) ?? ""
        autoRunOnOpen = UserDefaults.standard.object(forKey: Keys.autoRun) as? Bool ?? true
        onboardingComplete = UserDefaults.standard.bool(forKey: Keys.onboarded)
        didTestOnce = UserDefaults.standard.bool(forKey: Keys.testedOnce)
        confirmedCameraControl = UserDefaults.standard.bool(forKey: Keys.cameraControlSet)
        UserDefaults.standard.removeObject(forKey: Keys.oldTestResults)
        let stored = UserDefaults.standard.dictionary(forKey: Keys.testResults) as? [String: String] ?? [:]
        linkResults = stored.compactMapValues(LinkResult.init(rawValue:))
    }

    // MARK: First-run setup

    /// "Test it now" from the setup screen.
    func testFromSetup() {
        didTestOnce = true
        requestRun()
    }

    func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    func finishOnboarding() {
        onboardingComplete = true
        autoRunOnOpen = true
        statusMessage = nil
    }

    func restartOnboarding() {
        onboardingComplete = false
        didTestOnce = false
        confirmedCameraControl = false
    }

    // MARK: Camera access

    func refreshCameraAccess() {
        cameraAccess = AVCaptureDevice.authorizationStatus(for: .video)
    }

    /// Asks once; if the user said no before, iOS won't ask again, so open Settings instead.
    func requestCameraAccess() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] _ in
                DispatchQueue.main.async { self?.refreshCameraAccess() }
            }
        case .denied, .restricted:
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        default:
            refreshCameraAccess()
        }
    }

    // MARK: Link testing

    /// Whether some installed app claims this link's scheme (only for schemes listed in Info.plist).
    func appInstalled(for link: String) -> Bool {
        guard let url = URL(string: link) else { return false }
        return UIApplication.shared.canOpenURL(url)
    }

    /// Opens one link on its own. The app remembers the test, so when the user comes
    /// back it asks how it went instead of running the Camera Control action.
    func testLink(_ link: String) {
        guard let url = URL(string: link) else { return }
        UserDefaults.standard.set(link, forKey: Keys.pendingTest)
        UIApplication.shared.open(url) { [weak self] success in
            guard let self, !success else { return }
            UserDefaults.standard.removeObject(forKey: Keys.pendingTest)
            self.linkResults[link] = .failed
        }
    }

    func record(_ result: LinkResult, for link: String) {
        linkResults[link] = result
        linkAwaitingVerdict = nil
    }

    func clearLinkResults() {
        linkResults = [:]
    }

    /// Plain-text summary of the link tests, for pasting into a chat or note.
    func linkTestReport() -> String {
        let device = UIDevice.current
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        let stamp = Date().formatted(date: .abbreviated, time: .shortened)

        var lines = [
            "Shutter Action link test results",
            "\(stamp) · \(device.systemName) \(device.systemVersion) · app \(version) (\(build))",
            "Camera Control: \(selectionTitle) [\(targetKind == .link ? "link" : "shortcut")]",
            "",
        ]
        var reported = Set<String>()
        for preset in LinkPresets.all {
            lines.append("\(preset.title) (\(preset.confidence.rawValue))")
            for link in preset.candidates {
                reported.insert(link)
                lines.append("  \(link) | \(appInstalled(for: link) ? "app found" : "no app") | \(linkResults[link]?.title ?? "not tried")")
            }
        }
        let others = linkResults.keys.filter { !reported.contains($0) }.sorted()
        if !others.isEmpty {
            lines.append("Other links")
            for link in others {
                lines.append("  \(link) | \(appInstalled(for: link) ? "app found" : "no app") | \(linkResults[link]!.title)")
            }
        }
        return lines.joined(separator: "\n")
    }

    // MARK: Selection

    /// What the setup screen shows under "Camera Control runs".
    var selectionTitle: String {
        switch targetKind {
        case .shortcut:
            return selectedShortcut.isEmpty ? "Nothing yet" : selectedShortcut
        case .link:
            if selectedLinkID == Self.customLinkID { return customLink.isEmpty ? "Nothing yet" : customLink }
            return LinkPresets.preset(id: selectedLinkID)?.title ?? "Nothing yet"
        }
    }

    var hasSelection: Bool { selectionTitle != "Nothing yet" }

    func selectShortcut(_ name: String) {
        selectedShortcut = name
        targetKind = .shortcut
        statusMessage = nil
    }

    func selectPreset(_ preset: LinkPreset) {
        selectedLinkID = preset.id
        targetKind = .link
        statusMessage = nil
    }

    func useCustomLink(_ raw: String) {
        let link = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !link.isEmpty else { return }
        guard let url = URL(string: link), url.scheme != nil else {
            statusMessage = "That doesn't look like a link. It should start with something like drafts:// or https://."
            return
        }
        customLink = link
        selectedLinkID = Self.customLinkID
        targetKind = .link
        statusMessage = nil
    }

    private var currentLinkCandidates: (label: String, urls: [URL]) {
        if selectedLinkID == Self.customLinkID {
            return (customLink, [URL(string: customLink)].compactMap { $0 })
        }
        guard let preset = LinkPresets.preset(id: selectedLinkID) else { return ("", []) }
        return (preset.title, preset.candidates.compactMap { URL(string: $0) })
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
            refreshCameraAccess()
            guard !handledLaunch else { return }
            handledLaunch = true
            // Coming back from a link test: ask how it went, don't run anything.
            if let tested = UserDefaults.standard.string(forKey: Keys.pendingTest) {
                UserDefaults.standard.removeObject(forKey: Keys.pendingTest)
                linkAwaitingVerdict = tested
                showSetup = true
                showLinkTester = true
                return
            }
            switch launchIntent {
            case .setup: showSetup = true
            case .run: requestRun()
            case .open:
                if onboardingComplete && autoRunOnOpen { requestRun() } else { showSetup = true }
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
            statusMessage = "Couldn't run “\(Self.syncShortcutName)”. Add it first with the Get link under One-time setup below."
            showSetup = true
        default:
            break
        }
    }

    // MARK: Actions

    func requestRun() {
        if targetKind == .link {
            runLink()
            return
        }
        let name = selectedShortcut.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else {
            statusMessage = "Pick a shortcut or an app link for Camera Control to run."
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

    /// Opens the chosen link directly in its app, with no stop in Shortcuts.
    /// Tries each candidate link in order until an installed app accepts one.
    private func runLink() {
        let (label, urls) = currentLinkCandidates
        guard !urls.isEmpty else {
            statusMessage = "Pick a shortcut or an app link for Camera Control to run."
            showSetup = true
            return
        }
        guard Date().timeIntervalSince(lastRun) > 2 else { return }
        lastRun = Date()
        openFirst(urls[...], label: label)
    }

    private func openFirst(_ remaining: ArraySlice<URL>, label: String) {
        guard let url = remaining.first else {
            statusMessage = "Couldn't open \(label). The app may not be installed, or it doesn't accept this link. Try a shortcut instead."
            showSetup = true
            return
        }
        UIApplication.shared.open(url) { [weak self] success in
            if !success { self?.openFirst(remaining.dropFirst(), label: label) }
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
        selectShortcut(name)
    }
}
