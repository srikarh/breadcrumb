import Foundation
import AppKit

struct GitInfo {
    let branch: String
    let repoName: String
    let repoPath: String
    let isDirty: Bool
}

final class GitObserver {

    private var cachedInfo: GitInfo?
    private var lastCheckedPath: String?
    private var lastCheckTime: Date?
    private let cacheDuration: TimeInterval = 5.0

    func getCurrentGitInfo() -> GitInfo? {
        // Try to detect current working directory from various sources
        if let path = detectCurrentPath() {
            return getGitInfo(for: path)
        }
        return cachedInfo
    }

    func getGitInfo(for path: String) -> GitInfo? {
        // Use cache if valid
        if let cached = cachedInfo,
           let lastPath = lastCheckedPath,
           let lastTime = lastCheckTime,
           lastPath == path,
           Date().timeIntervalSince(lastTime) < cacheDuration {
            return cached
        }

        // Find git root
        guard let gitRoot = findGitRoot(from: path) else {
            return nil
        }

        // Get branch name
        guard let branch = getCurrentBranch(in: gitRoot) else {
            return nil
        }

        // Get repo name (folder name)
        let repoName = URL(fileURLWithPath: gitRoot).lastPathComponent

        let info = GitInfo(
            branch: branch,
            repoName: repoName,
            repoPath: gitRoot,
            isDirty: false
        )

        // Update cache
        cachedInfo = info
        lastCheckedPath = path
        lastCheckTime = Date()

        return info
    }

    private func detectCurrentPath() -> String? {
        FileManager.default.homeDirectoryForCurrentUser.path
    }

    private func findGitRoot(from path: String) -> String? {
        var currentPath = path
        let fileManager = FileManager.default

        while currentPath != "/" {
            let gitPath = (currentPath as NSString).appendingPathComponent(".git")
            var isDirectory: ObjCBool = false

            if fileManager.fileExists(atPath: gitPath, isDirectory: &isDirectory) {
                return currentPath
            }

            currentPath = (currentPath as NSString).deletingLastPathComponent
        }

        return nil
    }

    private func getCurrentBranch(in repoPath: String) -> String? {
        let headPath = (repoPath as NSString).appendingPathComponent(".git/HEAD")

        guard let content = try? String(contentsOfFile: headPath, encoding: .utf8) else {
            return nil
        }

        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.hasPrefix("ref: refs/heads/") {
            return String(trimmed.dropFirst("ref: refs/heads/".count))
        }

        // Detached HEAD - return short SHA
        if trimmed.count >= 7 {
            return String(trimmed.prefix(7))
        }

        return nil
    }


}
