import Foundation

/// A ready-made "open this app straight to this screen" option.
///
/// `candidates` are tried in order; the first one iOS can hand to an installed
/// app wins. iOS only reports whether *some* app took the link, not whether it
/// understood the path.
struct LinkPreset: Identifiable, Hashable {
    enum Confidence: String {
        case tested = "Tested"
        case documented = "Documented"
        case guess = "Best guess"
    }

    let id: String
    let app: String
    let label: String
    let candidates: [String]
    let confidence: Confidence
    let note: String

    var title: String { "\(app): \(label)" }
}

enum LinkPresets {
    /// Only links confirmed on a real iPhone (Dec 2026).
    ///
    /// Tried and dropped: claude://voice and claude://claude.ai/new?voice=true
    /// ("link not found"), chatgpt://voice and chatgpt://chatgpt.com/?voice=true
    /// (open ChatGPT's home screen only), and every whispermemos / whisper-memos /
    /// whispermemo / claude-duet / duet / claudeduet scheme (no app accepts them).
    /// Those apps' voice and recording modes are Shortcuts actions; see `shortcutOnly`.
    static let all: [LinkPreset] = [
        LinkPreset(id: "claude.open", app: "Claude", label: "Open",
                   candidates: ["claude://"],
                   confidence: .tested,
                   note: "Opens the Claude app."),
        LinkPreset(id: "claude.code.new", app: "Claude", label: "New Code session",
                   candidates: ["claude://code/new"],
                   confidence: .tested,
                   note: "Opens a new Claude Code session. Needs Claude Code on your account."),
        LinkPreset(id: "chatgpt.open", app: "ChatGPT", label: "Open",
                   candidates: ["chatgpt://"],
                   confidence: .tested,
                   note: "Opens the ChatGPT app."),
        LinkPreset(id: "drafts.open", app: "Drafts", label: "New draft",
                   candidates: ["drafts://x-callback-url/create?text=&allowEmpty=true", "drafts://"],
                   confidence: .tested,
                   note: "Opens Drafts on a new, empty draft."),
        LinkPreset(id: "drafts.dictate", app: "Drafts", label: "Dictate",
                   candidates: ["drafts://x-callback-url/dictate"],
                   confidence: .tested,
                   note: "Opens Drafts' dictation screen; the text is saved as a new draft."),
    ]

    /// Modes with no working link: use a shortcut built from the app's own action.
    static let shortcutOnly: [(mode: String, action: String)] = [
        ("ChatGPT voice mode", "ChatGPT › Voice Mode (or Start voice conversation)"),
        ("Whisper Memos recording", "Whisper Memos › Start recording"),
        ("Claude voice mode", "Claude › its voice action, if it offers one"),
        ("Duet voice mode", "Duet › its voice action, if it offers one"),
    ]

    static func preset(id: String) -> LinkPreset? { all.first { $0.id == id } }
}
