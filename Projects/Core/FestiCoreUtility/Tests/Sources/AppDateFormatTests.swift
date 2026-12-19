import Foundation
import Testing
@testable import FestiCoreUtility

struct AppDateFormatTests {
  @Test func strictSeoulDayParsing() {
    #expect("2026-10-30".date(as: .day) != nil)
    #expect("2026.10.30".date(as: .day) == nil)
    #expect("2026-02-30".date(as: .day) == nil)
    #expect("2026-10-3".date(as: .day) == nil)
  }

  @Test func timeOutputUsesSeoulTimeZoneAnd24HourClock() throws {
    let date = try #require("2026-10-30T03:05:00Z".isoDate)
    #expect(date.formatted(.time) == "12:05")
  }

  @Test func dottedDayUsesSeoulDayAcrossUTCMidnightBoundary() throws {
    let date = try #require("2026-11-03T15:30:00Z".isoDate)
    #expect(date.formatted(.noticeDay) == "2026.11.04")
  }

  @Test func koreanDayFormatsUseSeoulCalendar() throws {
    let date = try #require("2026-10-30".date(as: .day))
    #expect(date.formatted(.festivalDay) == "10/30(금)")
    #expect(date.formatted(.liveBoardDay) == "10.30 (금)")
  }

  @Test func monthDayTimeUsesSeoulTimeZone() throws {
    let date = try #require("2026-10-30T15:05:00Z".isoDate)
    #expect(date.formatted(.monthDayTime) == "10/31 00:05")
  }

  @Test func noticeDayUsesSeoulDateAcrossUTCMidnight() throws {
    let date = try #require("2026-11-03T15:30:00Z".isoDate)
    #expect(date.formatted(.noticeDay) == "2026.11.04")
  }

  @Test func isoParsingKeepsExactMilliseconds() throws {
    let date = try #require("2026-10-20T09:00:01.123Z".isoDate)
    #expect(date.timeIntervalSince1970 == 1_792_486_801.123)
  }

  @Test func isoParsingAcceptsFractionalAndWholeSeconds() {
    #expect("2026-10-30T12:00:00+09:00".isoDate != nil)
    #expect("2026-10-30T12:00:00.250+09:00".isoDate != nil)
    #expect("2026-10-30 12:00:00".isoDate == nil)
  }

  @Test func isoStringWritesSeoulOffsetWithMilliseconds() throws {
    let date = try #require("2026-10-30T03:05:00.123Z".isoDate)
    #expect(date.isoString == "2026-10-30T12:05:00.123+09:00")
  }
}
