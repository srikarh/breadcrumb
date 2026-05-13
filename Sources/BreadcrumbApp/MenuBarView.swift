import SwiftUI
import SwiftData

struct MenuBarView: View {
    @EnvironmentObject var engine: ObservationEngine
    @Query(sort: \ContextSnapshot.timestamp, order: .reverse) private var snapshots: [ContextSnapshot]
    @Query(sort: \Session.startTime, order: .reverse) private var sessions: [Session]
    @State private var confirmingClear = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.5)
            scrollContent
            Divider().opacity(0.5)
            footer
        }
        .frame(width: 380)
        .background(.ultraThinMaterial)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "scope")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)

            Text("breadcrumb")
                .font(.system(size: 14, weight: .semibold))

            Spacer()

            statusBadge
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var statusBadge: some View {
        HStack(spacing: 5) {
            PulsingDot(
                color: badgeColor,
                animate: engine.isAnalyzing || !engine.modelState.isReady
            )
            Text(badgeLabel)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.quaternary, in: Capsule())
    }

    private var badgeColor: Color {
        switch engine.modelState {
        case .ready:
            return engine.isAnalyzing ? .blue : (engine.isRunning ? .green : .orange)
        case .failed:
            return .red
        default:
            return .yellow
        }
    }

    private var badgeLabel: String {
        switch engine.modelState {
        case .ready:
            return engine.isAnalyzing ? "Analyzing…" : (engine.isRunning ? "Tracking" : "Paused")
        case .downloading(let p):
            return "Downloading \(Int(p * 100))%"
        case .loading:
            return "Loading…"
        case .failed:
            return "Model error"
        case .idle:
            return "Starting…"
        }
    }

    // MARK: - Scroll content

    private var scrollContent: some View {
        Group {
            switch engine.modelState {
            case .idle, .downloading, .loading:
                modelLoadingView
                    .frame(maxHeight: 200)
            case .failed(let msg):
                modelFailedView(msg)
                    .frame(maxHeight: 200)
            case .ready:
                readyScrollContent
            }
        }
    }

    private var readyScrollContent: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                focusSection
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 6)

                if !sessions.isEmpty || snapshots.count >= 2 {
                    sessionsSection
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 14)
                }

                if snapshots.isEmpty {
                    emptyState
                        .padding(24)
                }
            }
        }
        .frame(maxHeight: 420)
    }

    // MARK: - Model loading view

    private var modelLoadingView: some View {
        VStack(spacing: 14) {
            Image(systemName: "cpu")
                .font(.system(size: 28))
                .foregroundStyle(.secondary)

            VStack(spacing: 4) {
                Text("Setting up breadcrumb")
                    .font(.system(size: 13, weight: .semibold))

                Text(modelLoadingSubtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let fraction = engine.modelState.progressFraction {
                VStack(spacing: 4) {
                    ProgressView(value: fraction)
                        .frame(width: 200)
                        .tint(.accentColor)
                    Text("\(Int(fraction * 100))%  ·  Qwen2.5-VL-3B  ·  ~1.8 GB")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            } else {
                ProgressView()
                    .scaleEffect(0.8)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(28)
    }

    private var modelLoadingSubtitle: String {
        switch engine.modelState {
        case .downloading: return "Downloading vision model from HuggingFace…\nThis only happens once."
        case .loading:     return "Loading weights into memory…"
        default:           return "Preparing model…"
        }
    }

    private func modelFailedView(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 26))
                .foregroundStyle(.orange)

            Text("Model failed to load")
                .font(.system(size: 13, weight: .semibold))

            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)

            Button("Retry") {
                Task { await engine.mlxService.loadModel() }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }

    // MARK: - Focus section (what you're doing NOW)

    private var focusSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("NOW", systemImage: "eye")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.tertiary)
                .textCase(.uppercase)
                .tracking(0.8)

            if let latest = snapshots.first {
                FocusCard(snapshot: latest, context: engine.currentContext)
            } else if let context = engine.currentContext {
                contextOnlyCard(context)
            }
        }
    }

    private func contextOnlyCard(_ context: AppContext) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 3)
                .fill(Color.accentColor)
                .frame(width: 3, height: 36)

            VStack(alignment: .leading, spacing: 3) {
                Text(context.appName)
                    .font(.system(size: 13, weight: .semibold))
                if !context.windowTitle.isEmpty {
                    Text(context.windowTitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Sessions section (work streams)

    private var sessionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("SESSIONS", systemImage: "clock")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .textCase(.uppercase)
                    .tracking(0.8)

                Spacer()

                if !sessions.isEmpty || snapshots.count >= 2 {
                    Button {
                        if confirmingClear {
                            withAnimation(.spring(duration: 0.2)) {
                                engine.clearAllData()
                                confirmingClear = false
                            }
                        } else {
                            withAnimation(.spring(duration: 0.2)) { confirmingClear = true }
                            // Auto-disarm after 3 seconds
                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                withAnimation(.spring(duration: 0.2)) { confirmingClear = false }
                            }
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "trash")
                                .font(.system(size: 10))
                            if confirmingClear {
                                Text("Confirm?")
                                    .font(.system(size: 10, weight: .medium))
                            }
                        }
                        .foregroundStyle(confirmingClear ? Color.red : Color.secondary.opacity(0.4))
                        .padding(.horizontal, confirmingClear ? 6 : 0)
                        .padding(.vertical, confirmingClear ? 2 : 0)
                        .background(confirmingClear ? AnyShapeStyle(Color.red.opacity(0.1)) : AnyShapeStyle(Color.clear),
                                    in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .help(confirmingClear ? "Click again to confirm" : "Clear all sessions")
                }
            }

            if sessions.isEmpty {
                // Show live stream cards from raw snapshots until synthesis happens
                liveStreamCards
            } else {
                ForEach(sessions) { session in
                    SessionCard(
                        session: session,
                        snapshots: snapshots
                            .filter { session.observationIds.contains($0.id) }
                            .sorted { $0.timestamp < $1.timestamp }
                    )
                }
            }
        }
    }

    /// Groups snapshots into live "stream" cards before synthesis runs.
    private var liveStreamCards: some View {
        let grouped = groupSnapshotsByStream(snapshots)
        return ForEach(grouped, id: \.key) { group in
            LiveStreamCard(streamKey: group.key, snapshots: group.snapshots)
        }
    }

    private func groupSnapshotsByStream(_ snapshots: [ContextSnapshot]) -> [(key: String, snapshots: [ContextSnapshot])] {
        var result: [(key: String, snapshots: [ContextSnapshot])] = []
        var seen: [String: Int] = [:]
        for snap in snapshots {
            let key = snap.streamKey
            if let idx = seen[key] {
                result[idx].snapshots.append(snap)
            } else {
                seen[key] = result.count
                result.append((key: key, snapshots: [snap]))
            }
        }
        return result
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "scope")
                .font(.system(size: 28))
                .foregroundStyle(.quaternary)
            Text("No captures yet")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
            Text("breadcrumb will track your work automatically")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Footer

    @Environment(\.openSettings) private var openSettings

    private var footer: some View {
        HStack(spacing: 4) {
            Button {
                withAnimation(.spring(duration: 0.3)) {
                    engine.isRunning.toggle()
                }
            } label: {
                Image(systemName: engine.isRunning ? "pause.fill" : "play.fill")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(FooterButtonStyle())
            .help(engine.isRunning ? "Pause tracking" : "Resume tracking")

            Button {
                Task { await engine.captureNow() }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "camera")
                    Text("Capture")
                        .font(.system(size: 12, weight: .medium))
                }
                .padding(.horizontal, 10)
                .frame(height: 28)
            }
            .buttonStyle(FooterButtonStyle())
            .disabled(!engine.isRunning || engine.isAnalyzing)

            Spacer()

            Button {
                openSettings()
                NSApp.activate(ignoringOtherApps: true)
            } label: {
                Image(systemName: "gear")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(FooterButtonStyle())

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Image(systemName: "xmark")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(FooterButtonStyle())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

// MARK: - Focus Card

struct FocusCard: View {
    let snapshot: ContextSnapshot
    let context: AppContext?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Focus headline — animated when it changes
            Text(snapshot.focus)
                .font(.system(size: 14, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
                .id(snapshot.focus) // triggers transition on change
                .transition(.asymmetric(
                    insertion: .move(edge: .bottom).combined(with: .opacity),
                    removal: .opacity
                ))
                .animation(.spring(duration: 0.4), value: snapshot.focus)

            // Metadata row
            HStack(spacing: 8) {
                if let appCtx = context ?? makeContext(from: snapshot) {
                    appChip(appCtx)
                }
                if let file = snapshot.primaryFile {
                    fileChip(file)
                }
                Spacer()
                Text(snapshot.timestamp.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }

            // Detail line
            if let detail = snapshot.detail {
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(.background)
                .shadow(color: .black.opacity(0.07), radius: 4, y: 2)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(.separator, lineWidth: 0.5)
        }
    }

    private func makeContext(from snap: ContextSnapshot) -> AppContext? {
        AppContext(appName: snap.appName, windowTitle: snap.windowTitle, gitBranch: snap.gitBranch)
    }

    private func appChip(_ context: AppContext) -> some View {
        HStack(spacing: 4) {
            Text(context.appName)
                .font(.system(size: 11, weight: .medium))
            if let branch = context.gitBranch {
                Text("·")
                    .foregroundStyle(.tertiary)
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 9))
                    .foregroundStyle(.orange)
                Text(branch)
                    .font(.system(size: 11, design: .monospaced))
            }
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(.quaternary, in: Capsule())
    }

    private func fileChip(_ file: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: "doc.text")
                .font(.system(size: 9))
            Text(file)
                .font(.system(size: 10, design: .monospaced))
                .lineLimit(1)
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(.quaternary, in: Capsule())
    }
}

// MARK: - Live Stream Card (before synthesis)

struct LiveStreamCard: View {
    let streamKey: String
    let snapshots: [ContextSnapshot]
    @State private var expanded = false

    private var latest: ContextSnapshot { snapshots[0] }
    private var duration: String {
        guard let oldest = snapshots.last else { return "" }
        let mins = Int(latest.timestamp.timeIntervalSince(oldest.timestamp) / 60)
        return mins < 1 ? "just now" : "\(mins)m"
    }

    var body: some View {
        Button {
            withAnimation(.spring(duration: 0.3)) { expanded.toggle() }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Circle()
                        .fill(Color.accentColor.opacity(0.8))
                        .frame(width: 7, height: 7)

                    Text(latest.focus)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        .foregroundStyle(.primary)

                    Spacer()

                    Text(duration)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                        .animation(.spring(duration: 0.25), value: expanded)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)

                if expanded {
                    Divider().padding(.horizontal, 8)

                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(snapshots.prefix(5))) { snap in
                            HStack(alignment: .top, spacing: 8) {
                                Text(snap.timestamp.formatted(date: .omitted, time: .shortened))
                                    .font(.system(size: 10))
                                    .foregroundStyle(.tertiary)
                                    .frame(width: 44, alignment: .trailing)
                                Text(snap.focus)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
            }
        }
        .buttonStyle(.plain)
        .background(.background, in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(.separator, lineWidth: 0.5)
        }
    }
}

// MARK: - Synthesized Session Card

struct SessionCard: View {
    let session: Session
    let snapshots: [ContextSnapshot]   // sorted oldest→newest
    @Environment(\.modelContext) private var modelContext
    @State private var expanded = false
    @State private var copied = false

    private var duration: String { session.formattedDuration }

    var body: some View {
        Button {
            withAnimation(.spring(duration: 0.3)) { expanded.toggle() }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                // Collapsed row
                HStack(spacing: 10) {
                    Circle()
                        .fill(session.isActive ? Color.accentColor : Color.secondary.opacity(0.4))
                        .frame(width: 7, height: 7)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(session.taskDescription)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                            .foregroundStyle(.primary)

                        Text(relativeStart)
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }

                    Spacer()

                    if !duration.isEmpty {
                        Text(duration)
                            .font(.system(size: 11, design: .rounded))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.quaternary, in: Capsule())
                    }

                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                        .animation(.spring(duration: 0.25), value: expanded)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)

                if expanded {
                    Divider().padding(.horizontal, 8)

                    VStack(alignment: .leading, spacing: 12) {

                        // Snapshot timeline — the actual captured moments
                        if !snapshots.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(snapshots) { snap in
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(alignment: .top, spacing: 8) {
                                            Text(snap.timestamp.formatted(date: .omitted, time: .shortened))
                                                .font(.system(size: 10))
                                                .foregroundStyle(.tertiary)
                                                .frame(width: 50, alignment: .trailing)
                                                .padding(.top, 1)
                                            Text(snap.focus)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundStyle(.primary)
                                                .fixedSize(horizontal: false, vertical: true)
                                        }
                                        if let detail = snap.detail, !detail.isEmpty {
                                            Text(detail)
                                                .font(.system(size: 11))
                                                .foregroundStyle(.secondary)
                                                .fixedSize(horizontal: false, vertical: true)
                                                .padding(.leading, 58)
                                        }
                                    }
                                }
                            }
                        }

                        // Files
                        if !session.keyFiles.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 4) {
                                    ForEach(session.keyFiles, id: \.self) { file in
                                        Text(file)
                                            .font(.system(size: 10, design: .monospaced))
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(.quaternary, in: Capsule())
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }

                        HStack(spacing: 8) {
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(briefingMarkdown, forType: .string)
                                withAnimation { copied = true }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                    withAnimation { copied = false }
                                }
                            } label: {
                                Label(copied ? "Copied!" : "Copy Briefing", systemImage: copied ? "checkmark" : "doc.on.doc")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(copied ? .green : .primary)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .animation(.spring(duration: 0.25), value: copied)

                            Spacer()

                            Button(role: .destructive) {
                                withAnimation(.spring(duration: 0.3)) {
                                    modelContext.delete(session)
                                }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                }
            }
        }
        .buttonStyle(.plain)
        .background(.background, in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(.separator, lineWidth: 0.5)
        }
    }

    private var relativeStart: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: session.startTime, relativeTo: Date())
    }

    private var briefingMarkdown: String {
        let timeline = snapshots.map { snap in
            let time = snap.timestamp.formatted(date: .omitted, time: .shortened)
            let detail = snap.detail.map { "\n  \($0)" } ?? ""
            return "- \(time)  \(snap.focus)\(detail)"
        }.joined(separator: "\n")

        return """
        ## Where I left off: \(session.taskDescription)

        \(session.summary)

        ### Timeline
        \(timeline.isEmpty ? "—" : timeline)

        **Files:** \(session.keyFiles.isEmpty ? "—" : session.keyFiles.joined(separator: ", "))
        **Duration:** \(duration)
        **Started:** \(session.startTime.formatted(date: .abbreviated, time: .shortened))
        """
    }
}

// MARK: - Pulsing Dot

struct PulsingDot: View {
    let color: Color
    let animate: Bool
    @State private var scale: CGFloat = 1.0

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 7, height: 7)
            .scaleEffect(scale)
            .onAppear { pulse() }
            .onChange(of: animate) { _, _ in pulse() }
    }

    private func pulse() {
        guard animate else {
            withAnimation(.spring(duration: 0.3)) { scale = 1.0 }
            return
        }
        withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
            scale = 1.4
        }
    }
}

// MARK: - Footer button style

struct FooterButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13))
            .foregroundStyle(configuration.isPressed ? .primary : .secondary)
            .background(configuration.isPressed ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear),
                        in: RoundedRectangle(cornerRadius: 6))
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .animation(.spring(duration: 0.15), value: configuration.isPressed)
    }
}

#Preview {
    MenuBarView()
        .environmentObject(ObservationEngine())
        .modelContainer(for: [ContextSnapshot.self, Session.self], inMemory: true)
}
