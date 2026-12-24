import Foundation
import Observation

@Observable
final class TimerModel {
    enum State { case none, running, paused }

    private enum PauseReason: Equatable {
        case manual
        case idle(since: Date)
        case system
    }

    private(set) var data: GrainData
    private(set) var now: Date
    private(set) var awayGap: DateInterval?
    private(set) var saveError: String?
    let loadNotice: String?

    private var pauseReason = PauseReason.manual
    private let store: SessionStore
    private let clock: () -> Date
    private let idleLimit: () -> TimeInterval
    private let calendar: Calendar

    init(
        store: SessionStore,
        clock: @escaping () -> Date = Date.init,
        idleLimit: @escaping () -> TimeInterval,
        calendar: Calendar = .autoupdatingCurrent
    ) {
        self.store = store
        self.clock = clock
        self.idleLimit = idleLimit
        self.calendar = calendar
        now = clock()
        (data, loadNotice) = store.load(now: clock())

        // An open interval on launch means the app never got to quit cleanly.
        for index in data.intervals.indices where data.intervals[index].end == nil {
            data.intervals[index].end = max(data.intervals[index].start, data.lastSavedAt)
        }
        save()
    }

    // MARK: Timer

    var state: State {
        guard data.currentSession != nil else { return .none }
        return openIndex == nil ? .paused : .running
    }

    var elapsed: TimeInterval {
        guard let session = data.currentSession else { return 0 }
        return data.intervals.filter { $0.sessionID == session.id }.reduce(0) { $0 + length($1) }
    }

    func toggle() {
        switch state {
        case .none: start()
        case .running: pause()
        case .paused: resume()
        }
    }

    func start() {
        guard state == .none else { return }
        data.currentSession = CurrentSession(subjectID: data.lastSubjectID)
        resume()
    }

    func pause() {
        guard state == .running else { return }
        now = clock()
        closeOpenInterval(at: now)
        pauseReason = .manual
        save()
    }

    func resume() {
        guard state == .paused, let session = data.currentSession else { return }
        now = clock()
        data.intervals.append(Interval(sessionID: session.id, subjectID: session.subjectID, start: now))
        save()
    }

    func finish() {
        guard state != .none else { return }
        now = clock()
        closeOpenInterval(at: now)
        data.currentSession = nil
        awayGap = nil
        pauseReason = .manual
        save()
    }

    // MARK: Away time

    func tick(idleSeconds: TimeInterval) {
        now = clock()
        let lastInput = now.addingTimeInterval(-idleSeconds)

        if let openIndex, idleSeconds >= idleLimit() {
            let since = max(lastInput, data.intervals[openIndex].start)
            closeOpenInterval(at: since)
            pauseReason = .idle(since: since)
            save()
        } else if state == .paused, case .idle(let since) = pauseReason,
                  // The measured last input wobbles slightly between readings.
                  lastInput > since.addingTimeInterval(1) {
            awayGap = DateInterval(start: since, end: now)
            resume()
        } else if state == .running, now.timeIntervalSince(data.lastSavedAt) >= 30 {
            save()
        }
    }

    func systemPaused() {
        now = clock()
        if state == .running {
            closeOpenInterval(at: now)
            pauseReason = .system
            save()
        } else if state == .paused, case .idle(let since) = pauseReason {
            awayGap = DateInterval(start: since, end: max(since, now))
            pauseReason = .system
        }
    }

    func addBackAwayTime() {
        guard let gap = awayGap, let session = data.currentSession else { return }
        data.intervals.append(Interval(
            sessionID: session.id, subjectID: session.subjectID, start: gap.start, end: gap.end))
        awayGap = nil
        save()
    }

    // MARK: Subjects

    var activeSubjects: [Subject] { data.subjects.filter { !$0.archived } }

    func subjectName(_ id: UUID) -> String {
        data.subjects.first { $0.id == id }?.name ?? "Unknown"
    }

    func selectSubject(_ id: UUID) {
        guard id != data.lastSubjectID else { return }
        let previous = state
        finish()
        data.lastSubjectID = id
        switch previous {
        case .none: save()
        case .running: start()
        case .paused:
            data.currentSession = CurrentSession(subjectID: id)
            save()
        }
    }

    @discardableResult
    func addSubject(_ name: String) -> Bool {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return false }
        if let index = indexOfSubject(named: name) {
            guard data.subjects[index].archived else { return false }
            data.subjects[index].archived = false
        } else {
            data.subjects.append(Subject(name: name))
        }
        save()
        return true
    }

    @discardableResult
    func renameSubject(_ id: UUID, to name: String) -> Bool {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let index = data.subjects.firstIndex(where: { $0.id == id }) else { return false }
        if let match = indexOfSubject(named: name), match != index { return false }
        data.subjects[index].name = name
        save()
        return true
    }

    func canArchive(_ id: UUID) -> Bool {
        activeSubjects.count > 1 && data.currentSession?.subjectID != id
    }

    func archiveSubject(_ id: UUID) {
        guard canArchive(id), let index = data.subjects.firstIndex(where: { $0.id == id }) else { return }
        data.subjects[index].archived = true
        if data.lastSubjectID == id { data.lastSubjectID = activeSubjects[0].id }
        save()
    }

    // MARK: Totals

    var today: TimeInterval { total(in: calendar.dateInterval(of: .day, for: now)!) }

    var thisWeek: TimeInterval { total(in: week(0)) }

    var thisWeekBySubject: [(subject: Subject, duration: TimeInterval)] {
        totalsBySubject(in: week(0)).sorted { $0.duration > $1.duration }
    }

    /// The calendar week `offset` weeks from now: 0 is this week, -1 is last week.
    func week(_ offset: Int) -> DateInterval {
        let date = calendar.date(byAdding: .weekOfYear, value: offset, to: now)!
        return calendar.dateInterval(of: .weekOfYear, for: date)!
    }

    func weekOffset(of date: Date) -> Int {
        let start = calendar.dateInterval(of: .weekOfYear, for: date)!.start
        return calendar.dateComponents([.weekOfYear], from: week(0).start, to: start).weekOfYear!
    }

    func days(in week: DateInterval) -> [DateInterval] {
        (0..<7).map { day in
            calendar.dateInterval(of: .day, for: calendar.date(byAdding: .day, value: day, to: week.start)!)!
        }
    }

    func hasHistory(before date: Date) -> Bool {
        data.intervals.contains { $0.start < date }
    }

    /// In the order subjects were added, so colors and stacking stay the same from day to day.
    func totalsBySubject(in range: DateInterval) -> [(subject: Subject, duration: TimeInterval)] {
        data.subjects
            .map { ($0, total(in: range, subjectID: $0.id)) }
            .filter { $0.1 >= 1 }
    }

    func total(in range: DateInterval, subjectID: UUID? = nil) -> TimeInterval {
        data.intervals.reduce(0) { sum, interval in
            guard subjectID == nil || interval.subjectID == subjectID else { return sum }
            let start = max(interval.start, range.start)
            let end = min(interval.end ?? now, range.end)
            return sum + max(0, end.timeIntervalSince(start))
        }
    }

    // MARK: Finished sessions

    var finishedSessions: [SessionSummary] {
        Dictionary(grouping: data.intervals, by: \.sessionID)
            .filter { $0.key != data.currentSession?.id }
            .map { id, intervals in
                SessionSummary(
                    id: id,
                    subjectID: intervals[0].subjectID,
                    start: intervals.map(\.start).min()!,
                    end: intervals.map { $0.end ?? now }.max()!,
                    duration: intervals.reduce(0) { $0 + length($1) })
            }
            .sorted { $0.start > $1.start }
    }

    func sessions(startingIn range: DateInterval) -> [SessionSummary] {
        finishedSessions.filter { $0.start >= range.start && $0.start < range.end }
    }

    func maxDuration(of session: SessionSummary) -> TimeInterval {
        let nextStart = data.intervals
            .filter { $0.sessionID != session.id && $0.start >= session.end }
            .map(\.start).min()
        let limit = min(nextStart ?? now, now)
        return session.duration + max(0, limit.timeIntervalSince(session.end))
    }

    func setDuration(_ duration: TimeInterval, of id: UUID) {
        guard duration > 0, let session = finishedSessions.first(where: { $0.id == id }) else { return }
        var remaining = min(duration, maxDuration(of: session))
        let intervals = data.intervals.filter { $0.sessionID == id }.sorted { $0.start < $1.start }
        var kept: [Interval] = []
        for (position, interval) in intervals.enumerated() where remaining > 0 {
            var interval = interval
            let isLast = position == intervals.count - 1
            let used = isLast ? remaining : min(remaining, length(interval))
            interval.end = interval.start.addingTimeInterval(used)
            remaining -= used
            kept.append(interval)
        }
        data.intervals.removeAll { $0.sessionID == id }
        data.intervals.append(contentsOf: kept)
        save()
    }

    func setSubject(_ subjectID: UUID, of id: UUID) {
        for index in data.intervals.indices where data.intervals[index].sessionID == id {
            data.intervals[index].subjectID = subjectID
        }
        save()
    }

    enum AddProblem: String, Error {
        case overlap = "This overlaps a session you already have."
        case future = "This ends in the future."
    }

    /// The time a new session would cover. Pickers only go down to minutes, so overlaps
    /// of less than a minute are trimmed instead of refused.
    func slot(start: Date, duration: TimeInterval) -> Result<DateInterval, AddProblem> {
        var start = start
        var end = start.addingTimeInterval(duration)
        if end.timeIntervalSince(now) >= 60 { return .failure(.future) }
        end = min(end, now)
        for interval in data.intervals {
            let intervalEnd = interval.end ?? now
            guard interval.start < end, intervalEnd > start else { continue }
            if intervalEnd.timeIntervalSince(start) < 60 {
                start = intervalEnd
            } else if end.timeIntervalSince(interval.start) < 60 {
                end = interval.start
            } else {
                return .failure(.overlap)
            }
        }
        return start < end ? .success(DateInterval(start: start, end: end)) : .failure(.overlap)
    }

    func latestFreeStart(duration: TimeInterval, before limit: Date) -> Date {
        var end = min(limit, now)
        for interval in data.intervals.sorted(by: { ($0.end ?? now) > ($1.end ?? now) })
        where interval.start < end && (interval.end ?? now) > end.addingTimeInterval(-duration) {
            end = interval.start
        }
        return end.addingTimeInterval(-duration)
    }

    func addSession(subjectID: UUID, in slot: DateInterval) {
        data.intervals.append(Interval(
            sessionID: UUID(), subjectID: subjectID, start: slot.start, end: slot.end))
        // Otherwise "Add back" could count the same time twice.
        if let gap = awayGap, gap.start < slot.end, gap.end > slot.start { awayGap = nil }
        save()
    }

    func deleteSession(_ id: UUID) {
        guard id != data.currentSession?.id else { return }
        data.intervals.removeAll { $0.sessionID == id }
        save()
    }

    // MARK: Helpers

    private var openIndex: Int? { data.intervals.lastIndex { $0.end == nil } }

    private func length(_ interval: Interval) -> TimeInterval {
        max(0, (interval.end ?? now).timeIntervalSince(interval.start))
    }

    private func closeOpenInterval(at date: Date) {
        guard let openIndex else { return }
        if date > data.intervals[openIndex].start {
            data.intervals[openIndex].end = date
        } else {
            data.intervals.remove(at: openIndex)
        }
    }

    private func indexOfSubject(named name: String) -> Int? {
        data.subjects.firstIndex { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    private func save() {
        data.lastSavedAt = clock()
        do {
            try store.save(data)
            saveError = nil
        } catch {
            saveError = "Couldn't save: \(error.localizedDescription)"
        }
    }
}
