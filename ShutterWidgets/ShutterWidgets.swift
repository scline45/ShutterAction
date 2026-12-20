import AppIntents
import SwiftUI
import WidgetKit

@main
struct ShutterWidgets: WidgetBundle {
    var body: some Widget {
        ShutterControl()
    }
}

/// Control Center / Lock Screen control. Apps need one of these (tied to a
/// CameraCaptureIntent) to be offered as a Camera Control app.
struct ShutterControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.scottcline.ShutterAction.control") {
            ControlWidgetButton(action: ShutterCaptureIntent()) {
                Label("Shutter Action", systemImage: "camera.aperture")
            }
        }
        .displayName("Shutter Action")
        .description("Run your Shutter Action shortcut.")
    }
}
