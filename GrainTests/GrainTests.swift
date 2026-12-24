import Foundation
import Testing

final class Harness {
    var now: Date
    var limit: TimeInterval = 300
    let folder = FileManager.default.temporaryDirectory.appending(path: "grain-\(UUID().uuidString)")
    let calendar: Calendar
    var url: URL { folder.appending(path: "data.json") }

    init() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        self.calendar = calendar
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 12))!
    }

    func model() -> TimerModel {
        TimerModel(
            store: SessionStore(url: url), clock: { self.now },
            idleLimit: { self.limit }, calendar: calendar)
    }

    func pass(_ seconds: TimeInterval) { now += seconds }

    func session(_ model: TimerModel, _ seconds: TimeInterval) {
        model.start()
        pass(seconds)
        model.finish()
    }
}

struct TimerTests {
    let h = Harness()

    @Test func pausedTimeIsNotCounted() {
        let m = h.model()
        m.toggle(); h.pass(60)
        m.toggle(); h.pass(500)
        #expect(m.state == .paused)
        m.toggle(); h.pass(30)
        m.pause()
        #expect(m.elapsed == 90)
        m.finish()
        #expect(m.state == .none)
        #expect(m.today == 90)
    }

    @Test func clockShowsHoursOnlyWhenNeeded() {
        #expect(DurationFormat.clock(0) == "0:00")
        #expect(DurationFormat.clock(3599) == "59:59")
        #expect(DurationFormat.clock(3600) == "1:00:00")
    }

    @Test func midnightSplitsTotals() {
        let m = h.model()
        h.now = h.calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 23, minute: 50))!
        h.session(m, 30 * 60)
        #expect(m.today == 20 * 60)
        #expect(m.thisWeek == 30 * 60)
    }

    @Test func changingSubjectStartsNewSession() {
        let m = h.model()
        m.addSubject("Algorithms")
        let algorithms = m.data.subjects[1].id
        m.start(); h.pass(60)
        m.selectSubject(algorithms)
        #expect(m.state == .running)
        #expect(m.elapsed == 0)
        h.pass(40); m.pause()
        #expect(m.elapsed == 40)
        #expect(m.finishedSessions.map(\.duration) == [60])
        m.selectSubject(m.data.subjects[0].id)
        #expect(m.state == .paused)
        #expect(m.elapsed == 0)
        #expect(m.thisWeekBySubject.map(\.duration) == [60, 40])
    }
}

struct StoreTests {
    let h = Harness()

    @Test func crashKeepsTimeUpToLastSave() {
        let m = h.model()
        m.start()
        for _ in 0..<45 { h.pass(1); m.tick(idleSeconds: 0) }
        h.pass(4000)
        let relaunched = h.model()
        #expect(relaunched.state == .paused)
        #expect(relaunched.elapsed == 30)
    }

    @Test func pausedSessionSurvivesRelaunch() {
        let m = h.model()
        m.start(); h.pass(75); m.pause()
        let relaunched = h.model()
        #expect(relaunched.state == .paused)
        #expect(relaunched.elapsed == 75)
    }

    @Test func unreadableFileIsBackedUp() throws {
        try FileManager.default.createDirectory(at: h.folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: h.url)
        let m = h.model()
        #expect(m.loadNotice != nil)
        #expect(m.saveError == nil)
        let backup = try #require(try FileManager.default.contentsOfDirectory(atPath: h.folder.path)
            .first { $0.hasPrefix("data-backup-") })
        #expect(try String(contentsOf: h.folder.appending(path: backup), encoding: .utf8) == "not json")
    }

    @Test func unreadableFileThatCannotMoveIsNotOverwritten() throws {
        try FileManager.default.createDirectory(at: h.folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: h.url)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: h.folder.path)
        let m = h.model()
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: h.folder.path)
        m.start()
        #expect(m.saveError != nil)
        #expect(try String(contentsOf: h.url, encoding: .utf8) == "not json")
    }

    @Test func failedSaveKeepsTimerRunning() throws {
        try Data().write(to: h.folder)
        let m = h.model()
        m.start(); h.pass(10); m.tick(idleSeconds: 0)
        #expect(m.saveError != nil)
        #expect(m.state == .running)
        #expect(m.elapsed == 10)
    }
}

struct AwayTests {
    let h = Harness()

    func idleFor(_ m: TimerModel, _ seconds: TimeInterval) {
        h.pass(seconds)
        m.tick(idleSeconds: seconds)
    }

    @Test func idlePauseIsBackdated() {
        let m = h.model()
        m.start(); h.pass(100)
        idleFor(m, 299)
        #expect(m.state == .running)
        h.pass(1); m.tick(idleSeconds: 300)
        #expect(m.state == .paused)
        #expect(m.elapsed == 100)
        #expect(m.awayGap == nil)
    }

    @Test func returningResumesAndOffersGap() {
        let m = h.model()
        m.start(); h.pass(100)
        idleFor(m, 300)
        h.pass(60); m.tick(idleSeconds: 359.8)
        #expect(m.state == .paused)
        h.pass(60); m.tick(idleSeconds: 0)
        #expect(m.state == .running)
        #expect(m.awayGap?.duration == 420)
        #expect(m.elapsed == 100)
        m.addBackAwayTime()
        #expect(m.elapsed == 520)
        #expect(m.awayGap == nil)
        m.addBackAwayTime()
        #expect(m.elapsed == 520)
    }

    @Test func lockDuringIdlePauseStopsAutoResume() {
        let m = h.model()
        m.start(); h.pass(100)
        idleFor(m, 300)
        h.pass(100); m.systemPaused()
        h.pass(5000); m.systemPaused(); m.tick(idleSeconds: 0)
        #expect(m.state == .paused)
        #expect(m.awayGap?.duration == 400)
    }

    @Test func lockWhileRunningStaysPaused() {
        let m = h.model()
        m.start(); h.pass(100); m.systemPaused()
        h.pass(50); m.tick(idleSeconds: 0)
        #expect(m.state == .paused)
        #expect(m.elapsed == 100)
        #expect(m.awayGap == nil)
    }

    @Test func manualPauseNeverResumes() {
        let m = h.model()
        m.start(); h.pass(100)
        idleFor(m, 300)
        m.resume(); h.pass(5); m.pause()
        idleFor(m, 600); h.pass(1); m.tick(idleSeconds: 0)
        #expect(m.state == .paused)
        #expect(m.elapsed == 105)
    }

    @Test func idleBeforeIntervalStartNeverOverlaps() {
        let m = h.model()
        m.start(); h.pass(100); m.pause(); m.resume()
        h.pass(300); m.tick(idleSeconds: 350)
        #expect(m.elapsed == 100)
        h.pass(10); m.tick(idleSeconds: 0)
        #expect(m.awayGap?.duration == 310)
        m.addBackAwayTime()
        #expect(m.elapsed == 410)
    }

    @Test func finishDropsOffer() {
        let m = h.model()
        m.start(); h.pass(100)
        idleFor(m, 300)
        h.pass(10); m.tick(idleSeconds: 0)
        m.finish()
        #expect(m.awayGap == nil)
        #expect(m.today == 100)
    }
}

struct EditingTests {
    let h = Harness()

    @Test func shorteningSpansIntervals() {
        let m = h.model()
        m.start(); h.pass(600); m.pause(); h.pass(100)
        m.resume(); h.pass(600); m.finish()
        let id = m.finishedSessions[0].id
        m.setDuration(900, of: id)
        #expect(m.finishedSessions[0].duration == 900)
        #expect(m.data.intervals.count == 2)
        m.setDuration(300, of: id)
        #expect(m.finishedSessions[0].duration == 300)
        #expect(m.data.intervals.count == 1)
        #expect(m.today == 300)
    }

    @Test func lengtheningStopsAtNextSessionOrNow() {
        let m = h.model()
        h.session(m, 600); h.pass(120); h.session(m, 60)
        h.pass(30); m.tick(idleSeconds: 0)
        let first = m.finishedSessions[1], second = m.finishedSessions[0]
        m.setDuration(9999, of: first.id)
        m.setDuration(9999, of: second.id)
        #expect(m.finishedSessions.map(\.duration) == [90, 720])
    }

    @Test func deletingAndMovingUpdatesTotals() {
        let m = h.model()
        m.addSubject("Algorithms")
        h.session(m, 600); h.session(m, 60)
        m.deleteSession(m.finishedSessions[1].id)
        #expect(m.today == 60)
        m.setSubject(m.data.subjects[1].id, of: m.finishedSessions[0].id)
        #expect(m.thisWeekBySubject.map(\.subject.name) == ["Algorithms"])
    }

    @Test func olderSessionsCanBeEdited() {
        let m = h.model()
        h.session(m, 60); h.pass(30 * 24 * 3600); h.session(m, 30)
        let old = m.finishedSessions[1]
        m.setDuration(20, of: old.id)
        #expect(m.finishedSessions.map(\.duration) == [30, 20])
    }
}

struct AddingTests {
    let h = Harness()

    func added(_ m: TimerModel, _ start: Date, _ duration: TimeInterval) -> TimerModel.AddProblem? {
        switch m.slot(start: start, duration: duration) {
        case .success(let slot):
            m.addSession(subjectID: m.data.lastSubjectID, in: slot)
            return nil
        case .failure(let problem):
            return problem
        }
    }

    @Test func addsPastTimeToTotals() {
        let m = h.model()
        #expect(added(m, h.now - 7200, 3600) == nil)
        #expect(m.today == 3600)
        #expect(m.finishedSessions.map(\.duration) == [3600])
        #expect(m.state == .none)
    }

    @Test func refusesOverlapsAndFuture() {
        let m = h.model()
        let start = h.now
        h.session(m, 3600); h.pass(3600); m.start(); h.pass(600); m.tick(idleSeconds: 0)
        #expect(added(m, start + 1800, 3600) == .overlap)
        #expect(added(m, start - 600, 7200) == .overlap)
        #expect(added(m, start + 7200, 600) == .overlap)
        #expect(added(m, h.now, 600) == .future)
        #expect(added(m, start + 3600, 3600) == nil)
    }

    @Test func trimsOverlapsUnderAMinute() {
        let m = h.model()
        let start = h.now
        h.session(m, 3637); h.pass(3600); m.tick(idleSeconds: 0)
        #expect(added(m, start + 3600, 600) == nil)
        #expect(m.finishedSessions[0].duration == 563)
    }

    @Test func suggestsLatestFreeHour() {
        let m = h.model()
        let start = h.now
        h.session(m, 3600); h.pass(1800); m.start(); h.pass(600); m.tick(idleSeconds: 0)
        #expect(m.latestFreeStart(duration: 3600, before: h.now) == start - 3600)
        #expect(m.latestFreeStart(duration: 1800, before: h.now) == start + 3600)
    }

    @Test func addingOverAwayTimeDropsAddBack() {
        let m = h.model()
        m.start(); h.pass(100)
        h.pass(300); m.tick(idleSeconds: 300)
        h.pass(600); m.tick(idleSeconds: 0)
        let gap = m.awayGap!
        #expect(added(m, gap.start, 300) == nil)
        #expect(m.awayGap == nil)
    }

    @Test func findsWeekOfDate() {
        let m = h.model()
        #expect(m.weekOffset(of: h.now) == 0)
        #expect(m.weekOffset(of: h.now - 14 * 24 * 3600) == -2)
    }
}

struct HistoryTests {
    let h = Harness()

    func date(_ day: Int, _ hour: Int) -> Date {
        h.calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    @Test func weeksShowTheirOwnTotalsAndSessions() {
        let m = h.model()
        m.addSubject("Algorithms")
        h.now = date(15, 9); h.session(m, 600)
        h.now = date(22, 9); h.session(m, 60)
        m.selectSubject(m.data.subjects[1].id); h.session(m, 120)
        #expect(m.week(0).start == date(20, 0))
        #expect(m.total(in: m.week(0)) == 180)
        #expect(m.total(in: m.week(-1)) == 600)
        #expect(m.totalsBySubject(in: m.week(0)).map(\.duration) == [60, 120])
        #expect(m.sessions(startingIn: m.week(0)).map(\.duration) == [120, 60])
        #expect(m.sessions(startingIn: m.week(-1)).map(\.duration) == [600])
        #expect(m.hasHistory(before: m.week(0).start))
        #expect(!m.hasHistory(before: m.week(-1).start))
    }

    @Test func daysSplitAtMidnight() {
        let m = h.model()
        h.now = date(21, 23); h.session(m, 2 * 3600)
        #expect(m.days(in: m.week(0)).map { m.total(in: $0) } == [0, 3600, 3600, 0, 0, 0, 0])
    }

    @Test func daysFollowClockChanges() {
        var calendar = h.calendar
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        h.now = calendar.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 12))!
        let m = TimerModel(
            store: SessionStore(url: h.url), clock: { h.now }, idleLimit: { 300 }, calendar: calendar)
        let days = m.days(in: m.week(0))
        #expect(days[0].duration == 23 * 3600)
        #expect(days.last?.end == m.week(0).end)
    }
}

struct SubjectTests {
    let h = Harness()

    @Test func namesAreUniqueAndArchivedOnesReturn() {
        let m = h.model()
        #expect(!m.addSubject("  "))
        #expect(m.addSubject(" Databases "))
        #expect(!m.addSubject("databases"))
        let id = m.data.subjects[1].id
        #expect(!m.renameSubject(id, to: "General"))
        m.archiveSubject(id)
        #expect(m.activeSubjects.map(\.name) == ["General"])
        #expect(m.addSubject("Databases"))
        #expect(m.activeSubjects.last?.id == id)
    }

    @Test func subjectInUseOrLastCannotBeArchived() {
        let m = h.model()
        let general = m.data.subjects[0].id
        #expect(!m.canArchive(general))
        m.addSubject("Databases")
        m.start()
        #expect(!m.canArchive(general))
        m.finish()
        m.archiveSubject(general)
        #expect(m.data.lastSubjectID == m.data.subjects[1].id)
    }
}
