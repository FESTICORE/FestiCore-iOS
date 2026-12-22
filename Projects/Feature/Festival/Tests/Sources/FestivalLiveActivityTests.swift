import Clocks
import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreStorageInterface
import FestivalDomainInterface
import Foundation
import Testing
import UIKit
@testable import Festival

struct HomeLiveActivityTests {
  @Test @MainActor func autoStartOffDoesNotStartLiveActivity() async {
    @Shared(.liveActivityAutoStart) var isAutoStartOn
    $isAutoStartOn.withLock { $0 = false }
    let now = ISO8601DateFormatter().date(from: "2026-10-29T08:00:00Z")!
    let starts = LockIsolated(0)
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.catalog = [festival(id: "festival")]
    state.selectedPack = savedPerformancePack()
    state.hasSession = true
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["saved-set"]
    )
    state.liveActivity.isReady = true
    state.liveActivity.now = now
    state.hasStarted = true
    let store = TestStore(initialState: state) { FestivalFeature() } withDependencies: {
      $0.useServiceBackedFestivalUseCases()
      $0.date.now = now
      $0.continuousClock = TestClock()
      $0.festivalLiveActivityClient = .init(
        activities: { [] },
        changes: { AsyncStream { $0.finish() } },
        start: { _, _, _, _, _ in
          starts.withValue { $0 += 1 }
          return "automatic-activity"
        },
        update: { _, _, _, _, _, _ in },
        finish: { _, _ in },
        end: { _ in }
      )
    }

    // 마이 > 잠금화면에서 '당일 자동 시작'을 끄면 2시간 전 창 안이어도 자동으로 켜지 않는다.
    store.exhaustivity = .off
    await store.send(.inner(.liveActivityBoundary))
    #expect(starts.value == 0)
    await store.skipInFlightEffects()
  }

  @Test @MainActor func liveBoardBannerFollowsScheduleAndActivity() {
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    #expect(state.liveActivityBanner == nil)
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: []
    )
    #expect(state.liveActivityBanner == .addSchedule)
    #expect(!state.isLiveActivityShowing)
  }

  @Test @MainActor func savedPerformanceStartsAutomaticallyAtTwoHourWindowOnce() async {
    let now = ISO8601DateFormatter().date(from: "2026-10-29T08:00:00Z")!
    let start = ISO8601DateFormatter().date(from: "2026-10-29T09:00:00Z")!
    let end = ISO8601DateFormatter().date(from: "2026-10-30T09:00:00Z")!
    let performanceStart = ISO8601DateFormatter().date(from: "2026-10-29T10:00:00Z")!
    let starts = LockIsolated(0)
    let clock = TestClock()
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.catalog = [festival(id: "festival")]
    state.selectedPack = savedPerformancePack()
    state.hasSession = true
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["saved-set"]
    )
    state.liveActivity.isReady = true
    state.liveActivity.now = now
    state.hasStarted = true
    let store = TestStore(initialState: state) { FestivalFeature() } withDependencies: {
      $0.useServiceBackedFestivalUseCases()
      $0.date.now = now
      $0.continuousClock = clock
      $0.festivalLiveActivityClient = .init(
        activities: { [] },
        changes: { AsyncStream { $0.finish() } },
        start: { _, _, _, _, _ in
          starts.withValue { $0 += 1 }
          return "automatic-activity"
        },
        update: { _, _, _, _, _, _ in },
        finish: { _, _ in },
        end: { _ in }
      )
    }

    await store.send(.inner(.liveActivityBoundary))
    await store.receive(\.inner.autoStartLiveActivity) {
      $0.autoActivityHandledStarts["festival"] = performanceStart
      $0.liveActivity.busyFestivalID = "festival"
      $0.liveActivity.revision = 1
    }
    await store.receive(\.async.startLiveActivity)
    await store.receive(\.inner.liveActivityStarted) {
      $0.liveActivity.busyFestivalID = nil
      $0.liveActivity.revision = 2
      $0.liveActivity.activities["festival"] = .init(
        id: "automatic-activity",
        festivalID: "festival",
        phase: .upcoming,
        startDate: start,
        endDate: end
      )
    }
    #expect(starts.value == 1)
    await store.send(.inner(.liveActivityBoundary))
    #expect(starts.value == 1)
    await store.send(.view(.foregroundChanged(false))) {
      $0.isForeground = false
    }
    await store.receive(\.async.prefetchImages)
    await store.finish()
  }

  /// push-to-start로 이미 생긴 같은 축제 활동이 있으면 자동 시작하지 않고 그 활동을 이어 쓴다.
  @Test @MainActor func pushStartedActivityIsReusedWithoutAutomaticStart() async {
    let now = ISO8601DateFormatter().date(from: "2026-10-29T08:00:00Z")!
    let start = ISO8601DateFormatter().date(from: "2026-10-29T09:00:00Z")!
    let end = ISO8601DateFormatter().date(from: "2026-10-30T09:00:00Z")!
    let pushStarted = FestivalLiveActivityRecord(
      id: "push-activity",
      festivalID: "festival",
      phase: .upcoming,
      startDate: start,
      endDate: end
    )
    let starts = LockIsolated(0)
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.catalog = [festival(id: "festival")]
    state.selectedPack = savedPerformancePack()
    state.hasSession = true
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["saved-set"]
    )
    state.liveActivity.isReady = true
    state.liveActivity.now = now
    state.hasStarted = true
    let store = TestStore(initialState: state) { FestivalFeature() } withDependencies: {
      $0.useServiceBackedFestivalUseCases()
      $0.date.now = now
      $0.continuousClock = TestClock()
      $0.festivalLiveActivityClient = .init(
        activities: { [pushStarted] },
        changes: { AsyncStream { $0.finish() } },
        start: { _, _, _, _, _ in
          starts.withValue { $0 += 1 }
          return "local-activity"
        },
        update: { _, _, _, _, _, _ in },
        finish: { _, _ in },
        end: { _ in }
      )
    }

    await store.send(.inner(.liveActivityChanged))
    await store.receive(\.inner.liveActivitiesLoaded) {
      $0.liveActivity.activities["festival"] = pushStarted
    }
    #expect(starts.value == 0)
    await store.send(.view(.foregroundChanged(false))) {
      $0.isForeground = false
    }
    await store.receive(\.async.prefetchImages)
    await store.finish()
    #expect(starts.value == 0)
  }

  @Test @MainActor func handledPerformanceDoesNotAutoRestart() async {
    let now = ISO8601DateFormatter().date(from: "2026-10-29T08:30:00Z")!
    let performanceStart = ISO8601DateFormatter().date(from: "2026-10-29T10:00:00Z")!
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.catalog = [festival(id: "festival")]
    state.selectedPack = savedPerformancePack()
    state.hasSession = true
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["saved-set"]
    )
    state.liveActivity.isReady = true
    state.liveActivity.now = now
    state.hasStarted = true
    state.autoActivityHandledStarts["festival"] = performanceStart
    let store = TestStore(initialState: state) { FestivalFeature() } withDependencies: {
      $0.useServiceBackedFestivalUseCases()
      $0.date.now = now
      $0.continuousClock = TestClock()
    }

    await store.send(.inner(.liveActivityBoundary))
    await store.send(.view(.foregroundChanged(false))) {
      $0.isForeground = false
    }
    await store.receive(\.async.prefetchImages)
    await store.finish()
  }

  @Test func controlVisibilityRequiresActiveActivityOrValidSavedPerformance() throws {
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.catalog = [festival(id: "festival")]
    state.selectedPack = try JSONDecoder().decode(
      FestivalPackDocument.self,
      from: Data(#"""
      {"id":"festival","timetable":[
        {"id":"valid","startsAt":"2026-10-29T09:00:00Z","endsAt":"2026-10-29T10:00:00Z"},
        {"id":"invalid","startsAt":"2026-10-29T10:00:00Z","endsAt":"2026-10-29T09:00:00Z"}
      ]}
      """#.utf8))
    #expect(!state.showsLiveActivityControl)
    state.mySchedule = .init(
      festivalID: "other",
      setIDs: ["valid"]
    )
    #expect(!state.showsLiveActivityControl)
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["invalid"]
    )
    #expect(!state.showsLiveActivityControl)
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["valid"]
    )
    #expect(state.showsLiveActivityControl)
    state.mySchedule = nil
    state.liveActivity.activities["festival"] = .init(
      id: "activity",
      festivalID: "festival",
      phase: .ongoing,
      startDate: Date(timeIntervalSince1970: 0),
      endDate: nil
    )
    #expect(state.showsLiveActivityControl)
  }

  @Test @MainActor func startThatCanNoLongerResolveReleasesBusyState() async {
    var state = FestivalFeature.State()
    state.liveActivity.isReady = true
    state.liveActivity.busyFestivalID = "missing"
    let store = TestStore(initialState: state) { FestivalFeature() }

    await store.send(.async(.startLiveActivity(festivalID: "missing"))) {
      $0.liveActivity.busyFestivalID = nil
    }
  }

  @Test @MainActor func startIsDisabledUntilOSActivitiesAreRestored() async {
    var state = FestivalFeature.State()
    state.catalog = [festival(id: "festival")]
    state.selectedFestivalID = "festival"
    let store = TestStore(initialState: state) { FestivalFeature() } withDependencies: {
      $0.useServiceBackedFestivalUseCases()
    }

    await store.send(.view(.liveActivityTapped))
    #expect(!store.state.liveActivityState.isEnabled)
    await store.finish()
  }

  @Test("iOS 설정에서 실시간 현황이 꺼져 있으면 배너를 누를 때 iOS 설정을 바로 연다")
  @MainActor
  func disabledStartOpensSystemSettings() async {
    let now = ISO8601DateFormatter().date(from: "2026-10-29T09:30:00Z")!
    let opened = LockIsolated<[URL]>([])
    var state = FestivalFeature.State()
    state.catalog = [festival(id: "festival")]
    state.selectedFestivalID = "festival"
    state.selectedPack = savedPerformancePack()
    state.hasSession = true
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["saved-set"]
    )
    state.liveActivity.isReady = true
    state.hasStarted = true
    state.liveActivity.now = now
    let store = TestStore(initialState: state) { FestivalFeature() } withDependencies: {
      $0.useServiceBackedFestivalUseCases()
      $0.analyticsUseCase.track = { _ in }
      $0.date.now = now
      $0.continuousClock = TestClock()
      $0.openURL = .init { url in
        opened.withValue { $0.append(url) }
        return true
      }
      $0.festivalLiveActivityClient = .init(
        activities: { [] },
        changes: { AsyncStream { $0.finish() } },
        start: { _, _, _, _, _ in throw FestivalLiveActivityError.disabled },
        update: { _, _, _, _, _, _ in },
        finish: { _, _ in },
        end: { _ in }
      )
    }
    #expect(store.state.liveActivityBanner == .turnOn)

    await store.send(.view(.liveActivityTapped)) {
      $0.liveActivity.busyFestivalID = "festival"
      $0.liveActivity.revision = 1
      $0.pendingUserLiveActivityAction = .started
    }
    await store.receive(\.async.startLiveActivity)
    await store.receive(\.inner.liveActivityDisabled) {
      $0.liveActivity.busyFestivalID = nil
      $0.liveActivity.revision = 2
      $0.pendingUserLiveActivityAction = nil
    }
    await store.finish()

    #expect(opened.value == [URL(string: UIApplication.openSettingsURLString)!])
    #expect(store.state.alert == nil)
    #expect(store.state.liveActivityBanner == .turnOn)
  }

  @Test @MainActor func successfulStartCanBeStoppedByUser() async {
    let analytics = LockIsolated<[AnalyticsEvent]>([])
    let now = ISO8601DateFormatter().date(from: "2026-10-29T09:30:00Z")!
    let startDate = ISO8601DateFormatter().date(from: "2026-10-29T09:00:00Z")!
    let endDate = ISO8601DateFormatter().date(from: "2026-10-30T09:00:00Z")!
    let clock = TestClock()
    var state = FestivalFeature.State()
    state.catalog = [festival(id: "festival")]
    state.selectedFestivalID = "festival"
    state.selectedPack = savedPerformancePack()
    state.hasSession = true
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["saved-set"]
    )
    state.liveActivity.isReady = true
    state.hasStarted = true
    state.liveActivity.now = now
    let store = TestStore(initialState: state) { FestivalFeature() } withDependencies: {
      $0.useServiceBackedFestivalUseCases()
      $0.analyticsUseCase.track = { event in analytics.withValue { $0.append(event) } }
      $0.date.now = now
      $0.continuousClock = clock
      $0.festivalLiveActivityClient = .init(
        activities: { [] },
        changes: { AsyncStream { $0.finish() } },
        start: { _, _, _, _, _ in "activity" },
        update: { _, _, _, _, _, _ in },
        finish: { _, _ in },
        end: { _ in }
      )
    }

    await store.send(.view(.liveActivityTapped)) {
      $0.liveActivity.busyFestivalID = "festival"
      $0.liveActivity.revision = 1
      $0.pendingUserLiveActivityAction = .started
    }
    await store.receive(\.async.startLiveActivity)
    await store.receive(\.inner.liveActivityStarted) {
      $0.liveActivity.busyFestivalID = nil
      $0.liveActivity.revision = 2
      $0.pendingUserLiveActivityAction = nil
      $0.liveActivity.activities["festival"] = .init(
        id: "activity",
        festivalID: "festival",
        phase: .ongoing,
        startDate: startDate,
        endDate: endDate
      )
    }
    #expect(analytics.value == [.liveActivityAction(.init(
      action: .started,
      result: .success
    ))])
    #expect(store.state.liveActivityState.title == "Live Activity 끄기")
    await store.send(.view(.liveActivityTapped)) {
      $0.liveActivity.busyFestivalID = "festival"
      $0.liveActivity.revision = 3
      $0.pendingUserLiveActivityAction = .stopped
      $0.autoActivityHandledStarts["festival"] = ISO8601DateFormatter().date(from: "2026-10-29T10:00:00Z")!
    }
    await store.receive(\.async.endLiveActivity)
    await store.receive(\.inner.liveActivityStopped) {
      $0.liveActivity.busyFestivalID = nil
      $0.liveActivity.revision = 4
      $0.pendingUserLiveActivityAction = nil
      $0.liveActivity.activities = [:]
    }
    #expect(analytics.value == [
      .liveActivityAction(.init(
        action: .started,
        result: .success
      )),
      .liveActivityAction(.init(
        action: .stopped,
        result: .success
      ))
    ])
    await store.send(.view(.foregroundChanged(false))) {
      $0.isForeground = false
    }
    await store.receive(\.async.prefetchImages)
    await store.finish()
  }

  @Test func savedPerformanceControlsManualStartWindow() throws {
    let start = ISO8601DateFormatter().date(from: "2026-10-29T10:00:00Z")!
    let pack = savedPerformancePack()
    var state = FestivalFeature.State()
    state.catalog = [festival(id: "festival")]
    state.selectedFestivalID = "festival"
    state.selectedPack = pack
    state.hasSession = true
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["saved-set"]
    )
    state.liveActivity.isReady = true

    state.liveActivity.now = start.addingTimeInterval(-14_401)
    #expect(!state.liveActivityState.isEnabled)
    state.liveActivity.now = start.addingTimeInterval(-14_400)
    #expect(state.liveActivityState.isEnabled)
    // 공연 중에도 켤 수 있고, 저장 공연이 끝나면(11:00) 끈다.
    state.liveActivity.now = start
    #expect(state.liveActivityState.isEnabled)
    state.liveActivity.now = start.addingTimeInterval(3_600)
    #expect(!state.liveActivityState.isEnabled)

    state.liveActivity.now = start.addingTimeInterval(-14_400)
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: []
    )
    #expect(!state.liveActivityState.isEnabled)
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["saved-set"]
    )
    state.hasSession = false
    #expect(!state.liveActivityState.isEnabled)
  }

  @Test("D1·D4 켜기 배너는 시간과 관계없이 뜨고, 로그아웃·끝난 공연만 있으면 없다")
  func turnOnBannerIgnoresTime() {
    let start = ISO8601DateFormatter().date(from: "2026-10-29T10:00:00Z")!
    var state = FestivalFeature.State()
    state.catalog = [festival(id: "festival")]
    state.selectedFestivalID = "festival"
    state.selectedPack = savedPerformancePack()
    state.hasSession = true
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["saved-set"]
    )
    state.liveActivity.isReady = true

    state.liveActivity.now = start.addingTimeInterval(-86_400)
    #expect(state.liveActivityBanner == .turnOn)
    // 저장 공연(11:00 종료)이 끝난 뒤
    state.liveActivity.now = start.addingTimeInterval(3_600)
    #expect(state.liveActivityBanner == nil)
    state.liveActivity.now = start.addingTimeInterval(-86_400)
    state.hasSession = false
    #expect(state.liveActivityBanner == nil)
  }

  @Test(
    "D2 공연 4시간 전보다 이르면 앱의 잠금화면 설정을 열고, 4시간 안이면 바로 켠다",
    arguments: [
      (TimeInterval(-14_401), false),
      (TimeInterval(-14_400), true),
    ]
  )
  @MainActor
  func bannerTapWindow(
    offset: TimeInterval,
    starts: Bool
  ) async {
    let now = ISO8601DateFormatter().date(from: "2026-10-29T10:00:00Z")!.addingTimeInterval(offset)
    var state = FestivalFeature.State()
    state.catalog = [festival(id: "festival")]
    state.selectedFestivalID = "festival"
    state.selectedPack = savedPerformancePack()
    state.hasSession = true
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["saved-set"]
    )
    state.liveActivity.isReady = true
    state.hasStarted = true
    state.liveActivity.now = now
    let started = LockIsolated(0)
    let store = TestStore(initialState: state) { FestivalFeature() } withDependencies: {
      $0.useServiceBackedFestivalUseCases()
      $0.analyticsUseCase.track = { _ in }
      $0.date.now = now
      $0.continuousClock = TestClock()
      $0.festivalLiveActivityClient = .init(
        activities: { [] },
        changes: { AsyncStream { $0.finish() } },
        start: { _, _, _, _, _ in
          started.withValue { $0 += 1 }
          return "activity"
        },
        update: { _, _, _, _, _, _ in },
        finish: { _, _ in },
        end: { _ in }
      )
    }
    store.exhaustivity = .off

    await store.send(.view(.liveActivityTapped))
    if starts {
      await store.receive(\.inner.liveActivityStarted)
    } else {
      await store.receive(\.delegate.lockScreenSettingsRequested)
    }
    #expect(started.value == (starts ? 1 : 0))
    await store.skipInFlightEffects(strict: false)
  }

  @Test @MainActor func nonSelectedFestivalReceivesScheduleUpdate() async {
    let now = ISO8601DateFormatter().date(from: "2026-10-29T09:30:00Z")!
    let oldStart = now.addingTimeInterval(-7_200)
    let startDate = ISO8601DateFormatter().date(from: "2026-10-29T09:00:00Z")!
    let endDate = ISO8601DateFormatter().date(from: "2026-10-30T09:00:00Z")!
    let clock = TestClock()
    var state = FestivalFeature.State()
    state.catalog = [festival(id: "selected"), festival(id: "other")]
    state.selectedFestivalID = "selected"
    state.liveActivity.isReady = true
    state.hasStarted = true
    state.liveActivity.now = now
    state.liveActivity.activities["other"] = .init(
      id: "activity-other",
      festivalID: "other",
      phase: .ongoing,
      startDate: oldStart,
      endDate: endDate
    )
    let store = TestStore(initialState: state) { FestivalFeature() } withDependencies: {
      $0.useServiceBackedFestivalUseCases()
      $0.date.now = now
      $0.continuousClock = clock
      $0.festivalLiveActivityClient = .init(
        activities: { [] },
        changes: { AsyncStream { $0.finish() } },
        start: { _, _, _, _, _ in "unused" },
        update: { id, phase, start, end, _, savedSetIDs in
          #expect(id == "activity-other")
          // 선택하지 않은 축제의 내 일정은 모르므로 비우지 않도록 nil로 넘긴다.
          #expect(savedSetIDs == nil)
          #expect(phase == .ongoing)
          #expect(start == startDate)
          #expect(end == endDate)
        },
        finish: { _, _ in },
        end: { _ in }
      )
    }

    await store.send(.inner(.liveActivityBoundary))
    await store.receive(\.inner.liveActivityUpdated) {
      $0.liveActivity.activities["other"] = .init(
        id: "activity-other",
        festivalID: "other",
        phase: .ongoing,
        startDate: startDate,
        endDate: endDate
      )
    }
    await store.send(.view(.foregroundChanged(false))) {
      $0.isForeground = false
    }
    await store.receive(\.async.prefetchImages)
    await store.finish()
  }

  @Test @MainActor func staleSnapshotReloadsAfterConcurrentStateChange() async {
    let now = Date(timeIntervalSince1970: 1_793_266_200)
    var state = FestivalFeature.State()
    state.liveActivity.isReady = true
    state.liveActivity.revision = 2
    state.liveActivity.activities["removed"] = .init(
      id: "old",
      festivalID: "removed",
      phase: .upcoming,
      startDate: now,
      endDate: nil
    )
    let store = TestStore(initialState: state) { FestivalFeature() } withDependencies: {
      $0.useServiceBackedFestivalUseCases()
      $0.date.now = now
      $0.festivalLiveActivityClient = .init(
        activities: { [] },
        changes: { AsyncStream { $0.finish() } },
        start: { _, _, _, _, _ in "unused" },
        update: { _, _, _, _, _, _ in },
        finish: { _, _ in },
        end: { _ in }
      )
    }

    await store.send(.inner(.liveActivitiesLoaded(
      [],
      1
    )))
    await store.receive(\.inner.liveActivitiesLoaded) {
      $0.liveActivity.now = now
      $0.liveActivity.activities = [:]
    }
    await store.finish()
  }

  @Test @MainActor func duplicateActivityForSameFestivalIsEnded() async {
    let now = ISO8601DateFormatter().date(from: "2026-10-29T09:30:00Z")!
    let start = ISO8601DateFormatter().date(from: "2026-10-29T09:00:00Z")!
    let end = ISO8601DateFormatter().date(from: "2026-10-30T09:00:00Z")!
    let ended = LockIsolated<[String]>([])
    let kept = FestivalLiveActivityRecord(
      id: "a-local",
      festivalID: "festival",
      phase: .ongoing,
      startDate: start,
      endDate: end
    )
    let pushStarted = FestivalLiveActivityRecord(
      id: "b-push",
      festivalID: "festival",
      phase: .ongoing,
      startDate: start,
      endDate: end
    )
    var state = FestivalFeature.State()
    state.hasStarted = true
    state.isForeground = false
    let store = TestStore(initialState: state) { FestivalFeature() } withDependencies: {
      $0.useServiceBackedFestivalUseCases()
      $0.date.now = now
      $0.festivalLiveActivityClient = .init(
        activities: { [] },
        changes: { AsyncStream { $0.finish() } },
        start: { _, _, _, _, _ in "unused" },
        update: { _, _, _, _, _, _ in },
        finish: { _, _ in },
        end: { id in ended.withValue { $0.append(id) } }
      )
    }

    await store.send(.inner(.liveActivitiesLoaded(
      [pushStarted, kept],
      0
    ))) {
      $0.liveActivity.isReady = true
      $0.liveActivity.now = now
      $0.liveActivity.activities = ["festival": kept]
    }
    await store.finish()
    #expect(ended.value == ["b-push"])
  }

  @Test @MainActor func finishingOtherFestivalKeepsCurrentOperationBusy() async {
    let now = ISO8601DateFormatter().date(from: "2026-10-29T09:30:00Z")!
    let oldStart = ISO8601DateFormatter().date(from: "2026-10-27T09:00:00Z")!
    let oldEnd = ISO8601DateFormatter().date(from: "2026-10-28T09:00:00Z")!
    let activeStart = ISO8601DateFormatter().date(from: "2026-10-29T09:00:00Z")!
    let activeEnd = ISO8601DateFormatter().date(from: "2026-10-30T09:00:00Z")!
    let clock = TestClock()
    var state = FestivalFeature.State()
    state.catalog = [
      festival(
        id: "ended",
        first: "2026-10-27T09:00:00Z",
        last: "2026-10-28T09:00:00Z"
      ),
      festival(id: "selected")
    ]
    state.selectedFestivalID = "selected"
    state.liveActivity.isReady = true
    state.hasStarted = true
    state.liveActivity.busyFestivalID = "selected"
    state.liveActivity.now = now
    state.liveActivity.activities["ended"] = .init(
      id: "ended-activity",
      festivalID: "ended",
      phase: .ongoing,
      startDate: oldStart,
      endDate: oldEnd
    )
    state.liveActivity.activities["selected"] = .init(
      id: "selected-activity",
      festivalID: "selected",
      phase: .ongoing,
      startDate: activeStart,
      endDate: activeEnd
    )
    let store = TestStore(initialState: state) { FestivalFeature() } withDependencies: {
      $0.useServiceBackedFestivalUseCases()
      $0.date.now = now
      $0.continuousClock = clock
      $0.festivalLiveActivityClient = .init(
        activities: { [] },
        changes: { AsyncStream { $0.finish() } },
        start: { _, _, _, _, _ in "unused" },
        update: { _, _, _, _, _, _ in },
        finish: { id, _ in #expect(id == "ended-activity") },
        end: { _ in }
      )
    }

    await store.send(.inner(.liveActivityBoundary))
    await store.receive(\.inner.liveActivityStopped) {
      $0.liveActivity.revision = 1
      $0.liveActivity.activities.removeValue(forKey: "ended")
    }
    #expect(store.state.liveActivity.busyFestivalID == "selected")
    await store.send(.view(.foregroundChanged(false))) {
      $0.isForeground = false
    }
    await store.receive(\.async.prefetchImages)
    await store.finish()
  }

  private func festival(
    id: String,
    first: String = "2026-10-29T09:00:00Z",
    last: String = "2026-10-30T09:00:00Z"
  ) -> FestivalCatalogItem {
    return FestivalCatalogItem(
      id: id,
      name: "축제",
      firstDate: first,
      lastDate: last,
      packVersion: 0
    )
  }

  private func savedPerformancePack() -> FestivalPackDocument {
    return try! JSONDecoder().decode(
      FestivalPackDocument.self,
      from: Data(
      #"{"id":"festival","sets":[{"id":"saved-set","startsAt":"2026-10-29T10:00:00Z","endsAt":"2026-10-29T11:00:00Z"}]}"#.utf8
    ))
  }
}
