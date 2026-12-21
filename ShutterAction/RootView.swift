import SwiftUI
import UIKit

struct RootView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Group {
            if model.showSetup {
                SetupView()
            } else {
                // Shown for a split second while handing off to Shortcuts.
                ZStack {
                    Color.black.ignoresSafeArea()
                    Image("Logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 120, height: 120)
                        .clipShape(RoundedRectangle(cornerRadius: 27, style: .continuous))
                }
            }
        }
    }
}

struct SetupView: View {
    @EnvironmentObject private var model: AppModel
    @State private var newName = ""
    @State private var linkText = ""

    var body: some View {
        NavigationStack {
            List {
                if model.onboardingComplete {
                    mainScreen
                } else {
                    GettingStartedView()
                }
            }
            .navigationTitle(model.onboardingComplete ? "Shutter Action" : "Get Started")
            .navigationDestination(isPresented: $model.showLinkTester) {
                LinkTesterView()
            }
        }
    }

    // MARK: Everyday screen (after setup)

    @ViewBuilder
    private var mainScreen: some View {
        Section {
            HStack(spacing: 14) {
                Image("Logo")
                    .resizable()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Camera Control runs")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(model.selectionTitle)
                        .font(.headline)
                    if model.hasSelection {
                        Text(model.targetKind == .link ? "Opens the app directly" : "Runs through Shortcuts")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 4)

            if model.hasSelection {
                Button {
                    model.testFromSetup()
                } label: {
                    Label("Test it now", systemImage: "play.fill")
                }
            }
        }

        if model.cameraAccess != .authorized {
            CameraAccessCard()
        }

        if let message = model.statusMessage {
            Section {
                Text(message).font(.callout)
            }
        }

        Section("Run a shortcut") {
            ShortcutChoiceRows()
            HStack {
                TextField("Or type an exact shortcut name", text: $newName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit(add)
                Button("Add", action: add).disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }

        Section {
            ForEach(LinkPresets.all) { preset in
                Button {
                    model.selectPreset(preset)
                } label: {
                    PresetRow(
                        preset: preset,
                        isSelected: model.targetKind == .link && model.selectedLinkID == preset.id
                    )
                }
            }
            HStack {
                TextField("Custom link, e.g. drafts://dictate", text: $linkText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .onSubmit(useLink)
                Button("Use", action: useLink)
                    .disabled(linkText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if model.targetKind == .link && model.selectedLinkID == AppModel.customLinkID {
                Label(model.customLink, systemImage: "checkmark")
                    .font(.caption)
                    .foregroundStyle(.tint)
            }
        } header: {
            Text("Or open an app directly")
        } footer: {
            ShortcutOnlyFooter()
        }

        Section {
            Toggle(isOn: $model.autoRunOnOpen) {
                Label("Run when I open the app", systemImage: "bolt.fill")
            }
            Button {
                model.showLinkTester = true
            } label: {
                Label("Test the links", systemImage: "testtube.2")
            }
            Button {
                model.restartOnboarding()
            } label: {
                Label("Walk through setup again", systemImage: "list.number")
            }
        } header: {
            Text("Options")
        } footer: {
            Text(model.autoRunOnOpen
                 ? "Tapping the app icon runs your choice right away. Turn this off while testing. To get back here anytime, long-press the app icon and tap Choose Shortcut."
                 : "Testing mode: tapping the app icon opens this screen. Camera Control presses still run your choice.")
        }
    }

    private func useLink() {
        model.useCustomLink(linkText)
        if model.targetKind == .link && model.selectedLinkID == AppModel.customLinkID { linkText = "" }
    }

    private func add() {
        model.addShortcut(named: newName)
        newName = ""
    }
}

// MARK: - First-run checklist

/// Walks a new user through setup in the order that works:
/// camera access → choose what to run → test it → point Camera Control at the app.
struct GettingStartedView: View {
    @EnvironmentObject private var model: AppModel

    private var cameraDone: Bool { model.cameraAccess == .authorized }
    private var choiceDone: Bool { model.hasSelection }
    private var testDone: Bool { model.didTestOnce }
    private var buttonDone: Bool { model.confirmedCameraControl }
    private var allDone: Bool { cameraDone && choiceDone && testDone && buttonDone }

    /// The first step not yet done; earlier steps show a check, later ones are dimmed.
    private var current: Int {
        if !cameraDone { return 1 }
        if !choiceDone { return 2 }
        if !testDone { return 3 }
        if !buttonDone { return 4 }
        return 5
    }

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text("Turn the Camera Control button into a one-press launcher for any shortcut or app.")
                    .font(.callout)
                ProgressView(value: Double(min(current, 5) - 1), total: 4)
                Text(allDone ? "All set" : "Step \(current) of 4")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }

        if let message = model.statusMessage {
            Section {
                Text(message).font(.callout)
            }
        }

        // 1. Camera access
        StepSection(number: 1, title: "Allow camera access", done: cameraDone, current: current) {
            Text("iOS only lets you pick apps with camera access for Camera Control. Shutter Action never uses the camera.")
            if !cameraDone {
                Button(model.cameraAccess == .notDetermined ? "Allow Camera Access" : "Open Settings to Allow") {
                    model.requestCameraAccess()
                }
                .buttonStyle(.borderedProminent)
            }
        }

        // 2. What to run
        StepSection(number: 2, title: "Choose what the button does", done: choiceDone, current: current) {
            if choiceDone {
                Label(model.selectionTitle, systemImage: "checkmark")
                    .foregroundStyle(.tint)
            }
            Text("Run a shortcut").font(.subheadline.bold())
            ShortcutChoiceRows()
            Text("Or open an app directly").font(.subheadline.bold())
            NavigationLink {
                LinkPresetPickerView()
            } label: {
                Label("Pick an app link (Drafts, ChatGPT, Claude…)", systemImage: "arrow.up.forward.app")
            }
        }

        // 3. Test
        StepSection(number: 3, title: "Test it", done: testDone, current: current) {
            Text("Shutter Action will hand off to your choice. Come back here afterwards to finish setup.")
            if choiceDone {
                Button {
                    model.testFromSetup()
                } label: {
                    Label("Test it now", systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent)
            }
        }

        // 4. Camera Control setting
        StepSection(number: 4, title: "Set Camera Control to Shutter Action", done: buttonDone, current: current) {
            Text("Open the Settings app, go back to the main list, then Camera › Camera Control, and choose Shutter Action.")
            if !buttonDone {
                HStack {
                    Button("Open Settings") { model.openAppSettings() }
                        .buttonStyle(.bordered)
                    Button("I’ve done this") { model.confirmedCameraControl = true }
                        .buttonStyle(.borderedProminent)
                        .disabled(!cameraDone)
                }
            }
        }

        Section {
            Button {
                model.finishOnboarding()
            } label: {
                Label("Finish setup", systemImage: "checkmark.seal.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!allDone)
        } footer: {
            Text(allDone
                 ? "From now on, pressing Camera Control runs your choice. Long-press the app icon and tap Choose Shortcut to change it."
                 : "Finish the steps above to turn on the button. You can also skip and set things up later.")
        }

        if !allDone {
            Section {
                Button("Skip for now") { model.finishOnboarding() }
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// One numbered step: done (check), current (highlighted), or upcoming (dimmed).
struct StepSection<Content: View>: View {
    let number: Int
    let title: String
    let done: Bool
    let current: Int
    @ViewBuilder let content: Content

    private var isCurrent: Bool { number == current }
    private var isUpcoming: Bool { number > current }

    var body: some View {
        Section {
            HStack(spacing: 10) {
                Image(systemName: done ? "checkmark.circle.fill" : "\(number).circle\(isCurrent ? ".fill" : "")")
                    .font(.title2)
                    .foregroundStyle(done ? Color.green : (isCurrent ? Color.accentColor : Color.secondary))
                Text(title)
                    .font(.headline)
                    .foregroundStyle(isUpcoming ? .secondary : .primary)
            }
            .padding(.vertical, 2)

            // Each piece of content is its own row, so taps on one button don't fire the others.
            if !done || isCurrent {
                Group { content }
                    .font(.callout)
                    .opacity(isUpcoming ? 0.5 : 1)
            }
        }
    }
}

/// Sync + pick rows, shared by the checklist and the everyday screen.
struct ShortcutChoiceRows: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if model.knownShortcuts.isEmpty {
            Link(destination: AppModel.syncShortcutShareURL) {
                Label("Get the “\(AppModel.syncShortcutName)” shortcut", systemImage: "square.and.arrow.down")
            }
            Text("Tap Add Shortcut and keep its name as is, then come back and tap Sync. It lets Shutter Action see your shortcuts.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        Button {
            model.syncShortcutList()
        } label: {
            Label(model.knownShortcuts.isEmpty ? "Sync my shortcuts" : "Sync again", systemImage: "arrow.triangle.2.circlepath")
        }
        if !model.knownShortcuts.isEmpty {
            NavigationLink {
                ShortcutPickerView()
            } label: {
                HStack {
                    Label("Choose from \(model.knownShortcuts.count) shortcuts", systemImage: "magnifyingglass")
                    Spacer()
                    if model.targetKind == .shortcut && !model.selectedShortcut.isEmpty {
                        Text(model.selectedShortcut)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
    }
}

/// Camera access prompt for the everyday screen.
struct CameraAccessCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Label("Allow camera access", systemImage: "camera.fill")
                    .font(.headline)
                Text("iOS greys out Shutter Action in Camera Control settings until it has camera access. The app never uses the camera.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button(model.cameraAccess == .notDetermined ? "Allow Camera Access" : "Open Settings to Allow") {
                    model.requestCameraAccess()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.vertical, 4)
        }
    }
}

struct ShortcutOnlyFooter: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Skips the Shortcuts app. These links were tested on iPhone.")
            Text("No link exists for these. Make a one-action shortcut instead, then pick it above:")
            ForEach(LinkPresets.shortcutOnly, id: \.mode) { item in
                Text("• \(item.mode): \(item.action)")
            }
        }
    }
}

/// Full-screen list of app links, used from the first-run checklist.
struct LinkPresetPickerView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section {
                ForEach(LinkPresets.all) { preset in
                    Button {
                        model.selectPreset(preset)
                        dismiss()
                    } label: {
                        PresetRow(
                            preset: preset,
                            isSelected: model.targetKind == .link && model.selectedLinkID == preset.id
                        )
                    }
                }
            } footer: {
                ShortcutOnlyFooter()
            }
        }
        .navigationTitle("Open an App")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One "open this app directly" option, with its Documented / Best guess badge.
struct PresetRow: View {
    let preset: LinkPreset
    let isSelected: Bool

    private var badgeColor: Color { preset.confidence == .guess ? .orange : .green }

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(preset.title).foregroundStyle(.primary)
                    Text(preset.confidence.rawValue)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(badgeColor.opacity(0.2), in: Capsule())
                        .foregroundStyle(badgeColor)
                }
                Text(preset.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if isSelected {
                Image(systemName: "checkmark").foregroundStyle(.tint)
            }
        }
    }
}

/// Full-screen, searchable A–Z list of the synced shortcuts.
/// Tapping one makes it the Camera Control shortcut and goes back.
struct ShortcutPickerView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var matches: [String] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return model.knownShortcuts }
        return model.knownShortcuts.filter { $0.localizedCaseInsensitiveContains(trimmed) }
    }

    /// Shortcuts grouped by first letter; anything not starting with a letter goes under "#".
    private var sections: [(letter: String, names: [String])] {
        let grouped = Dictionary(grouping: matches) { name -> String in
            guard let first = name.first, first.isLetter else { return "#" }
            return String(first).uppercased()
        }
        let letters = grouped.keys.sorted { a, b in
            if a == "#" { return false }
            if b == "#" { return true }
            return a < b
        }
        return letters.map { letter in
            let names = (grouped[letter] ?? []).sorted { lhs, rhs in
                lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
            }
            return (letter: letter, names: names)
        }
    }

    private var isCurrent: (String) -> Bool {
        { model.targetKind == .shortcut && $0 == model.selectedShortcut }
    }

    var body: some View {
        List {
            if query.isEmpty, model.targetKind == .shortcut, !model.selectedShortcut.isEmpty {
                Section("Current") {
                    row(model.selectedShortcut)
                }
            }
            ForEach(sections, id: \.letter) { section in
                Section(section.letter) {
                    ForEach(section.names, id: \.self) { name in
                        row(name)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Choose a Shortcut")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search \(model.knownShortcuts.count) shortcuts"
        )
        .overlay {
            if matches.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
    }

    private func row(_ name: String) -> some View {
        Button {
            model.selectShortcut(name)
            dismiss()
        } label: {
            HStack {
                Text(name)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Spacer()
                if isCurrent(name) {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
    }
}

/// Try each app link one at a time and record what happened.
/// After a link opens another app, coming back to Shutter Action asks how it went.
struct LinkTesterView: View {
    @EnvironmentObject private var model: AppModel
    @State private var installed: [String: Bool] = [:]
    @State private var copied = false

    private var askingVerdict: Binding<Bool> {
        Binding(
            get: { model.linkAwaitingVerdict != nil },
            set: { if !$0 { model.linkAwaitingVerdict = nil } }
        )
    }

    var body: some View {
        List {
            Section {
                Text("Tap Try to open a link. Then come back to Shutter Action (swipe up and tap it, or use the app switcher) and say what happened. Nothing runs when you return from a test.")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                Button {
                    UIPasteboard.general.string = model.linkTestReport()
                    copied = true
                } label: {
                    Label(copied ? "Copied — paste it into your chat" : "Copy results",
                          systemImage: copied ? "checkmark" : "doc.on.doc")
                }

                ShareLink(item: model.linkTestReport()) {
                    Label("Share results", systemImage: "square.and.arrow.up")
                }
            }

            ForEach(LinkPresets.all) { preset in
                Section {
                    ForEach(preset.candidates, id: \.self) { link in
                        LinkTestRow(link: link, appFound: installed[link] ?? false)
                    }
                } header: {
                    Text(preset.title)
                } footer: {
                    Text(preset.confidence.rawValue)
                }
            }

            if !model.linkResults.isEmpty {
                Section {
                    Button("Clear results", role: .destructive) {
                        model.clearLinkResults()
                    }
                }
            }
        }
        .navigationTitle("Test Links")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: refreshInstalled)
        .onChange(of: model.linkResults) { copied = false }
        .confirmationDialog(
            "How did it go?",
            isPresented: askingVerdict,
            titleVisibility: .visible,
            presenting: model.linkAwaitingVerdict
        ) { link in
            ForEach(AppModel.LinkResult.allCases, id: \.self) { result in
                Button(result.title) { model.record(result, for: link) }
            }
            Button("Skip", role: .cancel) { model.linkAwaitingVerdict = nil }
        } message: { link in
            Text(link)
        }
    }

    private func refreshInstalled() {
        var found: [String: Bool] = [:]
        for preset in LinkPresets.all {
            for link in preset.candidates {
                found[link] = model.appInstalled(for: link)
            }
        }
        installed = found
    }
}

struct LinkTestRow: View {
    @EnvironmentObject private var model: AppModel
    let link: String
    let appFound: Bool

    private var isInUse: Bool {
        model.targetKind == .link
            && model.selectedLinkID == AppModel.customLinkID
            && model.customLink == link
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(link)
                .font(.caption.monospaced())
                .textSelection(.enabled)

            HStack(spacing: 8) {
                Label(appFound ? "App found" : "No app found",
                      systemImage: appFound ? "app.badge.checkmark" : "app.dashed")
                    .font(.caption)
                    .foregroundStyle(appFound ? Color.green : Color.secondary)

                if let result = model.linkResults[link] {
                    Label(result.title, systemImage: result.symbol)
                        .font(.caption)
                        .foregroundStyle(color(for: result))
                }

                Spacer()

                Button("Try") { model.testLink(link) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                Button(isInUse ? "In use" : "Use") { model.useCustomLink(link) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(isInUse)
            }
        }
        .padding(.vertical, 2)
    }

    private func color(for result: AppModel.LinkResult) -> Color {
        switch result {
        case .rightScreen: return .green
        case .appOnly: return .orange
        case .failed: return .red
        }
    }
}
