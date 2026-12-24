import Foundation

struct Subject: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var archived = false
}

struct Interval: Codable, Identifiable, Equatable {
    var id = UUID()
    var sessionID: UUID
    var subjectID: UUID
    var start: Date
    var end: Date?
}

struct CurrentSession: Codable, Equatable {
    var id = UUID()
    var subjectID: UUID
}

struct GrainData: Codable, Equatable {
    static let currentVersion = 1

    var version = currentVersion
    var subjects: [Subject]
    var intervals: [Interval] = []
    var currentSession: CurrentSession?
    var lastSubjectID: UUID
    var lastSavedAt: Date

    static func empty(at date: Date) -> GrainData {
        let general = Subject(name: "General")
        return GrainData(subjects: [general], lastSubjectID: general.id, lastSavedAt: date)
    }
}

struct SessionSummary: Identifiable, Equatable {
    var id: UUID
    var subjectID: UUID
    var start: Date
    var end: Date
    var duration: TimeInterval
}

enum DurationFormat {
    static func clock(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        if total < 3600 { return String(format: "%d:%02d", total / 60, total % 60) }
        return String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60)
    }

    static func short(_ seconds: TimeInterval) -> String {
        let minutes = Int(max(0, seconds)) / 60
        if minutes == 0 { return seconds >= 1 ? "<1m" : "0m" }
        if minutes < 60 { return "\(minutes)m" }
        return String(format: "%dh %02dm", minutes / 60, minutes % 60)
    }
}
