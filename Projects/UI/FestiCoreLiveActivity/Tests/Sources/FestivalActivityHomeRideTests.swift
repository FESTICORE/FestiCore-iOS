import FestivalDomainInterface
import Foundation
import Testing
@testable import FestiCoreLiveActivity

/// Figma Widget·Live Activity 종료 1시간 전 `마지막 셔틀  정문 23:40 · 막차 23:52` 판정.
struct FestivalActivityHomeRideTests {
  @Test func shuttleAndTrainTodayShowStopAndBothTimes() throws {
    let ride = try #require(FestivalActivityWidgetContent.homeRide(
      snapshot: try Self.snapshot(),
      festivalID: "festival",
      now: try Self.date("2026-11-21T22:58:00+09:00"),
      calendar: Self.calendar
    ))

    #expect(ride.label == "마지막 셔틀")
    #expect(ride.detail == "정문 23:40 · 막차 23:52")
    #expect(ride.target == (try Self.date("2026-11-21T23:40:00+09:00")))
    #expect(ride.trainStationName == "킨텍스역")
    // Figma Widget Small Bar `셔틀 23:40`, Lock Screen 사각형 `정문 · 막차 23:52`
    #expect(ride.shortText == "셔틀 23:40")
    #expect(ride.accessoryDetail == "정문 · 막차 23:52")
  }

  @Test func trainAfterMidnightStillShows() throws {
    let ride = try #require(FestivalActivityWidgetContent.homeRide(
      snapshot: try Self.snapshot(
        lastShuttleAt: "2026-11-21T23:40:00+09:00",
        lastTrainAt: "2026-11-22T00:20:00+09:00"
      ),
      festivalID: "festival",
      now: try Self.date("2026-11-21T23:45:00+09:00"),
      calendar: Self.calendar
    ))

    #expect(ride.label == "막차")
    #expect(ride.detail == "00:20 킨텍스역")
    #expect(ride.shortText == "막차 00:20")
    #expect(ride.target == (try Self.date("2026-11-22T00:20:00+09:00")))
  }

  @Test func departedShuttleLeavesTrainWithStation() throws {
    let ride = try #require(FestivalActivityWidgetContent.homeRide(
      snapshot: try Self.snapshot(),
      festivalID: "festival",
      now: try Self.date("2026-11-21T23:45:00+09:00"),
      calendar: Self.calendar
    ))

    #expect(ride.shuttleAt == nil)
    #expect(ride.label == "막차")
    #expect(ride.detail == "23:52 킨텍스역")
    #expect(ride.shortText == "막차 23:52")
    #expect(ride.accessoryDetail == "23:52 킨텍스역")
    #expect(ride.target == (try Self.date("2026-11-21T23:52:00+09:00")))
  }

  @Test func missingStopAndStationShowTimesOnly() throws {
    let ride = try #require(FestivalActivityWidgetContent.homeRide(
      snapshot: try Self.snapshot(
        shuttleStopName: " ",
        trainStationName: nil
      ),
      festivalID: "festival",
      now: try Self.date("2026-11-21T22:58:00+09:00"),
      calendar: Self.calendar
    ))

    #expect(ride.detail == "23:40 · 막차 23:52")
    #expect(ride.accessoryDetail == "막차 23:52")
  }

  @Test func departedOrOtherDayOrOtherFestivalHasNoRide() throws {
    let snapshot = try Self.snapshot()
    // 둘 다 떠났다.
    #expect(FestivalActivityWidgetContent.homeRide(
      snapshot: snapshot,
      festivalID: "festival",
      now: try Self.date("2026-11-21T23:55:00+09:00"),
      calendar: Self.calendar
    ) == nil)
    // 12시간보다 먼 다음 날 시각은 전날 안내로 보이지 않는다.
    #expect(FestivalActivityWidgetContent.homeRide(
      snapshot: snapshot,
      festivalID: "festival",
      now: try Self.date("2026-11-20T22:58:00+09:00"),
      calendar: Self.calendar
    ) == nil)
    #expect(FestivalActivityWidgetContent.homeRide(
      snapshot: snapshot,
      festivalID: "other",
      now: try Self.date("2026-11-21T22:58:00+09:00"),
      calendar: Self.calendar
    ) == nil)
    #expect(FestivalActivityWidgetContent.homeRide(
      snapshot: try Self.snapshot(
        lastShuttleAt: nil,
        lastTrainAt: nil
      ),
      festivalID: "festival",
      now: try Self.date("2026-11-21T22:58:00+09:00"),
      calendar: Self.calendar
    ) == nil)
  }

  @Test func rawClocksResolveEachFestivalDayAndAfterMidnight() throws {
    let snapshot = try Self.clockSnapshot()
    for day in [21, 22] {
      let now = try Self.date("2026-11-\(day)T22:58:00+09:00")
      #expect(snapshot.resolvedShuttleAt(now: now) == (try Self.date("2026-11-\(day)T23:40:00+09:00")))
      #expect(snapshot.resolvedTrainAt(now: now) == (try Self.date("2026-11-\(day + 1)T00:20:00+09:00")))
    }
    let midnight = try Self.date("2026-11-23T00:05:00+09:00")
    let ride = try #require(FestivalActivityWidgetContent.homeRide(
      snapshot: snapshot,
      festivalID: "festival",
      now: midnight,
      calendar: Self.calendar
    ))
    #expect(ride.label == "막차")
    #expect(ride.detail == "00:20 킨텍스역")
    #expect(snapshot.resolvedShuttleAt(now: midnight) == (try Self.date("2026-11-22T23:40:00+09:00")))
    #expect(snapshot.resolvedTrainAt(now: try Self.date("2026-11-23T20:00:00+09:00")) == nil)
  }

  @Test func earlyClockRollsOnlyAtEveningAndTimelineIncludesRollover() throws {
    let snapshot = try Self.clockSnapshot(train: "01:00")
    let afternoon = try Self.date("2026-11-21T16:30:00+09:00")
    #expect(snapshot.resolvedTrainAt(now: afternoon) == (try Self.date("2026-11-21T01:00:00+09:00")))
    #expect(snapshot.resolvedTrainAt(now: try Self.date("2026-11-21T18:30:00+09:00")) == (try Self.date("2026-11-22T01:00:00+09:00")))
    let trainOnly = try Self.clockSnapshot(
      shuttle: nil,
      train: "01:00"
    )
    #expect(FestivalActivityWidgetContent.homeRide(
      snapshot: trainOnly,
      festivalID: "festival",
      now: afternoon,
      calendar: Self.calendar
    ) == nil)
    #expect(trainOnly.departureTimelineDates(
      from: try Self.date("2026-11-21T17:30:00+09:00"),
      through: try Self.date("2026-11-21T18:30:00+09:00")
    ) == [try Self.date("2026-11-21T18:00:00+09:00")])
  }

  @Test func timelineResolvesDeparturesOnBothSidesOfServiceCutoff() throws {
    let snapshot = try Self.clockSnapshot(
      shuttle: "06:10",
      train: "06:10"
    )
    let now = try Self.date("2026-11-22T05:30:00+09:00")
    #expect(snapshot.resolvedShuttleAt(now: now) == (try Self.date("2026-11-21T06:10:00+09:00")))
    #expect(snapshot.departureTimelineDates(
      from: now,
      through: try Self.date("2026-11-22T06:30:00+09:00")
    ) == [
      try Self.date("2026-11-22T06:00:00+09:00"),
      try Self.date("2026-11-22T06:10:00+09:00"),
    ])
    #expect(snapshot.departureTimelineDates(
      from: now,
      through: now
    ).isEmpty)
  }

  @Test func clockValidationTrimmingAndISODatePriority() throws {
    let now = try Self.date("2026-11-21T08:00:00+09:00")
    for invalid in ["", "25:00", "12:60", "text", "12:20:30", ":12"] {
      let snapshot = try Self.clockSnapshot(shuttle: invalid)
      #expect(snapshot.resolvedShuttleAt(now: now) == nil)
    }
    let padded = try Self.clockSnapshot(shuttle: " 9:5 ")
    #expect(padded.resolvedShuttleAt(now: now) == (try Self.date("2026-11-21T09:05:00+09:00")))
    let iso = try Self.snapshot()
    #expect(iso.resolvedShuttleAt(now: now) == iso.lastShuttleAt)
    let outsideFestival = try Self.date("2027-01-01T00:00:00+09:00")
    #expect(iso.resolvedShuttleAt(now: outsideFestival) == iso.lastShuttleAt)
  }

  @Test func rawClockRequiresAuthoritativeFestivalDayEvidence() throws {
    let now = try Self.date("2026-11-21T20:00:00+09:00")
    let unknown = try Self.clockSnapshot(
      firstDay: nil,
      lastDay: nil
    )
    #expect(unknown.resolvedShuttleAt(now: now) == nil)
    let explicitDays = try Self.clockSnapshot(days: [.init(
      date: try Self.date("2026-11-22T00:00:00+09:00"),
      opensAt: nil
    )])
    #expect(explicitDays.resolvedShuttleAt(now: now) == nil)
    let latePerformance = FestivalWidgetSnapshot.Performance(
      id: "last",
      artist: "가수",
      stageName: "메인",
      startsAt: try Self.date("2026-11-22T00:30:00+09:00"),
      endsAt: try Self.date("2026-11-22T01:30:00+09:00"),
      isSaved: true
    )
    let performanceDays = try Self.clockSnapshot(
      firstDay: nil,
      lastDay: nil,
      performances: [latePerformance]
    )
    #expect(performanceDays.resolvedShuttleAt(now: now) != nil)
    #expect(performanceDays.resolvedShuttleAt(now: try Self.date("2026-11-22T20:00:00+09:00")) == nil)
  }
}

private extension FestivalActivityHomeRideTests {
  static var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .gmt
    return calendar
  }

  static func date(_ value: String) throws -> Date {
    return try #require(ISO8601DateFormatter().date(from: value))
  }

  static func snapshot(
    lastShuttleAt: String? = "2026-11-21T23:40:00+09:00",
    shuttleStopName: String? = "정문",
    lastTrainAt: String? = "2026-11-21T23:52:00+09:00",
    trainStationName: String? = "킨텍스역"
  ) throws -> FestivalWidgetSnapshot {
    return FestivalWidgetSnapshot(
      festivalID: "festival",
      festivalName: "축제",
      firstDay: nil,
      lastDay: nil,
      updatedAt: try date("2026-11-21T09:00:00+09:00"),
      hasPack: true,
      performances: [],
      lastShuttleAt: try lastShuttleAt.map(date),
      shuttleStopName: shuttleStopName,
      lastTrainAt: try lastTrainAt.map(date),
      trainStationName: trainStationName
    )
  }
}

private extension FestivalActivityHomeRideTests {
  static func clockSnapshot(
    shuttle: String? = "23:40",
    train: String? = "00:20",
    firstDay: String? = "2026-11-21T00:00:00+09:00",
    lastDay: String? = "2026-11-22T00:00:00+09:00",
    days: [FestivalWidgetSnapshot.Day]? = nil,
    performances: [FestivalWidgetSnapshot.Performance] = []
  ) throws -> FestivalWidgetSnapshot {
    return FestivalWidgetSnapshot(
      festivalID: "festival",
      festivalName: "축제",
      firstDay: try firstDay.map(date),
      lastDay: try lastDay.map(date),
      updatedAt: try date("2026-11-21T09:00:00+09:00"),
      hasPack: true,
      performances: performances,
      days: days,
      shuttleStopName: "정문",
      trainStationName: "킨텍스역",
      lastShuttleClock: shuttle,
      lastTrainClock: train
    )
  }
}
