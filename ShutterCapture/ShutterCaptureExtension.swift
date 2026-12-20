import Foundation
import LockedCameraCapture
import SwiftUI

/// Runs when Camera Control is pressed while the phone is locked.
/// Shortcuts can't run from the Lock Screen, so this asks for Touch ID
/// and then opens the main app, which runs the chosen shortcut.
@main
struct ShutterCaptureExtension: LockedCameraCaptureExtension {
    var body: some LockedCameraCaptureExtensionScene {
        LockedCameraCaptureUIScene { session in
            ShutterCaptureView(session: session)
        }
    }
}

struct ShutterCaptureView: View {
    let session: LockedCameraCaptureSession
    @State private var failed = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "camera.aperture")
                    .font(.system(size: 64, weight: .semibold))
                    .foregroundStyle(.orange)
                Text("Unlock to run your shortcut")
                    .font(.headline)
                    .foregroundStyle(.white)
                Button(failed ? "Try again" : "Unlock") { openApp() }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
            }
        }
        .task { openApp() }
    }

    private func openApp() {
        Task {
            do {
                let activity = NSUserActivity(activityType: NSUserActivityTypeLockedCameraCapture)
                try await session.openApplication(for: activity)
            } catch {
                failed = true
            }
        }
    }
}
