import Foundation
import SwiftData

@Model
final class ContextSnapshot {
    var id: UUID
    var timestamp: Date
    var appName: String
    var windowTitle: String
    var gitBranch: String?
    var gitRepo: String?
    var analysis: String
    @Attribute(.externalStorage) var screenshotData: Data?

    init(
        appName: String,
        windowTitle: String,
        gitBranch: String? = nil,
        gitRepo: String? = nil,
        analysis: String,
        screenshotData: Data? = nil
    ) {
        self.id = UUID()
        self.timestamp = Date()
        self.appName = appName
        self.windowTitle = windowTitle
        self.gitBranch = gitBranch
        self.gitRepo = gitRepo
        self.analysis = analysis
        self.screenshotData = screenshotData
    }

    // MARK: - Parsed fields (analysis is stored as "FOCUS/FILE/DETAIL" structured text)

    var focus: String {
        parsedField("FOCUS") ?? analysis
    }

    var primaryFile: String? {
        guard let f = parsedField("FILE"), f != "none", !f.isEmpty else { return nil }
        return f
    }

    var detail: String? {
        parsedField("DETAIL")
    }

    /// Groups snapshots by work stream — app + branch (or app alone if no branch).
    var streamKey: String {
        if let branch = gitBranch, !branch.isEmpty {
            return "\(appName):\(branch)"
        }
        return appName
    }

    private func parsedField(_ key: String) -> String? {
        for line in analysis.split(separator: "\n", omittingEmptySubsequences: true) {
            let s = String(line)
            if s.hasPrefix("\(key):") {
                let value = String(s.dropFirst("\(key):".count)).trimmingCharacters(in: .whitespaces)
                return value.isEmpty ? nil : value
            }
        }
        return nil
    }
}
