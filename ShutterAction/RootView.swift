import SwiftUI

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
    @State private var search = ""
    @State private var newName = ""

    private var filtered: [String] {
        guard !search.isEmpty else { return model.knownShortcuts }
        return model.knownShortcuts.filter { $0.localizedCaseInsensitiveContains(search) }
    }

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
                            Text(model.selectedShortcut.isEmpty ? "Nothing yet" : model.selectedShortcut)
                                .font(.headline)
                        }
                    }
                    .padding(.vertical, 4)

                    if !model.selectedShortcut.isEmpty {
                        Button {
                            model.requestRun()
                        } label: {
                            Label("Test it now", systemImage: "play.fill")
                        }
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

                    ForEach(filtered, id: \.self) { name in
                        Button {
                            model.selectedShortcut = name
                        } label: {
                            HStack {
                                Text(name).foregroundStyle(.primary)
                                Spacer()
                                if name == model.selectedShortcut {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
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
                        Text("Settings › Camera › Camera Control › choose Shutter Action.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("2. (Optional) Make the sync shortcut").font(.subheadline.bold())
                        Text("In Shortcuts, create a shortcut named “\(AppModel.syncShortcutName)” with three actions: Get My Shortcuts → Combine Text (New Lines) → Stop and Output. Then tap Sync above.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("3. Come back here anytime").font(.subheadline.bold())
                        Text("Long-press the Shutter Action icon and tap Choose Shortcut.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            .searchable(text: $search, prompt: "Search shortcuts")
            .navigationTitle("Shutter Action")
        }
    }

    private func add() {
        model.addShortcut(named: newName)
        newName = ""
    }
}
