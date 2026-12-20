import AppIntents
import Foundation

/// Opens Shutter Action straight to the shortcut picker (the setup screen),
/// instead of running the chosen shortcut. Shows up in the Shortcuts app,
/// Spotlight and Siri automatically once the app is installed.
///
/// It hands off through the app's own `shutteraction://setup` URL, because a
/// normal launch of this app runs the chosen shortcut right away.
struct OpenShortcutPickerIntent: AppIntent {
    static let title: LocalizedStringResource = "Choose Camera Control Shortcut"
    static let description = IntentDescription(
        "Opens Shutter Action to the list where you pick which shortcut Camera Control runs."
    )

    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(URL(string: "shutteraction://setup")!))
    }
}

/// Puts the action in the Shortcuts app's Shutter Action section, with Siri phrases.
struct ShutterActionShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenShortcutPickerIntent(),
            phrases: [
                "Choose a shortcut in \(.applicationName)",
                "Change my \(.applicationName) shortcut",
                "Open \(.applicationName) settings",
            ],
            shortTitle: "Choose Shortcut",
            systemImageName: "list.bullet"
        )
    }
}
