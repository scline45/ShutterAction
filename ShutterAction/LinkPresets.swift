import Foundation

/// A ready-made "open this app straight to this screen" option.
///
/// `candidates` are tried in order; the first one iOS can hand to an installed
/// app wins. iOS only reports whether *some* app took the link, not whether it
/// understood the path, so a guessed path may still just open the app's home screen.
struct LinkPreset: Identifiable, Hashable {
    enum Confidence: String { case documented = "Documented", guess = "Best guess" }

    let id: String
    let app: String
    let label: String
    let candidates: [String]
    let confidence: Confidence
    let note: String

    var title: String { "\(app): \(label)" }
}

enum LinkPresets {
    static let all: [LinkPreset] = [
        // Claude — claude:// is documented (support.claude.com/en/articles/14898120).
        // The documented routes are Code routes; there is no documented voice route.
        LinkPreset(id: "claude.open", app: "Claude", label: "Open",
                   candidates: ["claude://"],
                   confidence: .documented,
                   note: "Opens the Claude app."),
        LinkPreset(id: "claude.code.new", app: "Claude", label: "New Code session",
                   candidates: ["claude://code/new"],
                   confidence: .documented,
                   note: "Opens a new Claude Code session. Needs Claude Code on your account."),
        LinkPreset(id: "claude.voice", app: "Claude", label: "Voice mode",
                   candidates: ["claude://voice", "claude://claude.ai/new?voice=true"],
                   confidence: .guess,
                   note: "No published voice link. If this only opens the app, use a shortcut with Claude's voice action instead."),

        // ChatGPT — chatgpt:// is the app's scheme. OpenAI only exposes voice mode
        // as a Shortcuts action ("Voice Mode" / "Start voice conversation").
        LinkPreset(id: "chatgpt.open", app: "ChatGPT", label: "Open",
                   candidates: ["chatgpt://"],
                   confidence: .documented,
                   note: "Opens the ChatGPT app."),
        LinkPreset(id: "chatgpt.voice", app: "ChatGPT", label: "Voice mode",
                   candidates: ["chatgpt://voice", "chatgpt://chatgpt.com/?voice=true"],
                   confidence: .guess,
                   note: "OpenAI only publishes voice mode as a Shortcuts action. If this only opens the app, pick a shortcut that uses ChatGPT's Voice Mode action."),

        // Whisper Memos — no published URL scheme; recording is offered through
        // its Shortcuts action, widgets, Control Center and the icon quick action.
        LinkPreset(id: "whispermemos.open", app: "Whisper Memos", label: "Open",
                   candidates: ["whispermemos://", "whisper-memos://", "whispermemo://"],
                   confidence: .guess,
                   note: "No published link scheme."),
        LinkPreset(id: "whispermemos.record", app: "Whisper Memos", label: "Start recording",
                   candidates: ["whispermemos://record", "whispermemos://start-recording", "whisper-memos://record"],
                   confidence: .guess,
                   note: "Whisper Memos documents recording only through its Start Recording Shortcuts action. Use that via a shortcut if this doesn't record."),

        // Drafts — fully documented (docs.getdrafts.com/docs/automation/urlschemes).
        LinkPreset(id: "drafts.open", app: "Drafts", label: "New draft",
                   candidates: ["drafts://x-callback-url/create?text=&allowEmpty=true", "drafts://"],
                   confidence: .documented,
                   note: "Opens Drafts on a new, empty draft."),
        LinkPreset(id: "drafts.dictate", app: "Drafts", label: "Dictate",
                   candidates: ["drafts://x-callback-url/dictate"],
                   confidence: .documented,
                   note: "Opens Drafts' dictation screen; the text is saved as a new draft."),

        // Claude Duet — nothing published. These follow the usual naming patterns.
        LinkPreset(id: "duet.open", app: "Duet", label: "Open",
                   candidates: ["claude-duet://", "duet://", "claudeduet://"],
                   confidence: .guess,
                   note: "No published link scheme; tries the likely names."),
        LinkPreset(id: "duet.voice", app: "Duet", label: "Voice mode",
                   candidates: ["claude-duet://voice", "duet://voice", "claudeduet://voice"],
                   confidence: .guess,
                   note: "No published voice link. If this only opens Duet, use a shortcut with Duet's voice action."),
    ]

    static func preset(id: String) -> LinkPreset? { all.first { $0.id == id } }
}
