import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestivalDomainInterface
import Testing
@testable import Festival

@MainActor
struct FestivalFlagFeatureTests {
  @Test func selectedFestivalLoadsItsFlags() async {
    let snapshot = FestivalLiveBoardSnapshot(
      festivalID: "festival-a",
      activeFlags: [.init(id: "flag", name: "깃발", status: "active", zoneID: "A", activity: nil, thumbnailURL: nil)],
      followedFlags: [], crew: nil
    )
    let analytics = LockIsolated<[AnalyticsEvent]>([])
    let store = TestStore(initialState: FestivalFlagFeature.State(festivalID: "festival-a")) {
      FestivalFlagFeature()
    } withDependencies: {
      $0.festivalLiveBoardService = StubLiveBoardService(result: .success(snapshot))
      $0.analyticsUseCase.track = { event in analytics.withValue { $0.append(event) } }
    }

    await store.send(.view(.appeared)) {
      $0.isVisible = true
    }
    await store.receive(\.async.load) {
      $0.viewState = .loading
    }
    #expect(analytics.value == [.screenView(
      screen: .festivalFlag,
      referrer: nil
    )])
    await store.receive(\.inner.loaded) {
      $0.snapshot = snapshot
      $0.viewState = .loaded
    }
  }

  @Test func blockedFlagsAreExcludedFromDirectoryAfterRefresh() async {
    let store = FestivalBlockedFlagStore()
    let flags: [FestivalLiveBoardSnapshot.Flag] = ["mine", "blocked"].map {
      .init(
        id: $0,
        name: $0,
        status: "active",
        zoneID: "A",
        activity: nil,
        thumbnailURL: nil
      )
    }
    let board = FestivalLiveBoardSnapshot(
      festivalID: "festival-a",
      activeFlags: flags,
      followedFlags: [],
      crew: nil,
      directoryFlags: flags
    )
    let service = BlockedFlagFilteringLiveBoardService(
      base: StubLiveBoardService(result: .success(board)),
      blockedFlagStore: store
    )
    let reducer = TestStore(initialState: FestivalFlagFeature.State(festivalID: "festival-a")) {
      FestivalFlagFeature()
    } withDependencies: {
      $0.festivalLiveBoardService = service
      $0.analyticsUseCase.track = { _ in }
    }
    reducer.exhaustivity = .off

    await reducer.send(.view(.appeared))
    await reducer.receive(\.inner.loaded)
    #expect(reducer.state.snapshot?.directoryFlags.map(\.id) == ["mine", "blocked"])

    // 차단하면 목록을 다시 받을 때 차단한 깃발이 빠진다.
    store.replace(["blocked"])
    await reducer.send(.view(.refresh))
    await reducer.receive(\.async.load)
    await reducer.receive(\.inner.loaded)
    #expect(reducer.state.snapshot?.directoryFlags.map(\.id) == ["mine"])
    #expect(reducer.state.snapshot?.activeFlags.map(\.id) == ["mine"])
  }

  @Test func parentZoneNamesReachDirectoryZoneChips() async {
    let store = TestStore(initialState: FestivalFlagFeature.State(festivalID: "festival-a")) {
      FestivalFlagFeature()
    }

    await store.send(.view(.zoneNamesChanged(["zone_a": "리벳 스테이지 앞 왼쪽"])))
    await store.receive(\.directory.view.zoneNamesChanged) {
      $0.directory.zoneNames = ["zone_a": "리벳 스테이지 앞 왼쪽"]
    }
    await store.send(.view(.zoneNamesChanged([:])))
    await store.receive(\.directory.view.zoneNamesChanged) {
      $0.directory.zoneNames = [:]
    }
  }

  @Test func festivalChangeClearsPreviousFlagsBeforeLoadingNewFestival() async {
    let old = FestivalLiveBoardSnapshot(festivalID: "old", activeFlags: [], followedFlags: [], crew: nil)
    let store = TestStore(initialState: {
      var state = FestivalFlagFeature.State(festivalID: "old")
      state.snapshot = old
      state.viewState = .loaded
      return state
    }()) { FestivalFlagFeature() }

    await store.send(.view(.festivalChanged("new"))) {
      $0.festivalID = "new"
      $0.snapshot = nil
      $0.viewState = .idle
      $0.generation = 1
    }
    await store.send(.inner(.loaded(
      "old",
      generation: 0,
      old
    )))
    await store.send(.inner(.failed(
      "old",
      generation: 0,
      .unavailable
    )))
  }

  @Test func invalidResponseKeepsExistingFlagsForRecoveryDisplay() async {
    let cached = FestivalLiveBoardSnapshot(festivalID: "festival", activeFlags: [], followedFlags: [], crew: nil)
    let store = TestStore(initialState: {
      var state = FestivalFlagFeature.State(festivalID: "festival")
      state.isVisible = true
      state.snapshot = cached
      state.viewState = .loaded
      return state
    }()) { FestivalFlagFeature() } withDependencies: {
      $0.festivalLiveBoardService = StubLiveBoardService(result: .failure(.invalidResponse))
    }

    await store.send(.view(.refresh))
    await store.receive(\.async.load) { $0.viewState = .loading }
    await store.receive(\.inner.failed) { $0.viewState = .invalidResponse }
    #expect(store.state.snapshot == cached)
  }

  @Test func missingDeviceRegistrationShowsRecoveryState() async {
    let store = TestStore(initialState: FestivalFlagFeature.State(festivalID: "festival")) {
      FestivalFlagFeature()
    } withDependencies: {
      $0.festivalLiveBoardService = StubLiveBoardService(result: .failure(.deviceNotRegistered))
      $0.analyticsUseCase.track = { _ in }
    }

    await store.send(.view(.appeared)) {
      $0.isVisible = true
    }
    await store.receive(\.async.load) {
      $0.viewState = .loading
    }
    await store.receive(\.inner.failed) { $0.viewState = .deviceNotRegistered }
  }

  @Test(arguments: [FestivalLiveBoardError.invalidFestivalID, .invalidResponse])
  func contractErrorsAreNotShownAsNetworkFailures(error: FestivalLiveBoardError) async {
    let store = TestStore(initialState: FestivalFlagFeature.State(festivalID: "festival")) {
      FestivalFlagFeature()
    } withDependencies: {
      $0.festivalLiveBoardService = StubLiveBoardService(result: .failure(error))
      $0.analyticsUseCase.track = { _ in }
    }

    await store.send(.view(.appeared)) {
      $0.isVisible = true
    }
    await store.receive(\.async.load) {
      $0.viewState = .loading
    }
    await store.receive(\.inner.failed) {
      $0.viewState = error == .invalidFestivalID ? .invalidFestivalID : .invalidResponse
    }
  }

  @Test func accountChangeWhileHiddenClearsFlagsWithoutLoading() async {
    let previous = FestivalLiveBoardSnapshot(festivalID: "festival", activeFlags: [], followedFlags: [], crew: nil)
    let store = TestStore(initialState: {
      var state = FestivalFlagFeature.State(festivalID: "festival")
      state.snapshot = previous
      state.viewState = .loaded
      return state
    }()) { FestivalFlagFeature() }

    await store.send(.view(.accountChanged)) {
      $0.snapshot = nil
      $0.viewState = .idle
      $0.generation = 1
    }
  }

  @Test func accountChangeWhileVisibleDropsPreviousAccountResponseAndReloads() async {
    let previous = FestivalLiveBoardSnapshot(
      festivalID: "festival",
      activeFlags: [],
      followedFlags: [.init(id: "followed", name: "이전 계정 깃발", status: "active", zoneID: "A", activity: nil, thumbnailURL: nil)],
      crew: nil
    )
    let current = FestivalLiveBoardSnapshot(festivalID: "festival", activeFlags: [], followedFlags: [], crew: nil)
    let clock = TestClock()
    let signedIn = LockIsolated(true)
    let started = LockIsolated(false)
    let store = TestStore(initialState: {
      var state = FestivalFlagFeature.State(festivalID: "festival")
      state.isVisible = true
      state.snapshot = previous
      state.viewState = .loaded
      return state
    }()) { FestivalFlagFeature() } withDependencies: {
      $0.festivalLiveBoardService = ClosureLiveBoardService { _ in
        guard signedIn.value else { return current }
        started.setValue(true)
        try await clock.sleep(for: .seconds(1))
        return previous
      }
    }

    await store.send(.view(.refresh))
    await store.receive(\.async.load) { $0.viewState = .loading }
    while !started.value { await Task.yield() }
    signedIn.setValue(false)
    await store.send(.view(.accountChanged)) {
      $0.snapshot = nil
      $0.viewState = .idle
      $0.generation = 1
    }
    await store.receive(\.async.load) { $0.viewState = .loading }
    await store.receive(\.inner.loaded) {
      $0.snapshot = current
      $0.viewState = .loaded
    }
    await store.send(.inner(.loaded(
      "festival",
      generation: 0,
      previous
    )))
    await store.send(.inner(.failed(
      "festival",
      generation: 0,
      .unavailable
    )))
    await clock.run()
    #expect(store.state.snapshot == current)
  }

  @Test func previousFestivalGenerationIsIgnoredAfterReturningToSameFestival() async {
    let previous = FestivalLiveBoardSnapshot(
      festivalID: "festival", activeFlags: [],
      followedFlags: [.init(id: "previous", name: "이전 깃발", status: "active", zoneID: nil, activity: nil, thumbnailURL: nil)],
      crew: nil
    )
    let current = FestivalLiveBoardSnapshot(festivalID: "festival", activeFlags: [], followedFlags: [], crew: nil)
    let store = TestStore(initialState: FestivalFlagFeature.State(festivalID: "festival")) {
      FestivalFlagFeature()
    } withDependencies: {
      $0.festivalLiveBoardService = StubLiveBoardService(result: .success(current))
      $0.analyticsUseCase.track = { _ in }
    }

    await store.send(.view(.festivalChanged("other"))) {
      $0.festivalID = "other"
      $0.generation = 1
    }
    await store.send(.view(.festivalChanged("festival"))) {
      $0.festivalID = "festival"
      $0.generation = 2
    }
    await store.send(.view(.appeared)) {
      $0.isVisible = true
    }
    await store.receive(\.async.load) {
      $0.viewState = .loading
    }
    await store.receive(\.inner.loaded) {
      $0.snapshot = current
      $0.viewState = .loaded
    }
    await store.send(.inner(.loaded(
      "festival",
      generation: 0,
      previous
    )))
    await store.send(.inner(.failed(
      "festival",
      generation: 0,
      .unavailable
    )))
    #expect(store.state.snapshot == current)
  }
}

private struct StubLiveBoardService: FestivalLiveBoardService {
  let result: Result<FestivalLiveBoardSnapshot, FestivalLiveBoardError>

  func refresh(for festivalID: String) async throws -> FestivalLiveBoardSnapshot {
    try result.get()
  }
}

private struct ClosureLiveBoardService: FestivalLiveBoardService {
  let handler: @Sendable (String) async throws -> FestivalLiveBoardSnapshot

  func refresh(for festivalID: String) async throws -> FestivalLiveBoardSnapshot {
    try await handler(festivalID)
  }
}
