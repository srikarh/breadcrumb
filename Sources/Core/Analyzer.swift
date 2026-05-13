import Foundation
import CoreGraphics

actor Analyzer {

    private let systemPrompt = """
    You are shown a screenshot. The user message contains the exact window title and app context.

    The window title is ground truth — use it as the primary source for the file name and task.
    Only add visual details you can clearly read on screen. If you cannot read something clearly, do not guess it.

    Output exactly two lines:
    FOCUS: <what is being worked on — derived from the window title>
    DETAIL: <what is visible on screen that adds context beyond the window title>

    Plain text only. No markdown.
    """

    func analyze(
        screenshot: CGImage,
        context: AppContext,
        mlxService: MLXService
    ) async -> String {
        // Resize before passing to the model to limit memory use
        // Use native Retina resolution so the model can read fine text.
        // Qwen2.5-VL tiles large images into patches, so more pixels = better legibility.
        // Only downscale extreme outliers (e.g. 8K displays).
        guard let resized = screenshot.resized(maxDimension: 2560) else {
            return fallback(context: context)
        }

        let prompt = buildPrompt(context: context)

        do {
            let raw = try await mlxService.analyzeImage(
                image: resized,
                prompt: prompt,
                systemPrompt: systemPrompt
            )
            log(raw)
            return parseOrExtract(raw, context: context)
        } catch {
            return fallback(context: context)
        }
    }

    private func buildPrompt(context: AppContext) -> String {
        var parts: [String] = []
        parts.append("App: \(context.appName)")
        if !context.windowTitle.isEmpty {
            parts.append("Window title: \(context.windowTitle)")
            if let file = extractFileName(from: context.windowTitle) {
                parts.append("Open file: \(file)")
            }
        }
        if let repo = context.gitRepo { parts.append("Repo: \(repo)") }
        if let branch = context.gitBranch { parts.append("Branch: \(branch)") }
        return parts.joined(separator: "\n")
    }

    /// Parses FOCUS/DETAIL from the model response.
    /// FILE is derived from window title only — never from model output (prevents hallucination).
    private func parseOrExtract(_ raw: String, context: AppContext) -> String {
        let cleaned = stripMarkdown(raw)

        // Extract focus from model output
        let focus: String
        if let f = extractField("FOCUS", from: cleaned) {
            focus = cap(f, 70)
        } else {
            let sentences = cleaned
                .components(separatedBy: .init(charactersIn: ".!?\n"))
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { $0.count > 10 }
            focus = sentences.first.map { cap($0, 70) } ?? "Working in \(context.appName)"
        }

        // Extract detail from model output
        let detail: String
        if let d = extractField("DETAIL", from: cleaned) {
            detail = d
        } else {
            let sentences = cleaned
                .components(separatedBy: .init(charactersIn: ".!?\n"))
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { $0.count > 10 }
            detail = sentences.dropFirst().first ?? ""
        }

        // File comes ONLY from the actual window title — never the model
        let file = extractFileName(from: context.windowTitle) ?? "none"

        return "FOCUS: \(focus)\nFILE: \(file)\nDETAIL: \(detail)"
    }

    private func extractFileName(from text: String) -> String? {
        let pattern = #"\b[\w\-]+\.(swift|py|ts|tsx|js|jsx|go|rs|java|kt|rb|cs|cpp|h|json|yaml|yml|md|txt|sh)\b"#
        if let match = text.range(of: pattern, options: .regularExpression) {
            return String(text[match])
        }
        return nil
    }

    private func cap(_ s: String, _ max: Int) -> String {
        s.count > max ? String(s.prefix(max - 1)) + "…" : s
    }

    private func fallback(context: AppContext) -> String {
        "FOCUS: Working in \(context.appName)\nFILE: none\nDETAIL: Screenshot analysis unavailable."
    }

    // MARK: - Session synthesis

    func synthesizeSummary(
        analyses: [String],
        mlxService: MLXService
    ) async -> (summary: String, task: String, files: [String]) {
        let bullets = analyses.compactMap { analysis -> String? in
            guard let focus = extractField("FOCUS", from: analysis) else { return nil }
            let file = extractField("FILE", from: analysis).map { " [\($0)]" } ?? ""
            return "- \(focus)\(file)"
        }.prefix(12)

        guard !bullets.isEmpty else {
            return (summary: "Work session", task: "Work session", files: [])
        }

        let prompt = """
        A developer's recent activity (newest first):
        \(bullets.joined(separator: "\n"))

        Summarize concisely. Rules:
        - Plain text only, no markdown symbols
        - Write in second person imperative: "Fixing X", "Building Y", not "The user was..."
        - Be specific about what was actually happening

        TASK: <5 words max, what were you working on>
        SUMMARY: <2 sentences max, what you did and where you left off>
        FILES: <comma-separated filenames actually seen, or "none">
        """

        do {
            let response = try await mlxService.chat(prompt: prompt)
            return parseSessionResponse(stripMarkdown(response))
        } catch {
            let fallbackTask = bullets.first.map { String($0.dropFirst(2)) } ?? "Work session"
            return (summary: fallbackTask, task: fallbackTask, files: [])
        }
    }

    private func extractField(_ key: String, from text: String) -> String? {
        let prefix = "\(key):".lowercased()
        for line in text.split(separator: "\n") {
            let s = String(line)
            if s.lowercased().hasPrefix(prefix) {
                let val = String(s.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
                return val.isEmpty || val.lowercased() == "none" ? nil : val
            }
        }
        return nil
    }

    private func parseSessionResponse(_ response: String) -> (summary: String, task: String, files: [String]) {
        var summary = ""
        var task = ""
        var files: [String] = []

        for line in response.split(separator: "\n") {
            let s = String(line)
            if s.hasPrefix("SUMMARY:") {
                summary = String(s.dropFirst("SUMMARY:".count)).trimmingCharacters(in: .whitespaces)
            } else if s.hasPrefix("TASK:") {
                task = String(s.dropFirst("TASK:".count)).trimmingCharacters(in: .whitespaces)
            } else if s.hasPrefix("FILES:") {
                let raw = String(s.dropFirst("FILES:".count)).trimmingCharacters(in: .whitespaces)
                if raw != "none" {
                    files = raw.split(separator: ",")
                        .map { String($0).trimmingCharacters(in: .whitespaces) }
                        .filter { !$0.isEmpty && $0 != "none" }
                }
            }
        }

        return (
            summary: summary.isEmpty ? task : summary,
            task: task.isEmpty ? "Work session" : task,
            files: files
        )
    }

    private func log(_ raw: String) {
        let logURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("breadcrumb-debug.log")
        let entry = "[\(Date())] RAW:\n\(raw)\n---\n"
        if let data = entry.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: logURL.path) {
                if let handle = try? FileHandle(forWritingTo: logURL) {
                    handle.seekToEndOfFile()
                    handle.write(data)
                    try? handle.close()
                }
            } else {
                try? data.write(to: logURL)
            }
        }
    }

    private func stripMarkdown(_ text: String) -> String {
        var result = text
        result = result.replacingOccurrences(of: #"#{1,6}\s+"#, with: "", options: .regularExpression)
        result = result.replacingOccurrences(of: #"\*{1,3}([^*\n]+)\*{1,3}"#, with: "$1", options: .regularExpression)
        result = result.replacingOccurrences(of: #"\n\s*[-•]\s+"#, with: "\n", options: .regularExpression)
        result = result.replacingOccurrences(of: #"[Tt]he (user|developer) (is |was |appears to be )?"#, with: "", options: .regularExpression)
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
