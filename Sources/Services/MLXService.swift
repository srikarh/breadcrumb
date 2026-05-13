import Foundation
import CoreGraphics
@preconcurrency import CoreImage
import MLXLMCommon
import MLXVLM    // registers the VLM model factory via trampoline mechanism

/// Native on-device inference using Apple MLX (Metal / Neural Engine).
/// Model downloads from HuggingFace on first launch (~1.8 GB) and is cached locally.
/// No external server required — runs entirely on your Mac.
@MainActor
final class MLXService: ObservableObject {

    static let modelID = "mlx-community/Qwen2.5-VL-3B-Instruct-4bit"

    enum ModelState {
        case idle
        case downloading(Double)   // 0.0 – 1.0
        case loading
        case ready
        case failed(String)

        var isReady: Bool {
            if case .ready = self { return true }
            return false
        }

        var canLoad: Bool {
            switch self {
            case .idle, .failed: return true
            default: return false
            }
        }

        var statusText: String {
            switch self {
            case .idle:                    return "Not started"
            case .downloading(let p):      return "Downloading \(Int(p * 100))%"
            case .loading:                 return "Loading weights…"
            case .ready:                   return "Ready"
            case .failed(let msg):         return "Error: \(msg)"
            }
        }

        var progressFraction: Double? {
            if case .downloading(let p) = self { return p }
            return nil
        }
    }

    @Published var modelState: ModelState = .idle

    private var modelContainer: ModelContainer?

    init() {
        Task { await loadModel() }
    }

    // MARK: - Model loading

    func loadModel() async {
        guard modelState.canLoad, modelContainer == nil else { return }

        // Prefer the local cache — avoids any network call after the first download.
        if let cached = Self.findCachedModelDirectory() {
            print("[breadcrumb] Found local cache at \(cached.path), loading offline")
            modelState = .loading
            do {
                let container = try await loadModelContainer(directory: cached)
                try await finish(container)
                return
            } catch {
                // Cache may be corrupt — fall through to re-download
                print("[breadcrumb] Cache load failed (\(error.localizedDescription)), re-downloading")
            }
        }

        // No cache found — download from HuggingFace
        modelState = .downloading(0)
        do {
            let container = try await loadModelContainer(
                id: Self.modelID,
                progressHandler: { [weak self] progress in
                    Task { @MainActor [weak self] in
                        self?.modelState = .downloading(progress.fractionCompleted)
                    }
                }
            )
            try await finish(container)
        } catch {
            modelState = .failed(error.localizedDescription)
        }
    }

    private func finish(_ container: ModelContainer) async throws {
        modelState = .loading
        _ = await container.perform { _ in () }
        modelContainer = container
        modelState = .ready
    }

    /// Finds the MLX model cache directory.
    /// The mlx-swift-lm library caches models in ~/Library/Caches/models/<org>/<model-name>/
    private static func findCachedModelDirectory() -> URL? {
        let cacheURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("models/\(modelID)")
        guard let url = cacheURL,
              FileManager.default.fileExists(atPath: url.appendingPathComponent("config.json").path)
        else { return nil }
        return url
    }

    // MARK: - Vision analysis (screenshot → FOCUS/FILE/DETAIL)

    // MARK: - Vision analysis (screenshot → FOCUS/FILE/DETAIL)

    func analyzeImage(
        image: CGImage,
        prompt: String,
        systemPrompt: String
    ) async throws -> String {
        let container = try requireReady()
        let ciImage = CIImage(cgImage: image)

        return try await Task.detached(priority: .utility) {
            try await container.perform { [systemPrompt, prompt, ciImage] context in
                let messages: [Chat.Message] = [
                    .system(systemPrompt),
                    .user(prompt, images: [.ciImage(ciImage)], videos: [])
                ]
                return try await Self.runGeneration(
                    messages: messages,
                    processing: .init(),
                    maxTokens: 600,
                    context: context
                )
            }
        }.value
    }

    // MARK: - Text synthesis (session summaries)

    func chat(prompt: String) async throws -> String {
        let container = try requireReady()

        return try await Task.detached(priority: .utility) {
            try await container.perform { [prompt] context in
                let messages: [Chat.Message] = [.user(prompt)]
                return try await Self.runGeneration(
                    messages: messages,
                    processing: .init(),
                    maxTokens: 600,
                    context: context
                )
            }
        }.value
    }

    // MARK: - Private

    private static func runGeneration(
        messages: [Chat.Message],
        processing: UserInput.Processing,
        maxTokens: Int,
        context: ModelContext
    ) async throws -> String {
        let userInput = UserInput(chat: messages, processing: processing)
        let input = try await context.processor.prepare(input: userInput)

        let params = GenerateParameters(
            maxTokens: maxTokens,
            temperature: 0.1,
            repetitionPenalty: 1.4   // prevents the model from looping repeated phrases
        )
        let cache = context.model.newCache(parameters: params)

        var output = ""
        let stream = try generate(input: input, cache: cache, parameters: params, context: context)
        for await item in stream {
            if let chunk = item.chunk { output += chunk }
        }
        return output
    }

    private func requireReady() throws -> ModelContainer {
        guard let container = modelContainer, modelState.isReady else {
            throw MLXServiceError.modelNotReady
        }
        return container
    }

    enum MLXServiceError: LocalizedError {
        case modelNotReady
        var errorDescription: String? { "Model is still loading — try again in a moment." }
    }
}
