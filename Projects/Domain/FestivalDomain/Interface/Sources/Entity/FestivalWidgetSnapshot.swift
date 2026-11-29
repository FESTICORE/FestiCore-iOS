import Foundation

/// 앱이 실제 축제 데이터에서 만들어 Widget과 공유하는 읽기 전용 화면 스냅샷.
public struct FestivalWidgetSnapshot: Codable, Equatable, Sendable {
  public struct Performance: Codable, Equatable, Sendable {
    public let id: String
    public let artist: String
    public let stageName: String
    public let startsAt: Date
    public let endsAt: Date
    public let isSaved: Bool

    public init(
      id: String,
      artist: String,
      stageName: String,
      startsAt: Date,
      endsAt: Date,
      isSaved: Bool
    ) {
      self.id = id
      self.artist = artist
      self.stageName = stageName
      self.startsAt = startsAt
      self.endsAt = endsAt
      self.isSaved = isSaved
    }
  }

  /// 축제 하루. 위젯이 `DAY N`과 개장 시각(`15:00 개장`)을 보일 때 쓴다.
  public struct Day: Codable, Equatable, Sendable {
    /// 그날 00:00(KST)
    public let date: Date
    public let opensAt: Date?

    public init(
      date: Date,
      opensAt: Date?
    ) {
      self.date = date
      self.opensAt = opensAt
    }
  }

  public let festivalID: String
  public let festivalName: String
  public let firstDay: Date?
  public let lastDay: Date?
  public let updatedAt: Date
  public let hasPack: Bool
  public let performances: [Performance]
  public let leaveAt: Date?
  public let crewName: String?
  /// 축제 일자(날짜순). 이전 버전 스냅샷에는 없다.
  public let days: [Day]?
  /// 고정한 깃발 요약(`호락호락 · 리벳 앞 왼쪽 · 슬램`). 로그인하고 깃발을 고정했을 때만 있다.
  public let pinnedFlagSummary: String?
  /// 크루 위치 요약(`크루 3명 슬램존 · 1명 밥`). 크루에 들어 있을 때만 있다.
  public let crewLocationSummary: String?
  /// 마지막 셔틀 출발 시각과 정류장(`정문 셔틀 정류장`). 이전 버전 스냅샷에는 없다.
  public let lastShuttleAt: Date?
  public let shuttleStopName: String?
  /// 막차 시각과 가까운 역(`킨텍스역`). 이전 버전 스냅샷에는 없다.
  public let lastTrainAt: Date?
  public let trainStationName: String?
  /// 날짜 없는 한국 시각. 비교용 스냅샷에서는 현재 시각으로 날짜를 붙이지 않는다.
  public let lastShuttleClock: String?
  public let lastTrainClock: String?

  public init(
    festivalID: String,
    festivalName: String,
    firstDay: Date?,
    lastDay: Date?,
    updatedAt: Date,
    hasPack: Bool,
    performances: [Performance],
    leaveAt: Date? = nil,
    crewName: String? = nil,
    days: [Day]? = nil,
    pinnedFlagSummary: String? = nil,
    crewLocationSummary: String? = nil,
    lastShuttleAt: Date? = nil,
    shuttleStopName: String? = nil,
    lastTrainAt: Date? = nil,
    trainStationName: String? = nil,
    lastShuttleClock: String? = nil,
    lastTrainClock: String? = nil
  ) {
    self.festivalID = festivalID
    self.festivalName = festivalName
    self.firstDay = firstDay
    self.lastDay = lastDay
    self.updatedAt = updatedAt
    self.hasPack = hasPack
    self.performances = performances
    self.leaveAt = leaveAt
    self.crewName = crewName
    self.days = days
    self.pinnedFlagSummary = pinnedFlagSummary
    self.crewLocationSummary = crewLocationSummary
    self.lastShuttleAt = lastShuttleAt
    self.shuttleStopName = shuttleStopName
    self.lastTrainAt = lastTrainAt
    self.trainStationName = trainStationName
    self.lastShuttleClock = lastShuttleClock
    self.lastTrainClock = lastTrainClock
  }

  public func withUpdatedAt(_ date: Date) -> Self {
    return Self(
      festivalID: festivalID,
      festivalName: festivalName,
      firstDay: firstDay,
      lastDay: lastDay,
      updatedAt: date,
      hasPack: hasPack,
      performances: performances,
      leaveAt: leaveAt,
      crewName: crewName,
      days: days,
      pinnedFlagSummary: pinnedFlagSummary,
      crewLocationSummary: crewLocationSummary,
      lastShuttleAt: lastShuttleAt,
      shuttleStopName: shuttleStopName,
      lastTrainAt: lastTrainAt,
      trainStationName: trainStationName,
      lastShuttleClock: lastShuttleClock,
      lastTrainClock: lastTrainClock
    )
  }
}

public extension FestivalWidgetSnapshot {
  func resolvedShuttleAt(now: Date) -> Date? {
    return lastShuttleAt ?? departureDate(
      lastShuttleClock,
      now: now
    )
  }

  func resolvedTrainAt(now: Date) -> Date? {
    return lastTrainAt ?? departureDate(
      lastTrainClock,
      now: now
    )
  }

  /// 출발 시각과 한국 시각의 운행일 전환 경계에서 위젯을 다시 계산한다.
  func departureTimelineDates(
    from now: Date,
    through horizon: Date
  ) -> [Date] {
    guard horizon > now else { return [] }
    var evaluations: Set<Date> = [now, horizon]
    var boundaries: Set<Date> = []
    let calendar = Self.departureCalendar
    if lastShuttleClock != nil || lastTrainClock != nil {
      var day = calendar.startOfDay(for: now)
      while day <= horizon {
        for hour in [6, 18] {
          if let boundary = calendar.date(
            bySettingHour: hour,
            minute: 0,
            second: 0,
            of: day
          ), boundary > now, boundary <= horizon {
            evaluations.insert(boundary)
            boundaries.insert(boundary)
          }
        }
        guard let nextDay = calendar.date(
          byAdding: .day,
          value: 1,
          to: day
        ), nextDay > day else { break }
        day = nextDay
      }
    }
    for evaluation in evaluations {
      for departure in [resolvedShuttleAt(now: evaluation), resolvedTrainAt(now: evaluation)].compactMap({ $0 })
        where departure > now && departure <= horizon {
        boundaries.insert(departure)
      }
    }
    return boundaries.sorted()
  }
}

private extension FestivalWidgetSnapshot {
  static var departureCalendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .gmt
    return calendar
  }

  static func serviceDay(
    for date: Date,
    calendar: Calendar
  ) -> Date {
    let day = calendar.startOfDay(for: date)
    guard calendar.component(
      .hour,
      from: date
    ) < 6 else { return day }
    return calendar.date(
      byAdding: .day,
      value: -1,
      to: day
    ) ?? day
  }

  func containsServiceDay(
    _ day: Date,
    calendar: Calendar
  ) -> Bool {
    if let days, !days.isEmpty {
      return days.contains { calendar.startOfDay(for: $0.date) == day }
    }
    if !performances.isEmpty {
      return performances.contains { Self.serviceDay(
        for: $0.startsAt,
        calendar: calendar
      ) == day }
    }
    guard let firstDay, let lastDay else { return false }
    return day >= calendar.startOfDay(for: firstDay) && day <= calendar.startOfDay(for: lastDay)
  }

  func departureDate(
    _ clock: String?,
    now: Date
  ) -> Date? {
    guard let clock = clock?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
    let parts = clock.split(
      separator: ":",
      omittingEmptySubsequences: false
    )
    guard parts.count == 2,
          let hour = Int(parts[0]), (0...23).contains(hour),
          let minute = Int(parts[1]), (0...59).contains(minute) else { return nil }
    let calendar = Self.departureCalendar
    let serviceDay = Self.serviceDay(
      for: now,
      calendar: calendar
    )
    guard containsServiceDay(
      serviceDay,
      calendar: calendar
    ) else { return nil }
    let currentHour = calendar.component(
      .hour,
      from: now
    )
    let dayOffset = hour < 6 && (currentHour < 6 || currentHour >= 18) ? 1 : 0
    guard let departureDay = calendar.date(
      byAdding: .day,
      value: dayOffset,
      to: serviceDay
    ) else { return nil }
    return calendar.date(
      bySettingHour: hour,
      minute: minute,
      second: 0,
      of: departureDay
    )
  }
}
