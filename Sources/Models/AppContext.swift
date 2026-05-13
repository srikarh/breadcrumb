import Foundation

struct AppContext: Sendable, Equatable {
    let appName: String
    let bundleIdentifier: String?
    let windowTitle: String
    let gitBranch: String?
    let gitRepo: String?
    let timestamp: Date

    init(
        appName: String,
        bundleIdentifier: String? = nil,
        windowTitle: String = "",
        gitBranch: String? = nil,
        gitRepo: String? = nil
    ) {
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
        self.windowTitle = windowTitle
        self.gitBranch = gitBranch
        self.gitRepo = gitRepo
        self.timestamp = Date()
    }

    static let empty = AppContext(appName: "Unknown", windowTitle: "")

    var contextString: String {
        var parts: [String] = []
        parts.append("App: \(appName)")
        if !windowTitle.isEmpty {
            parts.append("Window: \(windowTitle)")
        }
        if let branch = gitBranch {
            parts.append("Git Branch: \(branch)")
        }
        if let repo = gitRepo {
            parts.append("Repository: \(repo)")
        }
        return parts.joined(separator: "\n")
    }
}
