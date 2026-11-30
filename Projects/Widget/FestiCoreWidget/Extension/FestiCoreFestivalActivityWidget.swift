import FestiCoreDesignKit
import ActivityKit
import FestiCoreUtility
import FestiCoreLiveActivity
import SwiftUI
import WidgetKit

struct FestiCoreFestivalActivityWidget: Widget {
  var body: some WidgetConfiguration {
    return ActivityConfiguration(for: FestiCoreFestivalActivityAttributes.self) { context in
      lockScreenCard(
        festivalID: context.attributes.festivalID,
        festivalName: context.attributes.festivalName,
        state: context.state,
        isStale: context.isStale
      )
      .activityBackgroundTint(WidgetPalette.black)
      .activitySystemActionForegroundColor(FestiCoreSemanticColor.staticLime.color)
    } dynamicIsland: { context in
      // 잠금 화면 카드와 같은 규칙: 라임 강조, Bagel 헤드라인, 다음 내 일정과 남은 시간.
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          islandPhase(
            festivalID: context.attributes.festivalID,
            state: context.state,
            isStale: context.isStale
          )
        }
        DynamicIslandExpandedRegion(.trailing) {
          islandCrew(for: context.state)
        }
        DynamicIslandExpandedRegion(.bottom) {
          islandBottom(
            festivalID: context.attributes.festivalID,
            state: context.state,
            isStale: context.isStale
          )
        }
      } compactLeading: {
        Text(headline(
          for: context.state,
          festivalID: context.attributes.festivalID,
          isStale: context.isStale
        ))
          .font(WidgetFont.bagel(13))
          .foregroundStyle(FestiCoreSemanticColor.staticLime.color)
          .lineLimit(1)
          .frame(
            maxWidth: Metric.compactLeadingWidth,
            alignment: .leading
          )
      } compactTrailing: {
        islandCompactTrailing(
          festivalID: context.attributes.festivalID,
          state: context.state
        )
      } minimal: {
        Image(systemName: "music.note")
          .font(.pretendardFontFamily(
            family: .Bold,
            size: 11
          ))
          .foregroundStyle(WidgetPalette.black)
          .frame(
            width: Metric.minimalSize,
            height: Metric.minimalSize
          )
          .background(
            FestiCoreSemanticColor.staticLime.color,
            in: Circle()
          )
      }
      .keylineTint(FestiCoreSemanticColor.staticLime.color)
    }
  }
}

private extension FestiCoreFestivalActivityWidget {
  @ViewBuilder
  func lockScreenCard(
    festivalID: String,
    festivalName: String,
    state: FestiCoreFestivalActivityAttributes.ContentState,
    isStale: Bool
  ) -> some View {
    VStack(spacing: 0) {
      nowPlayingPanel(
        festivalID: festivalID,
        festivalName: festivalName,
        state: state,
        isStale: isStale
      )
        .frame(
          maxWidth: .infinity,
          minHeight: 108,
          maxHeight: 108
        )
        .background(FestiCoreSemanticColor.staticLime.color)
        .overlay(alignment: .topTrailing) {
          lockScreenSparkles
        }
      nextPanel(
        festivalID: festivalID,
        state: state,
        isStale: isStale
      )
        .frame(
          maxWidth: .infinity,
          minHeight: 48,
          maxHeight: 48
        )
        .background(WidgetPalette.black)
    }
    .frame(maxWidth: .infinity)
    .clipShape(RoundedRectangle(
      cornerRadius: FestiCoreRadius.r24,
      style: .continuous
    ))
    .environment(
      \.colorScheme,
      .dark
    )
  }

  @ViewBuilder
  func nowPlayingPanel(
    festivalID: String,
    festivalName: String,
    state: FestiCoreFestivalActivityAttributes.ContentState,
    isStale: Bool
  ) -> some View {
    VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.marginM4
    ) {
      HStack(alignment: .firstTextBaseline) {
        // Figma: "NOW PLAYING · 리벳 스테이지"처럼 단계와 무대를 한 줄에 둔다.
        Text(eyebrow(
          for: state,
          festivalID: festivalID,
          festivalName: festivalName,
          isStale: isStale
        ))
          .font(.pretendardFontFamily(
            family: .Bold,
            size: 9
          ))
          .tracking(0.9)
          .lineLimit(1)
        Spacer(minLength: FestiCoreSpacing.marginM4)
      }
      .padding(
        .trailing,
        Metric.eyebrowSparkleClearance
      )
      Text(headline(
        for: state,
        festivalID: festivalID,
        isStale: false
      ))
        .font(WidgetFont.bagel(34))
        .rotationEffect(.degrees(-3))
        .opacity(isStale ? 0.4 : 1)
        .minimumScaleFactor(0.7)
        .lineLimit(1)
        .padding(
          .trailing,
          Metric.headlineSparkleClearance
        )
      companionLines(
        for: state,
        festivalID: festivalID
      )
    }
    .foregroundStyle(WidgetPalette.black)
    // Figma Lock Live Activity: 글자·카운트다운 좌우 16
    .padding(
      .horizontal,
      FestiCoreSpacing.paddingP16
    )
    .frame(
      maxWidth: .infinity,
      alignment: .leading
    )
  }

  var lockScreenSparkles: some View {
    ZStack(alignment: .topTrailing) {
      WidgetSparkle()
        .fill(WidgetPalette.black)
        .frame(
          width: Metric.largeSparkleSize,
          height: Metric.largeSparkleSize
        )
        .padding(
          .top,
          FestiCoreSpacing.paddingP12
        )
        .padding(
          .trailing,
          FestiCoreSpacing.paddingP16
        )
      WidgetSparkle()
        .fill(WidgetPalette.black)
        .frame(
          width: Metric.smallSparkleSize,
          height: Metric.smallSparkleSize
        )
        .padding(
          .top,
          Metric.smallSparkleTop
        )
        .padding(
          .trailing,
          Metric.smallSparkleTrailing
        )
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  @ViewBuilder
  func nextPanel(
    festivalID: String,
    state: FestiCoreFestivalActivityAttributes.ContentState,
    isStale: Bool
  ) -> some View {
    HStack(
      alignment: .center,
      spacing: FestiCoreSpacing.marginM8
    ) {
      VStack(
        alignment: .leading,
        spacing: FestiCoreSpacing.marginM2
      ) {
        // Figma Lock Live Activity: '다음 내 일정'은 Static Alpha/White 60
        Text(nextLabel(
          for: state,
          festivalID: festivalID
        ))
          .font(.pretendardFontFamily(
            family: .Medium,
            size: 10
          ))
          .foregroundStyle(FestiCoreSemanticColor.staticalphaWhite60.color)
        nextSchedule(
          for: state,
          festivalID: festivalID
        )
      }
      Spacer(minLength: FestiCoreSpacing.marginM4)
      nextCountdown(
        for: state,
        festivalID: festivalID,
        size: 24
      )
    }
    // Figma Lock Live Activity: 글자·카운트다운 좌우 16
    .padding(
      .horizontal,
      FestiCoreSpacing.paddingP16
    )
  }

  @ViewBuilder
  func nextSchedule(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String
  ) -> some View {
    if let ride = homeRide(
      for: state,
      festivalID: festivalID
    ) {
      Text(ride.detail)
        .font(.pretendardFontFamily(
          family: .Bold,
          size: 13
        ))
        .foregroundStyle(FestiCoreSemanticColor.staticWhite.color)
        .lineLimit(1)
    } else if let next = resolvedNextMine(
      for: state,
      festivalID: festivalID
    ) {
      Text(nextScheduleText(
        next,
        festivalID: festivalID
      ))
        .font(.pretendardFontFamily(
          family: .Bold,
          size: 13
        ))
        .foregroundStyle(FestiCoreSemanticColor.staticWhite.color)
        .lineLimit(1)
    } else {
      Text(state.phase == .finished ? "축제가 종료됐어요" : "저장한 공연이 없어요")
        .font(.pretendardFontFamily(
          family: .Bold,
          size: 13
        ))
        .foregroundStyle(FestiCoreSemanticColor.staticWhite.color)
        .lineLimit(1)
    }
  }

  @ViewBuilder
  func islandPhase(
    festivalID: String,
    state: FestiCoreFestivalActivityAttributes.ContentState,
    isStale: Bool
  ) -> some View {
    VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.marginM2
    ) {
      Text(islandPhaseLabel(
        for: state,
        festivalID: festivalID,
        isStale: isStale
      ))
        .font(.pretendardFontFamily(
          family: .Bold,
          size: 9
        ))
        .tracking(0.9)
        .foregroundStyle(FestiCoreSemanticColor.staticLime.color)
      if let stage = currentStageName(
        for: state,
        festivalID: festivalID
      ) {
        Text(stage)
          .font(.pretendardFontFamily(
            family: .Medium,
            size: 11
          ))
          .foregroundStyle(FestiCoreSemanticColor.staticWhite.color.opacity(0.7))
          .lineLimit(1)
      }
    }
    .padding(
      .leading,
      FestiCoreSpacing.marginM4
    )
  }

  /// Figma: 제목 아래에 "호락호락 · 슬램"(고정 깃발)과 "크루 4명 · 3명 현장"(크루)을 나란히 둔다.
  /// 오늘 공연이 끝났으면 "조심히 들어가요 · 내일 15:00 개장" 한 줄만 둔다.
  @ViewBuilder
  func companionLines(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String
  ) -> some View {
    if let status = dayStatus(
      for: state,
      festivalID: festivalID
    ), status.isFinished {
      companionLabel(
        goodbyeText(status.next),
        icon: .circleCheck16
      )
    } else {
      pinnedAndCrewLines(for: state)
    }
  }

  @ViewBuilder
  func pinnedAndCrewLines(for state: FestiCoreFestivalActivityAttributes.ContentState) -> some View {
    let flag = FestivalActivityWidgetContent.pinnedFlagText(state.pinnedFlag)
    let crew = FestivalActivityWidgetContent.crewText(state.crewSummary)
    if flag != nil || crew != nil {
      HStack(spacing: FestiCoreSpacing.marginM12) {
        if let flag {
          companionLabel(
            flag,
            icon: .flag16
          )
        }
        if let crew {
          companionLabel(
            crew,
            icon: .users24
          )
        }
      }
    }
  }

  func companionLabel(
    _ text: String,
    icon: ImageAsset
  ) -> some View {
    return HStack(spacing: FestiCoreSpacing.marginM4) {
      // Figma Lock Live Activity: 아이콘 세트 flag·users 14pt
      Image(asset: icon)
        .renderingMode(.template)
        .resizable()
        .frame(
          width: 14,
          height: 14
        )
        .accessibilityHidden(true)
      Text(text)
        .font(.pretendardFontFamily(
          family: .Medium,
          size: 11
        ))
        .lineLimit(1)
    }
    // Figma Lock Live Activity: 깃발·크루 줄의 아이콘과 글자는 Static Alpha/Black 60
    .foregroundStyle(FestiCoreSemanticColor.staticalphaBlack60.color)
  }

  @ViewBuilder
  func islandCrew(for state: FestiCoreFestivalActivityAttributes.ContentState) -> some View {
    if state.pinnedFlag != nil || state.crewSummary != nil {
      HStack(spacing: FestiCoreSpacing.marginM2) {
        Image(systemName: "star.fill")
          .font(.pretendardFontFamily(
            family: .Bold,
            size: 10
          ))
        Text(state.crewSummary?.name ?? "내 깃발")
          .font(.pretendardFontFamily(
            family: .Medium,
            size: 10
          ))
          .lineLimit(1)
      }
      .foregroundStyle(FestiCoreSemanticColor.staticLime.color)
      .padding(
        .trailing,
        FestiCoreSpacing.marginM4
      )
    }
  }

  @ViewBuilder
  func islandBottom(
    festivalID: String,
    state: FestiCoreFestivalActivityAttributes.ContentState,
    isStale: Bool
  ) -> some View {
    VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.marginM8
    ) {
      Text(headline(
        for: state,
        festivalID: festivalID,
        isStale: false
      ))
        .font(WidgetFont.bagel(28))
        .foregroundStyle(FestiCoreSemanticColor.staticLime.color)
        .rotationEffect(.degrees(-3))
        .opacity(isStale ? 0.4 : 1)
        .minimumScaleFactor(0.7)
        .lineLimit(1)
      HStack(
        alignment: .center,
        spacing: FestiCoreSpacing.marginM8
      ) {
        VStack(
          alignment: .leading,
          spacing: FestiCoreSpacing.marginM2
        ) {
          Text(nextLabel(
            for: state,
            festivalID: festivalID
          ))
            .font(.pretendardFontFamily(
              family: .Medium,
              size: 10
            ))
            .foregroundStyle(FestiCoreSemanticColor.staticWhite.color.opacity(0.7))
          nextSchedule(
            for: state,
            festivalID: festivalID
          )
        }
        Spacer(minLength: FestiCoreSpacing.marginM4)
        nextCountdown(
          for: state,
          festivalID: festivalID,
          size: 20
        )
      }
    }
    .frame(
      maxWidth: .infinity,
      alignment: .leading
    )
    .padding(
      .horizontal,
      FestiCoreSpacing.marginM4
    )
  }

  @ViewBuilder
  func islandCompactTrailing(
    festivalID: String,
    state: FestiCoreFestivalActivityAttributes.ContentState
  ) -> some View {
    if let next = resolvedNextMine(
      for: state,
      festivalID: festivalID
    ), let start = performanceDate(next.startsAt), start > .now {
      // 좁은 영역이라 다음 내 일정까지 남은 시간을 타이머로 줄여 보인다.
      Text(
        start,
        style: .timer
      )
        .font(WidgetFont.bagel(13))
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
        .foregroundStyle(FestiCoreSemanticColor.staticLime.color)
        .frame(
          maxWidth: Metric.compactTrailingWidth,
          alignment: .trailing
        )
    } else {
      Text(shortStatusText(for: state))
        .font(.pretendardFontFamily(
          family: .Bold,
          size: 12
        ))
        .foregroundStyle(FestiCoreSemanticColor.staticLime.color)
    }
  }

  @ViewBuilder
  func nextCountdown(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String,
    size: CGFloat
  ) -> some View {
    if let start = countdownTarget(
      for: state,
      festivalID: festivalID
    ) {
      // Figma: "12분 후". 시스템이 분 단위로 갱신하는 상대 표기를 쓴다.
      Text(
        .currentDate,
        format: .reference(
          to: start,
          allowedFields: [.hour, .minute]
        )
      )
        .font(WidgetFont.bagel(size))
        .minimumScaleFactor(0.65)
        .lineLimit(1)
        .foregroundStyle(FestiCoreSemanticColor.staticLime.color)
    }
  }

  /// Figma Live Activity 종료 1시간 전은 마지막 셔틀(없으면 막차)까지, 그 밖에는 다음 내 일정까지 센다.
  func countdownTarget(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String
  ) -> Date? {
    if let ride = homeRide(
      for: state,
      festivalID: festivalID
    ) {
      return ride.target
    }
    return resolvedNextMine(
      for: state,
      festivalID: festivalID
    ).flatMap { performanceDate($0.startsAt) }
  }

  /// Figma Live Activity 종료 1시간 전 하단: `마지막 셔틀` · `정문 23:40 · 막차 23:52`. 셔틀·막차가 없거나 지났으면 nil.
  func homeRide(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String
  ) -> FestivalActivityWidgetContent.HomeRide? {
    guard state.phase == .ongoing, let end = state.endDate,
          end > .now, end.timeIntervalSinceNow <= 3600 else { return nil }
    return FestivalActivityWidgetContent.homeRide(
      snapshot: FestivalWidgetStore.load(),
      festivalID: festivalID,
      now: .now,
      calendar: AppDateFormat.calendar
    )
  }

  /// 서버 payload에 다음 내 일정이 없으면 앱과 공유한 저장 일정으로 채운다(앱이 빈 일정을 확인했으면 채우지 않는다).
  func resolvedNextMine(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String
  ) -> FestiCoreFestivalActivityAttributes.ContentState.NextMine? {
    return FestivalActivityWidgetContent.resolvedNextMine(
      state: state,
      snapshot: FestivalWidgetStore.load(),
      festivalID: festivalID,
      now: .now
    )
  }

  func phaseLabel(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    isStale: Bool
  ) -> String {
    if isStale { return "오래된 정보" }
    switch state.phase {
    case .upcoming: return "UP NEXT"
    case .ongoing: return state.nowStages.isEmpty ? "UP NEXT" : "NOW PLAYING"
    case .finished: return "SEE YOU"
    }
  }

  func currentStageName(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String
  ) -> String? {
    return state.nowStages.first.flatMap { stage in
      return stage.stageName ?? stageName(
        for: stage.setId,
        festivalID: festivalID
      )
    }
  }

  func headline(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String,
    isStale: Bool
  ) -> String {
    if isStale { return "정보를 확인해 주세요" }
    if state.phase == .ongoing, let end = state.endDate,
       end > .now, end.timeIntervalSinceNow <= 3600 { return "귀가 준비!" }
    if let current = state.nowStages.first { return current.artist }
    if let status = dayStatus(
      for: state,
      festivalID: festivalID
    ) {
      // Figma Live Activity 공연 전 `15:00 개장`, 종료 후 `오늘 끝!`
      guard let opensAt = status.opensAt else { return "오늘 끝!" }
      return "\(opensAt.formatted(.time)) 개장"
    }
    switch state.phase {
    case .upcoming:
      // startDate는 첫날 00:00이라 시각 대신 첫날 개장을 보인다.
      if let opening = FestivalActivityWidgetContent.firstOpening(
        snapshot: FestivalWidgetStore.load(),
        festivalID: festivalID,
        now: .now,
        calendar: AppDateFormat.calendar
      ) {
        return openingText(opening)
      }
      return "\(state.startDate.formatted(.festivalDay)) 개막"
    case .ongoing: return "다음 공연 준비 중"
    case .finished: return "오늘 끝!"
    }
  }

  func dayStatus(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String
  ) -> FestivalActivityWidgetContent.DayStatus? {
    return FestivalActivityWidgetContent.dayStatus(
      state: state,
      snapshot: FestivalWidgetStore.load(),
      festivalID: festivalID,
      now: .now,
      calendar: AppDateFormat.calendar
    )
  }

  /// Figma Live Activity: 공연 전 `{축제} · DAY 1`, 종료 후 `{축제} · DAY 1 끝`, 공연 중 `NOW PLAYING · {무대}`.
  func eyebrow(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String,
    festivalName: String,
    isStale: Bool
  ) -> String {
    if !isStale, let day = dayLabel(
      for: state,
      festivalID: festivalID
    ) {
      return "\(festivalName) · \(day)"
    }
    return [
      phaseLabel(
        for: state,
        isStale: isStale
      ),
      currentStageName(
        for: state,
        festivalID: festivalID
      )
    ]
      .compactMap { $0 }
      .joined(separator: " · ")
  }

  func islandPhaseLabel(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String,
    isStale: Bool
  ) -> String {
    if !isStale, let day = dayLabel(
      for: state,
      festivalID: festivalID
    ) {
      return day
    }
    return phaseLabel(
      for: state,
      isStale: isStale
    )
  }

  /// `DAY 1` 또는 `DAY 1 끝`
  func dayLabel(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String
  ) -> String? {
    guard let status = dayStatus(
      for: state,
      festivalID: festivalID
    ) else { return nil }
    return status.isFinished ? "DAY \(status.day) 끝" : "DAY \(status.day)"
  }

  /// Figma Live Activity: 공연 전 `첫 내 일정`, 종료 1시간 전 `마지막 셔틀`, 종료 후 `내일 첫 내 일정`.
  func nextLabel(
    for state: FestiCoreFestivalActivityAttributes.ContentState,
    festivalID: String
  ) -> String {
    if let ride = homeRide(
      for: state,
      festivalID: festivalID
    ) {
      return ride.label
    }
    guard let status = dayStatus(
      for: state,
      festivalID: festivalID
    ) else { return "다음 내 일정" }
    if !status.isFinished { return "첫 내 일정" }
    return status.next?.isTomorrow == true ? "내일 첫 내 일정" : "다음 내 일정"
  }

  /// `조심히 들어가요 · 내일 15:00 개장`. 다음 행사일이 내일이 아니면 날짜를, 없으면 인사만 둔다.
  func goodbyeText(_ next: FestivalActivityWidgetContent.NextOpening?) -> String {
    guard let next else { return "조심히 들어가요" }
    return "조심히 들어가요 · \(openingText(next))"
  }

  /// `내일 15:00 개장`, 내일이 아니면 `11/21(토) 15:00 개장`.
  func openingText(_ opening: FestivalActivityWidgetContent.NextOpening) -> String {
    let day = opening.isTomorrow ? "내일" : opening.date.formatted(.festivalDay)
    return "\(day) \(opening.opensAt.formatted(.time)) 개장"
  }

  func shortStatusText(for state: FestiCoreFestivalActivityAttributes.ContentState) -> String {
    switch state.phase {
    case .upcoming: return "예정"
    case .ongoing: return "진행"
    case .finished: return "종료"
    }
  }

  func stageName(
    for setID: String,
    festivalID: String
  ) -> String? {
    guard let snapshot = FestivalWidgetStore.load(), snapshot.festivalID == festivalID else { return nil }
    return snapshot.performances.first { $0.id == setID }?.stageName
  }

  func performanceDate(_ value: String) -> Date? {
    return value.isoDate
  }

  /// "아티스트 · 무대 21:22" 형식의 다음 내 일정 문구.
  func nextScheduleText(
    _ next: FestiCoreFestivalActivityAttributes.ContentState.NextMine,
    festivalID: String
  ) -> String {
    let stage = next.stageName ?? stageName(
      for: next.setId,
      festivalID: festivalID
    )
    let time = performanceDate(next.startsAt).map { Self.clockFormatter.string(from: $0) }
    let place = [stage, time]
      .compactMap { $0 }
      .joined(separator: " ")
    return [next.artist, place.isEmpty ? nil : place]
      .compactMap { $0 }
      .joined(separator: " · ")
  }

  static let clockFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "HH:mm"
    return formatter
  }()
}

private extension FestiCoreFestivalActivityWidget {
  enum Metric {
    static let largeSparkleSize: CGFloat = 24
    static let smallSparkleSize: CGFloat = 10
    static let smallSparkleTop: CGFloat = 40
    static let smallSparkleTrailing: CGFloat = 44
    static let eyebrowSparkleClearance = largeSparkleSize + FestiCoreSpacing.marginM4
    static let headlineSparkleClearance =
      smallSparkleTrailing + smallSparkleSize + FestiCoreSpacing.marginM4 - FestiCoreSpacing.paddingP16
    static let compactLeadingWidth: CGFloat = 72
    static let compactTrailingWidth: CGFloat = 56
    static let minimalSize: CGFloat = 22
  }
}
