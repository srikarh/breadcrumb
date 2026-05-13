import Foundation
import SwiftData

actor SummaryService {
    private let analyzer = Analyzer()
    private let mlxService: MLXService

    init(mlxService: MLXService) {
        self.mlxService = mlxService
    }

    func synthesizeSession(from snapshots: [ContextSnapshot]) async -> Session? {
        guard !snapshots.isEmpty else { return nil }

        let result = await analyzer.synthesizeSummary(
            analyses: snapshots.map(\.analysis),
            mlxService: mlxService
        )

        let session = Session(
            startTime: snapshots.last?.timestamp ?? Date(),
            summary: result.summary,
            taskDescription: result.task,
            keyFiles: result.files
        )
        session.observationIds = snapshots.map(\.id)
        return session
    }
}
