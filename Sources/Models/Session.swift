import Foundation
import SwiftData

@Model
final class Session {
    var id: UUID
    var startTime: Date
    var endTime: Date?
    var summary: String
    var taskDescription: String
    var keyFiles: [String]
    var observationIds: [UUID]

    init(
        startTime: Date = Date(),
        summary: String = "",
        taskDescription: String = "",
        keyFiles: [String] = []
    ) {
        self.id = UUID()
        self.startTime = startTime
        self.endTime = nil
        self.summary = summary
        self.taskDescription = taskDescription
        self.keyFiles = keyFiles
        self.observationIds = []
    }

    var isActive: Bool {
        endTime == nil
    }

    var duration: TimeInterval {
        let end = endTime ?? Date()
        return end.timeIntervalSince(startTime)
    }

    var formattedDuration: String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: duration) ?? ""
    }
}
