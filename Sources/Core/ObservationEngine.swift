import Foundation
import SwiftUI
import SwiftData
import Combine

@MainActor
final class ObservationEngine: ObservableObject {
    @Published var isRunning: Bool = true
    @Published var isAnalyzing: Bool = false
    @Published var currentContext: AppContext?
    @Published var lastAnalysis: String?
    @Published var observationCount: Int = 0

    /// Forwarded from MLXService so views only need to observe ObservationEngine
    @Published var modelState: MLXService.ModelState = .idle

    var modelContext: ModelContext?

    let mlxService = MLXService()

    private let screenCapture   = ScreenCapture()
    private let appObserver     = AppObserver()
    private let gitObserver     = GitObserver()
    private let analyzer        = Analyzer()

    private var captureTimer:   Timer?
    private var synthesisTimer: Timer?
    private var cancellables    = Set<AnyCancellable>()

    // Stream / session boundary tracking
    private var previousStreamKey:        String?
    private var lastCaptureTime:          Date?
    private var snapshotsInCurrentStream: [UUID] = []

    /// Inactivity gap that closes the current session (user was away)
    private let sessionGapMinutes: Double = 60

    /// Minimum snapshots before a stream is worth synthesizing into a session
    private let minSnapshotsForSynthesis: Int = 5

    @AppStorage("captureInterval")          private var captureInterval: Double = 30
    @AppStorage("sessionSynthesisInterval") private var sessionSynthesisInterval: Double = 7200
    @AppStorage("excludedApps")             private var excludedApps: String = ""

    private var excludedAppList: [String] {
        excludedApps.split(separator: "\n")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    init() {
        // Keep modelState in sync with the embedded MLXService
        mlxService.$modelState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in self?.modelState = state }
            .store(in: &cancellables)

        Task { await start() }
    }

    func start() async {
        // Request screen recording permission early, before the capture timer fires.
        // This caches the SCShareableContent so captures never hang on a mid-session
        // permission dialog.
        await screenCapture.warmUp()
        startCaptureTimer()
        startSynthesisTimer()
        updateCurrentContext()
    }

    func stop() {
        captureTimer?.invalidate();   captureTimer   = nil
        synthesisTimer?.invalidate(); synthesisTimer = nil
    }

    private func startCaptureTimer() {
        captureTimer?.invalidate()
        captureTimer = Timer.scheduledTimer(withTimeInterval: captureInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.captureNow() }
        }
    }

    private func startSynthesisTimer() {
        synthesisTimer?.invalidate()
        synthesisTimer = Timer.scheduledTimer(withTimeInterval: sessionSynthesisInterval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.synthesizeCurrentStream() }
        }
    }

    // MARK: - Capture

    func captureNow() async {
        guard isRunning else { return }

        updateCurrentContext()
        guard let context = currentContext else { return }
        guard !excludedAppList.contains(where: { context.appName.localizedCaseInsensitiveContains($0) }) else { return }

        let now       = Date()
        let key       = streamKey(for: context)

        let branchSwitch = previousStreamKey != nil && previousStreamKey != key
        let timeGap      = lastCaptureTime.map { now.timeIntervalSince($0) / 60 > sessionGapMinutes } ?? false

        if (branchSwitch || timeGap) && snapshotsInCurrentStream.count >= minSnapshotsForSynthesis {
            let finishedIDs = snapshotsInCurrentStream
            snapshotsInCurrentStream = []
            Task { await synthesizeStream(ids: finishedIDs) }
        }

        previousStreamKey = key
        lastCaptureTime   = now

        guard let screenshot = await screenCapture.captureMainDisplay() else { return }

        isAnalyzing = true
        let analysis = await analyzer.analyze(
            screenshot: screenshot,
            context: context,
            mlxService: mlxService
        )
        isAnalyzing = false

        withAnimation(.easeInOut(duration: 0.35)) { lastAnalysis = analysis }

        guard let modelContext else { return }

        let thumbData = await Task.detached(priority: .background) {
            screenshot.resized(maxDimension: 512)?.jpegData(compressionQuality: 0.6)
        }.value

        let snapshot = ContextSnapshot(
            appName: context.appName,
            windowTitle: context.windowTitle,
            gitBranch: context.gitBranch,
            gitRepo: context.gitRepo,
            analysis: analysis,
            screenshotData: thumbData
        )
        modelContext.insert(snapshot)
        try? modelContext.save()
        snapshotsInCurrentStream.append(snapshot.id)
        observationCount += 1
        print("[breadcrumb] \(snapshot.focus)")
    }

    private func updateCurrentContext() {
        let appInfo = appObserver.getCurrentApp()
        let gitInfo = gitObserver.getCurrentGitInfo()
        currentContext = AppContext(
            appName: appInfo.name,
            bundleIdentifier: appInfo.bundleId,
            windowTitle: appInfo.windowTitle,
            gitBranch: gitInfo?.branch,
            gitRepo: gitInfo?.repoName
        )
    }

    private func streamKey(for context: AppContext) -> String {
        if let branch = context.gitBranch, !branch.isEmpty {
            return "\(context.appName):\(branch)"
        }
        return context.appName
    }


    // MARK: - Data management

    func clearAllData() {
        guard let modelContext else { return }
        // Batch delete can silently fail with SwiftData — fetch and delete individually
        if let sessions = try? modelContext.fetch(FetchDescriptor<Session>()) {
            sessions.forEach { modelContext.delete($0) }
        }
        if let snapshots = try? modelContext.fetch(FetchDescriptor<ContextSnapshot>()) {
            snapshots.forEach { modelContext.delete($0) }
        }
        try? modelContext.save()
        snapshotsInCurrentStream = []
        observationCount = 0
        lastAnalysis = nil
    }

    // MARK: - Session synthesis

    func synthesizeCurrentStream() async {
        await synthesizeStream(ids: snapshotsInCurrentStream)
    }

    private func synthesizeStream(ids: [UUID]) async {
        guard let modelContext, !ids.isEmpty else { return }

        let descriptor = FetchDescriptor<ContextSnapshot>()
        guard let all = try? modelContext.fetch(descriptor) else { return }

        let streamSnapshots = all.filter { ids.contains($0.id) }
        guard streamSnapshots.count >= minSnapshotsForSynthesis else { return }

        let summaryService = SummaryService(mlxService: mlxService)
        guard let session = await summaryService.synthesizeSession(from: streamSnapshots) else { return }

        modelContext.insert(session)
        try? modelContext.save()

        print("[breadcrumb] Session: \(session.taskDescription)")
    }
}
