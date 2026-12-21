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
                            model.requestRun()
                        } label: {
                            Label("Test it now", systemImage: "play.fill")
                        }
                    }
                }

                Section {
                    Toggle(isOn: $model.autoRunOnOpen) {
                        Label("Run when I open the app", systemImage: "bolt.fill")
                    }
                } footer: {
                    Text(model.autoRunOnOpen
                         ? "Tapping the app icon runs your choice right away. Turn this off while testing so the app stays put."
                         : "Testing mode: tapping the app icon opens this screen. Camera Control presses still run your choice.")
                }

                if model.cameraAccess != .authorized {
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

                if let message = model.statusMessage {
                    Section {
                        Text(message).font(.callout)
                    }
                }

                Section("Your shortcuts") {
                    Button {
                        model.syncShortcutList()
                    } label: {
                        Label("Sync list from Shortcuts", systemImage: "arrow.triangle.2.circlepath")
                    }

                    if model.knownShortcuts.isEmpty {
                        Text("No shortcuts yet. Sync the list, or add one by name below.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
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

                    Button {
                        model.showLinkTester = true
                    } label: {
                        Label("Test the links", systemImage: "testtube.2")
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
                    Text("Open an app directly")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Skips the Shortcuts app. These links were tested on iPhone.")
                        Text("No link exists for these — make a one-action shortcut instead, then pick it above:")
                        ForEach(LinkPresets.shortcutOnly, id: \.mode) { item in
                            Text("• \(item.mode): \(item.action)")
                        }
                    }
                }

                Section("Add by name") {
                    HStack {
                        TextField("Exact shortcut name", text: $newName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onSubmit(add)
                        Button("Add", action: add).disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }

                Section("One-time setup") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("1. Point Camera Control at this app").font(.subheadline.bold())
                        Text("Allow camera access first (iOS greys the app out without it), then Settings › Camera › Camera Control › choose Shutter Action.")
                            .font(.callout).foregroundStyle(.secondary)
                        if model.cameraAccess == .authorized {
                            Label("Camera access allowed", systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("2. Add the sync shortcut").font(.subheadline.bold())
                        Link(destination: AppModel.syncShortcutShareURL) {
                            Label("Get “\(AppModel.syncShortcutName)”", systemImage: "square.and.arrow.down")
                                .font(.callout.weight(.semibold))
                        }
                        Text("Tap Add Shortcut and keep its name exactly as it is, then tap Sync above. To build it yourself instead: Get My Shortcuts → Combine Text (New Lines) → Stop and Output.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("3. Come back here anytime").font(.subheadline.bold())
                        Text("Long-press the Shutter Action icon and tap Choose Shortcut.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Shutter Action")
            .navigationDestination(isPresented: $model.showLinkTester) {
                LinkTesterView()
            }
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
