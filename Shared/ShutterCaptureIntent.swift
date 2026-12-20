import AppIntents
import Foundation

/// Empty context passed between the capture extension and the app.
struct ShutterContext: Codable, Sendable {}

/// The intent Camera Control (and the Control Center control) runs.
/// In the main app it asks the app to fire the chosen shortcut.
struct ShutterCaptureIntent: CameraCaptureIntent {
    typealias AppContext = ShutterContext

    static let title: LocalizedStringResource = "Shutter Action"
    static let description = IntentDescription("Runs the shortcut you picked in Shutter Action.")

    @MainActor
    func perform() async throws -> some IntentResult {
        NotificationCenter.default.post(name: .shutterRunRequested, object: nil)
        return .result()
    }
}

extension Notification.Name {
    static let shutterRunRequested = Notification.Name("ShutterRunRequested")
}
