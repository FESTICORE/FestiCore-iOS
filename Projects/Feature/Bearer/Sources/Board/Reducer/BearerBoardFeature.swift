//
//  BearerBoardFeature.swift
//  Bearer
//
//  Created by FestiCore on 11/3/26.
//

import BearerDomainInterface
import BearerInterface
import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreMetricsInterface
import FestiCoreSharedUI
import FestiCoreUtility
import Foundation

/// Figma S09 A~J 기수 보드. 누르면 바로 화면에 반영하고, 보내지 못한 변경은 순서대로 다시 보낸다.
@Reducer
public struct BearerBoardFeature {
  public init() {}

  static let checkDuration: Duration = .seconds(1)
  static let reloadDelay: Duration = .seconds(5)
  /// 올려 본 적도 성향 태그도 없을 때 시작에 쓰는 활동
  static let defaultActivity = BearerActivity.slam

  @ObservableState
  public struct State: Equatable {
    public let festivalID: String
    public let flagID: String
    /// 로그인한 사용자. 다른 공동 기수가 바꿨는지 가린다.
    public let viewerUserID: String?

    public var board: BearerBoard?
    public var festival: BearerFestival?
    public var isLoading = false
    public var loadFailed = false
    /// 화면에 보이는 지금 상태. 보내기 전 변경까지 반영한다.
    public var current: Current?
    /// 쉬는 중에서 다시 시작할 때 쓰는 마지막 활동
    public var lastActivity: BearerActivity?
    /// 종료한 카드에 "마지막 위치"로 보여 줄 위치
    public var lastSpot: BearerZoneSpot?
    /// 저장본으로 열었고 아직 서버에서 다시 읽지 못했다.
    public var isRestored = false
    /// 이 값이 저장본 삭제 횟수와 같을 때만 저장한다.
    var snapshotGeneration = BearerBoardSnapshot.generation

    /// 시작·다시 시작에 보내는 활동. 마지막 활동, 성향 태그 중 첫 활동, 기본값 순이다.
    var startActivity: BearerActivity {
      return lastActivity
        ?? board?.profile.tags.lazy.compactMap { BearerActivity(rawValue: $0.rawValue) }.first
        ?? BearerBoardFeature.defaultActivity
    }

    /// 아직 서버에 반영하지 못한 변경. 대기열(BearerStatusOutbox)의 목록을 비춘다.
    public var pending: [BearerStatusRequest] = []
    public var isOffline = false
    /// 로그인·서버 오류로 자동 전송이 멈췄다. 다시 보내기를 눌러야 이어진다.
    public var isSendPaused = false
    /// 서버 상태를 마지막으로 확인한 시각
    public var lastSyncedAt: Date?
    public var errorMessage: String?

    /// 열면서 바로 존 시트를 띄운다(S05 "지금 위치 올리기"). 한 번 쓰고 끈다.
    public var opensZonePicker = false
    public var sheet: Sheet?
    public var check: Check?
    var checkSequence = 0

    @Presents public var destination: Destination.State?

    public init(festivalID: String, flagID: String, viewerUserID: String?) {
      self.festivalID = festivalID
      self.flagID = flagID
      self.viewerUserID = viewerUserID
    }
  }

  public struct Current: Equatable, Sendable {
    public var lifecycle: BearerFlagLifecycle
    public var zoneID: String?
    /// 존 대신 직접 쓴 위치
    public var zoneLabel: String?
    public var activity: BearerActivity?
    public var updatedAt: Date
    public var updatedBy: BearerCoBearer?

    init(_ status: BearerFlagStatus) {
      lifecycle = status.lifecycle
      zoneID = status.zoneID
      zoneLabel = status.zoneLabel
      activity = status.activity
      updatedAt = status.updatedAt
      updatedBy = status.updatedBy
    }
  }

  /// 어떤 흐름에서 시트를 열었는지
  public enum Sheet: Equatable, Sendable {
    case move
    case changeActivity
    /// 시작 전 "깃발 올리기"의 존 시트
    case start
  }

  /// Figma S09 D 누른 직후 1초 확인
  public struct Check: Equatable, Sendable {
    public let id: Int
    public let title: String
    public let message: String
  }

  @CasePathable
  public enum Action: ViewAction, Equatable {
    case view(View)
    case async(AsyncAction)
    case inner(InnerAction)
    case destination(PresentationAction<Destination.Action>)
    case delegate(DelegateAction)
  }

  // MARK: - ViewAction

  @CasePathable
  public enum View: Equatable {
    case onAppear
    case onDisappear
    case retryTapped
    case closeTapped
    case retrySendTapped
    case zoneTapped
    case activityTapped
    case restTapped
    case endTapped
    case raiseTapped
    case restartTapped
  }

  // MARK: - AsyncAction 비동기 처리 액션

  @CasePathable
  public enum AsyncAction: Equatable {
    case load
    case observeOutbox
    case enqueue(BearerStatusRequest)
    case retrySend
    case expireCheck(Int)
  }

  // MARK: - 앱내에서 사용하는 액션

  @CasePathable
  public enum InnerAction: Equatable {
    case loaded(BearerBoard, BearerFestival?)
    case loadFailed(BearerError)
    case pendingLoaded([BearerStatusRequest])
    case outbox(BearerOutboxEvent)
    case checkExpired(Int)
  }

  // MARK: - Destination

  @Reducer(state: .equatable, action: .equatable)
  public enum Destination {
    case zonePicker(BearerZonePickerFeature)
    case activityPicker(BearerActivityPickerFeature)
    case alert(FCConfirmAlert)
    case closeConfirm(FCConfirmAlert)
  }

  // MARK: - DelegateAction

  public typealias DelegateAction = BearerBoardDelegate

  enum CancelID {
    case load
    case outbox
    case check
    case reload
  }

  @Dependency(\.analyticsUseCase) private var analyticsUseCase
  @Dependency(\.metricsRecorder) private var metricsRecorder
  @Dependency(\.bearerUseCase) private var bearerUseCase
  @Dependency(\.date) private var date
  @Dependency(\.continuousClock) private var clock

  public var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case .view(let viewAction):
        return handleViewAction(state: &state, action: viewAction)

      case .async(let asyncAction):
        return handleAsyncAction(state: &state, action: asyncAction)

      case .inner(let innerAction):
        return handleInnerAction(state: &state, action: innerAction)

      case .destination(let destinationAction):
        return handleDestinationAction(state: &state, action: destinationAction)

      case .delegate(let delegateAction):
        return handleDelegateAction(state: &state, action: delegateAction)
      }
    }
    .ifLet(\.$destination, action: \.destination)
  }
}

extension BearerBoardFeature.Current {
  /// 지금 올린 위치. 서버는 존과 직접 쓴 위치 중 하나만 둔다.
  var spot: BearerZoneSpot? {
    get {
      return zoneLabel.map(BearerZoneSpot.label) ?? zoneID.map(BearerZoneSpot.zone)
    }
    set {
      switch newValue {
      case .zone(let id)?:
        zoneID = id
        zoneLabel = nil
      case .label(let label)?:
        zoneID = nil
        zoneLabel = label
      case nil:
        zoneID = nil
        zoneLabel = nil
      }
    }
  }
}

extension BearerBoardFeature.State {
  public var zones: [BearerZone] { festival?.zones ?? [] }

  public func zoneName(for zoneID: String?) -> String? {
    festival?.zoneName(for: zoneID)
  }

  /// 직접 쓴 위치가 있으면 그 글자, 없으면 존 이름이다.
  public func placeName(of current: BearerBoardFeature.Current) -> String? {
    return current.zoneLabel ?? zoneName(for: current.zoneID)
  }

  /// 오늘 재시작을 이미 썼는지. 보내기 전 재시작도 포함한다.
  public var restartUsedToday: Bool {
    (board?.restartUsedToday ?? false) || pending.contains {
      if case .restart = $0.change { return true }
      return false
    }
  }

  /// Figma S09 지금 카드의 보조 줄
  public func cardDetail(now: Date) -> String {
    guard let current else { return "" }
    let time = Self.relativeText(
      current.updatedAt,
      now: now
    )
    let ago = time == "방금" ? time : "\(time)에"
    let waiting = isOffline && !pending.isEmpty ? "전송 대기 중 · 연결되면 바로 올라가요" : nil
    switch current.lifecycle {
    case .scheduled:
      return "아직 올리지 않았어요 · 팔로워 \((board?.followerCount ?? 0).formatted())명이 기다려요"
    case .ended:
      let place = lastSpot.flatMap(name(of:)).map { "마지막 위치 · \($0)" }
      return [place, time].compactMap { $0 }.joined(separator: " · ")
    case .resting:
      return "쉬는 중 · " + (waiting ?? "\(time) · 팔로워에게 쉬는 중으로 보여요")
    case .active:
      let who = changedByOtherBearer.map { "\(Self.nickname(of: $0).withIga) " } ?? ""
      return [current.activity?.title, waiting ?? "\(who)\(ago) 올렸어요"].compactMap { $0 }.joined(separator: " · ")
    }
  }

  static func nickname(of bearer: BearerCoBearer) -> String {
    return bearer.nickname.isEmpty ? "공동 기수" : bearer.nickname
  }

  static func relativeText(
    _ date: Date?,
    now: Date
  ) -> String {
    guard let date else { return "방금" }
    let seconds = max(
      0,
      now.timeIntervalSince(date)
    )
    if seconds < 60 { return "방금" }
    if seconds < 3600 { return "\(Int(seconds / 60))분 전" }
    return "\(Int(seconds / 3600))시간 전"
  }

  /// 화면에 "마지막 위치"로 보이는 위치. 존 목록에 없는 존은 보이지 않으므로 올리지도 않는다.
  var visibleLastSpot: BearerZoneSpot? {
    return lastSpot.flatMap { zones.isEmpty || name(of: $0) != nil ? $0 : nil }
  }

  private func name(of spot: BearerZoneSpot) -> String? {
    switch spot {
    case .zone(let id): return zoneName(for: id)
    case .label(let label): return label
    }
  }

  /// 다른 공동 기수가 마지막으로 바꿨으면 그 기수
  public var changedByOtherBearer: BearerCoBearer? {
    guard let updatedBy = current?.updatedBy, updatedBy.userID != viewerUserID else { return nil }
    return updatedBy
  }
}

extension BearerBoardFeature {
  private func handleViewAction(
    state: inout State,
    action: View
  ) -> Effect<Action> {
    switch action {
    case .onAppear:
      // 대기열을 먼저 구독하고 보내지 못한 변경을 받은 뒤 상태를 읽는다(pendingLoaded).
      return .send(.async(.observeOutbox))

    case .onDisappear:
      // 화면 라우트를 지워도 자식 효과는 남으므로 구독을 직접 끝낸다. 대기열 전송은 계속된다.
      // 다시 나타날 때 멈춘 로딩·체크가 남지 않게 함께 정리한다.
      state.isLoading = false
      state.check = nil
      return .merge(
        .cancel(id: CancelID.outbox),
        .cancel(id: CancelID.load),
        .cancel(id: CancelID.check),
        .cancel(id: CancelID.reload)
      )

    case .retrySendTapped:
      state.isSendPaused = false
      state.errorMessage = nil
      return .send(.async(.retrySend))

    case .retryTapped:
      return .send(.async(.load))

    case .closeTapped:
      // 닫아도 대기열은 남아 이어서 보내지만, 아직 못 보낸 변경이 있으면 한 번 알린다.
      guard state.pending.isEmpty else {
        state.destination = .closeConfirm(.bearerClosePending(count: state.pending.count))
        return .none
      }
      return .send(.delegate(.closeRequested))

    case .zoneTapped:
      guard let current = state.current, current.lifecycle == .active || current.lifecycle == .resting else {
        return .none
      }
      return presentZonePicker(
        &state,
        for: .move,
        selected: current.zoneID,
        label: current.zoneLabel
      )

    case .activityTapped:
      guard let current = state.current, current.lifecycle == .active || current.lifecycle == .resting else {
        return .none
      }
      // 쉬는 중의 "활동"은 마지막 활동으로 바로 다시 시작한다.
      if current.lifecycle == .resting, let activity = state.lastActivity {
        return enqueue(
          &state,
          .activity(activity)
        )
      }
      state.sheet = .changeActivity
      state.destination = .activityPicker(.init(selected: current.activity ?? state.lastActivity))
      return .none

    case .restTapped:
      guard state.current?.lifecycle == .active else { return .none }
      return enqueue(&state, .rest)

    case .endTapped:
      guard let lifecycle = state.current?.lifecycle, lifecycle != .ended else { return .none }
      state.destination = .alert(.bearerEndToday())
      return .none

    case .raiseTapped:
      guard state.current?.lifecycle == .scheduled else { return .none }
      // Figma S09 I: 존 시트에서 첫 위치를 올리며 시작한다. 존이 없으면 직접 입력으로 시작한다.
      return presentZonePicker(
        &state,
        for: .start,
        selected: state.board?.profile.homeZoneID
      )

    case .restartTapped:
      guard state.current?.lifecycle == .ended, !state.restartUsedToday else { return .none }
      // Figma S09 G: 시트 없이 바로 활동 중이 된다. 마지막 위치·활동을 이어 쓴다.
      return enqueue(
        &state,
        .restart(
          spot: state.visibleLastSpot ?? state.board?.profile.homeZoneID.map(BearerZoneSpot.zone),
          activity: state.startActivity
        )
      )
    }
  }

  private func handleAsyncAction(
    state: inout State,
    action: AsyncAction
  ) -> Effect<Action> {
    switch action {
    case .load:
      state.isLoading = true
      state.loadFailed = false
      state.snapshotGeneration = BearerBoardSnapshot.generation
      let flagID = state.flagID
      let festivalID = state.festivalID
      return .run { send in
        async let festival = try? bearerUseCase.fetchFestival(festivalID: festivalID)
        do {
          let board = try await bearerUseCase.fetchBoard(flagID: flagID)
          await send(.inner(.loaded(board, await festival)))
        } catch let error as BearerError {
          _ = await festival
          await send(.inner(.loadFailed(error)))
        } catch {
          _ = await festival
          await send(.inner(.loadFailed(.unavailable)))
        }
      }
      .cancellable(id: CancelID.load, cancelInFlight: true)

    case .observeOutbox:
      let flagID = state.flagID
      return .run { send in
        let events = await bearerUseCase.statusEvents(flagID: flagID)
        await send(.inner(.pendingLoaded(await bearerUseCase.pendingStatus(flagID: flagID))))
        await bearerUseCase.retryPendingStatus()
        for await event in events {
          await send(.inner(.outbox(event)))
        }
      }
      .cancellable(id: CancelID.outbox, cancelInFlight: true)

    case .enqueue(let request):
      guard let ownerUserID = state.viewerUserID else { return .none }
      let flagID = state.flagID
      // 깃발 상태·위치 변경은 모두 오프라인 대기열을 거쳐 보낸다.
      metricsRecorder.record(MetricEvent(
        .statusUpdate,
        festivalID: state.festivalID,
        props: ["kind": .string("flag"), "queued": .bool(true)]
      ))
      return .run { _ in
        await bearerUseCase.enqueueStatus(flagID: flagID, ownerUserID: ownerUserID, request: request)
      }

    case .retrySend:
      return .run { _ in
        await bearerUseCase.retryPendingStatus()
      }

    case .expireCheck(let id):
      return .run { send in
        try await clock.sleep(for: Self.checkDuration)
        await send(.inner(.checkExpired(id)))
      }
      .cancellable(id: CancelID.check, cancelInFlight: true)
    }
  }

  private func handleInnerAction(
    state: inout State,
    action: InnerAction
  ) -> Effect<Action> {
    switch action {
    case let .loaded(board, festival):
      state.isLoading = false
      state.board = board
      if let festival { state.festival = festival }
      state.lastSyncedAt = date.now
      state.isOffline = false
      // 보내지 못한 변경이 있으면 서버 상태 위에 그 변경을 다시 얹어 보인다.
      adopt(board.status, into: &state)
      applyPending(&state)
      state.isRestored = false
      saveSnapshot(
        state,
        savedAt: date.now
      )
      return .merge(
        .cancel(id: CancelID.reload),
        openZonePickerIfRequested(&state)
      )

    case .loadFailed(let error):
      state.isLoading = false
      if error == .notFound || error == .notBearer {
        BearerBoardSnapshot.remove(flagID: state.flagID)
      }
      if state.board == nil {
        if error == .offline, restoreSnapshot(into: &state) {
          return .merge(
            openZonePickerIfRequested(&state),
            reloadLater()
          )
        }
        state.loadFailed = true
        state.errorMessage = Self.loadMessage(for: error)
      } else {
        // 저장본으로 연 화면은 서버 일시 오류에도 옛 정보임을 알리고, 보낼 것이 없어도 다시 읽는다.
        let shouldRetry = state.isRestored && (error == .offline || error == .unavailable)
        state.isOffline = error == .offline || shouldRetry
        if shouldRetry { return reloadLater() }
      }
      return .none

    case .pendingLoaded(let pending):
      state.pending = pending
      applyPending(&state)
      return state.board == nil || state.isRestored ? .send(.async(.load)) : .none

    case .outbox(let event):
      return handleOutboxEvent(state: &state, event: event)

    case .checkExpired(let id):
      if state.check?.id == id { state.check = nil }
      return .none
    }
  }

  private func handleOutboxEvent(
    state: inout State,
    event: BearerOutboxEvent
  ) -> Effect<Action> {
    switch event {
    case .pending(let pending):
      state.pending = pending
      return .none

    case .sent(_, let status):
      state.isOffline = false
      state.isSendPaused = false
      state.errorMessage = nil
      state.lastSyncedAt = date.now
      if state.pending.isEmpty {
        // 처음 읽은 보드의 옛 마지막 위치가 새 상태를 덮지 않게 함께 바꾼다.
        let lastPlace = status.lifecycle == .ended ? state.lastSpot : nil
        state.board?.status = status
        state.board?.lastPlace = lastPlace
        adopt(
          status,
          into: &state
        )
        // 다시 오프라인으로 열 때 보낸 상태가 보이게 저장본에도 반영한다.
        saveSnapshot(
          state,
          savedAt: date.now
        )
      }
      return .none

    case .offline:
      state.isOffline = true
      return .none

    case .needsLogin:
      state.isSendPaused = true
      state.errorMessage = "로그인이 풀렸어요. 다시 로그인하면 이어서 보내요"
      return .none

    case .gaveUp:
      state.isSendPaused = true
      state.errorMessage = "서버에 보내지 못했어요. 잠시 뒤 다시 보내기를 눌러 주세요"
      return .none

    case .rejected(let error):
      state.errorMessage = Self.rejectMessage(for: error)
      return .send(.async(.load))
    }
  }

  private func handleDestinationAction(
    state: inout State,
    action: PresentationAction<Destination.Action>
  ) -> Effect<Action> {
    switch action {
    case .presented(.zonePicker(.delegate(.picked(let spot)))):
      let sheet = state.sheet
      state.destination = nil
      switch sheet {
      case .move?:
        state.sheet = nil
        return enqueue(
          &state,
          .move(spot: spot)
        )
      case .start?:
        state.sheet = nil
        return enqueue(
          &state,
          .start(
            spot: spot,
            activity: state.startActivity
          )
        )
      default:
        state.sheet = nil
        return .none
      }

    case .presented(.activityPicker(.delegate(.picked(let activity)))):
      let sheet = state.sheet
      state.destination = nil
      state.sheet = nil
      switch sheet {
      case .changeActivity?:
        guard state.current?.lifecycle == .resting || activity != state.current?.activity else { return .none }
        return enqueue(&state, .activity(activity))
      default:
        return .none
      }

    case .presented(.alert(.confirmTapped)):
      analyticsUseCase.track(.uiAction(
        action: .confirm,
        screen: .bearerBoard
      ))
      state.destination = nil
      return enqueue(&state, .end)

    case .presented(.alert(.cancelTapped)), .presented(.closeConfirm(.cancelTapped)):
      analyticsUseCase.track(.uiAction(
        action: .cancel,
        screen: .bearerBoard
      ))
      state.destination = nil
      return .none

    case .presented(.closeConfirm(.confirmTapped)):
      analyticsUseCase.track(.uiAction(
        action: .confirm,
        screen: .bearerBoard
      ))
      state.destination = nil
      return .send(.delegate(.closeRequested))

    case .dismiss:
      state.sheet = nil
      return .none

    case .presented:
      return .none
    }
  }

  private func handleDelegateAction(
    state: inout State,
    action: DelegateAction
  ) -> Effect<Action> {
    switch action {
    case .closeRequested:
      return .none
    }
  }
}

extension BearerBoardFeature {
  private func presentZonePicker(
    _ state: inout State,
    for sheet: Sheet,
    selected: String?,
    label: String? = nil
  ) -> Effect<Action> {
    state.sheet = sheet
    state.destination = .zonePicker(
      .init(
        zones: state.zones,
        selectedZoneID: selected,
        label: label
      )
    )
    return .none
  }

  /// 화면에 먼저 반영하고 대기열에 넣는다. 보내는 중이 아니면 바로 보낸다.
  private func enqueue(_ state: inout State, _ change: BearerStatusChange) -> Effect<Action> {
    // 누른 사용자를 모르면 다른 계정으로 보낼 수 있어 받지 않는다.
    guard state.viewerUserID != nil else {
      state.errorMessage = "로그인한 뒤에 바꿀 수 있어요"
      return .none
    }
    let request = bearerUseCase.makeStatusRequest(change)
    state.pending.append(request)
    state.errorMessage = nil
    // 전송이 끝나 대기열에서 빠져도 오늘 다시 시작을 또 보내지 않는다.
    if case .restart = change { state.board?.restartUsedToday = true }
    if var current = state.current {
      state.lastSpot = current.spot ?? state.lastSpot
      apply(change, to: &current, at: request.clientAt)
      state.lastSpot = current.spot ?? state.lastSpot
      state.current = current
    }
    if case .activity(let activity) = change { state.lastActivity = activity }
    if case .start(_, let activity) = change { state.lastActivity = activity }
    if case .restart(_, let activity) = change { state.lastActivity = activity }
    // 화면을 닫은 뒤에 전송돼도 저장본이 옛 상태로 남지 않게 지금 반영한다.
    saveSnapshot(
      state,
      savedAt: request.clientAt
    )
    state.checkSequence += 1
    state.check = Check(
      id: state.checkSequence,
      title: checkTitle(for: change, state: state),
      message: state.isOffline ? "연결되면 팔로워에게 알려요" : "팔로워에게 알렸어요"
    )
    return .merge(
      .send(.async(.expireCheck(state.checkSequence))),
      .send(.async(.enqueue(request)))
    )
  }

  private func apply(_ change: BearerStatusChange, to current: inout Current, at date: Date) {
    switch change {
    case let .start(spot, activity), let .restart(spot, activity):
      current.lifecycle = .active
      current.spot = spot
      current.activity = activity
    case .move(let spot):
      current.spot = spot
    case .activity(let activity):
      current.lifecycle = .active
      current.activity = activity
    case .rest:
      current.lifecycle = .resting
      current.activity = nil
    case .end:
      current.lifecycle = .ended
      current.spot = nil
      current.activity = nil
    }
    current.updatedAt = date
    current.updatedBy = nil
  }

  private func applyPending(_ state: inout State) {
    guard var current = state.current else { return }
    for request in state.pending {
      // 마지막 위치도 눌렀을 때처럼 따라가야 종료 뒤에 옛 존으로 돌아가지 않는다.
      state.lastSpot = current.spot ?? state.lastSpot
      apply(
        request.change,
        to: &current,
        at: request.clientAt
      )
      state.lastSpot = current.spot ?? state.lastSpot
      if case .restart = request.change { state.board?.restartUsedToday = true }
    }
    state.current = current
  }

  private func adopt(_ status: BearerFlagStatus, into state: inout State) {
    state.current = Current(status)
    if let activity = status.activity { state.lastActivity = activity }
    state.lastSpot = state.current?.spot ?? state.lastSpot
    if status.lifecycle == .ended, let lastPlace = state.board?.lastPlace {
      state.lastSpot = lastPlace
    }
  }

  private func openZonePickerIfRequested(_ state: inout State) -> Effect<Action> {
    guard state.opensZonePicker else { return .none }
    state.opensZonePicker = false
    // 시작 전 깃발은 올리기 흐름으로 잇는다.
    return .send(.view(state.current?.lifecycle == .scheduled ? .raiseTapped : .zoneTapped))
  }

  private func saveSnapshot(
    _ state: State,
    savedAt: Date
  ) {
    guard let ownerUserID = state.viewerUserID, var board = state.board,
          state.snapshotGeneration == BearerBoardSnapshot.generation else { return }
    if let current = state.current {
      board.status = BearerFlagStatus(
        flagID: board.status.flagID,
        lifecycle: current.lifecycle,
        zoneID: current.zoneID,
        zoneLabel: current.zoneLabel,
        activity: current.activity,
        updatedAt: current.updatedAt,
        updatedBy: current.updatedBy
      )
      board.lastPlace = current.lifecycle == .ended ? state.lastSpot : nil
      board.restartUsedToday = state.restartUsedToday
    }
    @Shared(.bearerBoardSnapshots) var snapshots
    let flagID = state.flagID
    // 존 정보를 못 읽은 때에는 전에 저장한 것을 남긴다.
    let festivalID = state.festivalID
    let festival = state.festival ?? snapshots[flagID]?.festival.flatMap { $0.id == festivalID ? $0 : nil }
    let snapshot = BearerBoardSnapshot(
      ownerUserID: ownerUserID,
      board: board,
      festival: festival,
      savedAt: savedAt,
      syncedAt: state.lastSyncedAt
    )
    $snapshots.withLock { $0[flagID] = snapshot }
  }

  private func reloadLater() -> Effect<Action> {
    return .run { send in
      try await clock.sleep(for: Self.reloadDelay)
      await send(.async(.load))
    }
    .cancellable(
      id: CancelID.reload,
      cancelInFlight: true
    )
  }

  /// 이 계정이 오늘(서울 날짜) 저장한 보드가 있으면 오프라인 상태로 연다. 날이 바뀐 상태는 지금 상태로 보이지 않는다.
  private func restoreSnapshot(into state: inout State) -> Bool {
    @Shared(.bearerBoardSnapshots) var snapshots
    guard let snapshot = snapshots[state.flagID],
          snapshot.ownerUserID == state.viewerUserID,
          AppDateFormat.calendar.isDate(
            snapshot.savedAt,
            inSameDayAs: date.now
          ) else { return false }
    let board = snapshot.board
    state.board = board
    state.festival = snapshot.festival
    state.lastSyncedAt = snapshot.syncedAt
    state.isOffline = true
    state.isRestored = true
    adopt(
      board.status,
      into: &state
    )
    applyPending(&state)
    return true
  }

  private func checkTitle(for change: BearerStatusChange, state: State) -> String {
    switch change {
    case .start: return "깃발을 올렸어요"
    case .restart: return "깃발을 다시 올렸어요"
    case .move(.zone(let zoneID)): return "\((state.zoneName(for: zoneID) ?? "새 존").withEuro) 바꿨어요"
    case .move(.label(let label)): return "\(label.withEuro) 바꿨어요"
    case .activity(let activity): return "\(activity.title.withEuro) 바뀌었어요"
    case .rest: return "쉬는 중으로 바뀌었어요"
    case .end: return "오늘 깃발을 내렸어요"
    }
  }

  static func loadMessage(for error: BearerError) -> String {
    switch error {
    case .offline: return "인터넷에 연결되지 않아 기수 보드를 열지 못했어요"
    case .notBearer: return "이 깃발의 기수가 아니에요"
    case .notFound: return "깃발을 찾을 수 없어요"
    case .notAuthenticated: return "로그인한 뒤에 열어 주세요"
    default: return "기수 보드를 불러오지 못했어요"
    }
  }

  static func rejectMessage(for error: BearerError) -> String {
    switch error {
    case .stale: return "다른 기기에서 먼저 바뀌어 최신 상태로 돌렸어요"
    case .transitionRejected: return "지금 상태에서는 바꿀 수 없어 최신 상태로 돌렸어요"
    case .zoneNotFound: return "존을 찾을 수 없어 최신 상태로 돌렸어요"
    case .notBearer: return "이 깃발의 기수가 아니에요"
    case .termsRequired: return "새 약관에 동의한 뒤에 바꿀 수 있어요"
    case .notAuthenticated: return "로그인한 뒤에 바꿀 수 있어요"
    default: return "바꾸지 못해 최신 상태로 돌렸어요"
    }
  }
}
