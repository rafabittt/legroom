import Foundation
import Testing

@Suite("When Legroom asks for a GitHub star")
struct StarPromptScheduleTests {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }()
    private func day(_ d: Int, hour: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 1, day: d, hour: hour))!
    }
    private func due(last: Date?, times: Int, now: Date) -> Bool {
        StarPromptSchedule.isDue(firstSeen: day(1), lastShown: last, timesShown: times, now: now, calendar: calendar)
    }

    @Test("Not on the first day, then once")
    func firstDays() {
        #expect(!due(last: nil, times: 0, now: day(1, hour: 23)))
        #expect(due(last: nil, times: 0, now: day(2)))
    }

    @Test("Not Now waits 30 days")
    func thirtyDays() {
        #expect(!due(last: day(2), times: 1, now: day(31)))
        #expect(!due(last: day(2), times: 1, now: day(32, hour: 9)))
        #expect(due(last: day(2), times: 1, now: day(32)))
    }

    @Test("Three times in all")
    func threeTimes() {
        #expect(due(last: day(40), times: 2, now: day(100)))
        #expect(!due(last: day(40), times: 3, now: day(400)))
    }

    @Test("Earlier versions didn't count: assumes the most they can have asked")
    func earlierVersions() {
        func times(_ saved: Int?, _ first: Date?, _ last: Date?) -> Int {
            StarPromptSchedule.timesShown(saved: saved, firstSeen: first, lastShown: last, calendar: calendar)
        }
        #expect(times(nil, day(1), nil) == 0)
        #expect(times(nil, day(1), day(2)) == 1)
        #expect(times(nil, day(1), day(6)) == 5)
        #expect(times(2, day(1), day(60)) == 2)
    }
}
