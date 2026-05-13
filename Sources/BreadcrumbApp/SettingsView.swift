import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var engine: ObservationEngine

    // Timing
    @AppStorage("captureInterval")          private var captureInterval:          Double = 30
    @AppStorage("sessionSynthesisInterval") private var sessionSynthesisInterval: Double = 7200

    // Privacy
    @AppStorage("excludedApps") private var excludedApps: String = ""

    var body: some View {
        TabView {
            modelTab
                .tabItem { Label("Model", systemImage: "cpu") }

            timingTab
                .tabItem { Label("Timing", systemImage: "timer") }

            privacyTab
                .tabItem { Label("Privacy", systemImage: "lock.shield") }
        }
        .frame(width: 460, height: 340)
    }

    // MARK: - Model tab

    private var modelTab: some View {
        Form {
            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Qwen2.5-VL-3B-Instruct-4bit")
                            .font(.system(.body, design: .monospaced))
                        Text("mlx-community · Apple MLX · 4-bit quantized")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    modelStatusBadge
                }

                if let fraction = engine.modelState.progressFraction {
                    VStack(alignment: .leading, spacing: 4) {
                        ProgressView(value: fraction)
                            .tint(.accentColor)
                        Text("Downloading model weights (~1.8 GB)… \(Int(fraction * 100))%")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if case .failed = engine.modelState {
                    Button("Retry Download") {
                        Task { await engine.mlxService.loadModel() }
                    }
                }
            } header: {
                Text("Vision Model")
            }

            Section {
                Label("Runs 100% on-device — no server required", systemImage: "cpu")
                    .foregroundStyle(.green)
                Label("Metal GPU acceleration on Apple Silicon", systemImage: "bolt.fill")
                    .foregroundStyle(.blue)
                Label("Model cached after first download", systemImage: "internaldrive")
                    .foregroundStyle(.secondary)
            } header: {
                Text("About")
            }
            .font(.caption)

            Section {
                HStack {
                    Text("Snapshots captured")
                    Spacer()
                    Text("\(engine.observationCount)")
                        .font(.system(.title2, design: .rounded))
                }
            } header: {
                Text("Stats")
            }
        }
        .formStyle(.grouped)
    }

    private var modelStatusBadge: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(modelStatusColor)
                .frame(width: 7, height: 7)
            Text(engine.modelState.statusText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.quaternary, in: Capsule())
    }

    private var modelStatusColor: Color {
        switch engine.modelState {
        case .ready:       return .green
        case .failed:      return .red
        case .loading:     return .blue
        case .downloading: return .yellow
        case .idle:        return .secondary
        }
    }

    // MARK: - Timing tab

    private var timingTab: some View {
        Form {
            Section {
                HStack {
                    Text("Capture Interval")
                    Spacer()
                    Picker("", selection: $captureInterval) {
                        Text("15 seconds").tag(15.0)
                        Text("30 seconds").tag(30.0)
                        Text("1 minute").tag(60.0)
                        Text("2 minutes").tag(120.0)
                    }
                    .frame(width: 160)
                }

                HStack {
                    Text("Session Synthesis")
                    Spacer()
                    Picker("", selection: $sessionSynthesisInterval) {
                        Text("1 hour").tag(3600.0)
                        Text("2 hours").tag(7200.0)
                        Text("4 hours").tag(14400.0)
                    }
                    .frame(width: 160)
                }
            } header: {
                Text("Intervals")
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Privacy tab

    private var privacyTab: some View {
        Form {
            Section {
                TextEditor(text: $excludedApps)
                    .frame(height: 70)
                    .font(.system(.body, design: .monospaced))
                Text("One app name per line. breadcrumb won't capture these apps.")
                    .font(.caption).foregroundStyle(.secondary)
            } header: {
                Text("Excluded Apps")
            }

            Section {
                Label("All data stored locally (SwiftData / SQLite)", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                Label("Model runs on your device — no network after download", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                Label("Screenshots never leave your Mac", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } header: {
                Text("Privacy Guarantees")
            }
            .font(.caption)

            Section {
                Button("Open Screen Recording Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
                }
                Button("Open Accessibility Settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                }
            } header: {
                Text("Permissions")
            }
        }
        .formStyle(.grouped)
    }
}

#Preview {
    SettingsView().environmentObject(ObservationEngine())
}
