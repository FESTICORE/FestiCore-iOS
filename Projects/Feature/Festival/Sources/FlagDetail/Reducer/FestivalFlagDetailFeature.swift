//
//  FestivalFlagDetailFeature.swift
//  Festival
//
//  Created by FestiCore on 11/7/26.
//

import BearerDomainInterface
import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreMetricsInterface
import FestiCoreSharedUI
import FestivalDomainInterface
import FestivalInterface
import Foundation

/// Figma S05 깃발 상세. 프로필·지금 상태·오늘 계획을 보이고 팔로우·잠금화면 표시·신고를 처리한다.
@Reducer
public struct FestivalFlagDetailFeature {
  public init() {}

  @ObservableState
  public struct State: Equatable {
    /// 화면 본문 단계.
    public enum Content: Equatable {
      case loading
      case loaded(FestivalFlagDetail)
      case failed(Failure)
    }

    /// 첫 조회 실패 종류.
    public enum Failure: Equatable {
      case notFound
      case blocked
      case unavailable
    }

    /// 화면 아래 짧은 안내.
    public enum Toast: Equatable {
      case followed(name: String)
      case followLimit
      case followFailed
      case reported
      case alreadyReported
      case reportFailed
      case pinFailed
      case transferred
      case blockFailed
      case deleteNotOwner
      case deleteFailed
    }

    /// 팔로우 응답으로 바뀐 값. 다음 조회 결과가 오면 비운다.
    struct FollowOverride: Equatable {
      let isFollowing: Bool
      let followerCount: Int
    }

    /// 잠금화면 대표 깃발 토글. 응답 전에는 누른 값을 먼저 보이고, 실패하면 되돌린다.
    struct PinState: Equatable {
      var override: Bool?
      var isPending = false
    }

    public let flagID: String
    public var context: FestivalFlagDetailContext
    public var content: Content = .loading
    /// 마지막으로 상세를 받은 기기 시각. 오프라인 안내에 쓴다.
    public var lastLoadedAt: Date?
    /// 받은 상세가 있는데 다시 불러오지 못했다. 마지막 상세를 그대로 보인다.
    public var isOffline = false
    public var isFollowPending = false
    public var isReportPending = false
    public var isBlockPending = false
    public var isDeletePending = false
    public var isInvitePending = false
    /// 내가 이 깃발의 원래 기수다. 공동 기수와 구별해 '깃발 삭제'를 보인다.
    public var isOwner = false
    /// 내가 원래 기수이고 공동 기수가 없을 때 깃발의 지금 페스티벌. 있으면 '다른 페스티벌로 옮기기'를 보인다.
    public var transferFestivalID: String?
    /// 내가 원래 기수·공동 기수인 깃발의 페스티벌. 있으면 '기수 보드'를 보인다.
    public var boardFestivalID: String?
    /// 내 깃발의 ⋯ 메뉴가 열려 있다.
    public var isOverflowPresented = false
    /// 내 깃발이 참여하는 페스티벌(Figma S05 J)
    public var festivals: [BearerFlagFestival] = []
    /// 묶음 전체의 팔로워 수. 내 깃발이 아니면 nil이다.
    var groupFollowerCount: Int?
    public var toast: Toast?
    public var now: Date
    @Presents public var destination: Destination.State?
    @Presents var blockAlert: FCAlertState<FCAlertAction>?
    @Presents var deleteAlert: FCAlertState<FCAlertAction>?
    @Presents var inviteAlert: FCAlertState<FCAlertAction>?
    @Presents var reportCompletion: FCAlertState<FCAlertAction>?
    var followOverride: FollowOverride?
    var pin = PinState()
    /// 조회마다 올린다. 화면을 닫았거나 다시 연 뒤 늦게 온 응답을 버린다.
    var loadGeneration = 0

    public init(
      flagID: String,
      context: FestivalFlagDetailContext,
      now: Date = .now
    ) {
      self.flagID = flagID
      self.context = context
      self.now = now
    }
  }

  @CasePathable
  public enum Action: ViewAction, Equatable {
    case view(View)
    case async(AsyncAction)
    case inner(InnerAction)
    case destination(PresentationAction<Destination.Action>)
    case blockAlert(PresentationAction<FCAlertAction>)
    case deleteAlert(PresentationAction<FCAlertAction>)
    case inviteAlert(PresentationAction<FCAlertAction>)
    case reportCompletion(PresentationAction<FCAlertAction>)
    case delegate(DelegateAction)
  }

  // MARK: - View

  @CasePathable
  public enum View: Equatable {
    case onAppear
    case onDisappear
    /// 열린 상세를 다른 깃발로 바꾼다. 같은 자리라 화면의 onAppear가 다시 불리지 않는다.
    case replaced(
      flagID: String,
      context: FestivalFlagDetailContext
    )
    case retryTapped
    case followTapped
    case backTapped
    case blockedListTapped
    case lockScreenToggled(Bool)
    case reportTapped
    case blockTapped
    case transferTapped
    case deleteTapped
    case inviteTapped
    case bearerBoardTapped
    /// 내 깃발 지금 카드의 "지금 위치 올리기"
    case postPositionTapped
    case overflowTapped
    case overflowDismissed
    case editProfileTapped
    case festivalRowTapped(String)
    /// 부모가 이동 완료를 알린다. 새 페스티벌 값으로 다시 불러온다.
    case festivalTransferred
    /// 부모가 기수 보드를 닫았음을 알린다.
    case bearerBoardClosed
    /// 부모가 축제 팩·내 일정·계정이 바뀌었을 때 보내는 새 표시 입력.
    case contextChanged(FestivalFlagDetailContext)
  }

  // MARK: - Async

  @CasePathable
  public enum AsyncAction: Equatable {
    case load(generation: Int)
    case follow(Bool)
    case setPinned(Bool)
    case report(FestivalFlagReportReason)
    case block
    case delete
    case invite
    case startClock
    case showToast(State.Toast)
  }

  // MARK: - Inner

  @CasePathable
  public enum InnerAction: Equatable {
    case loaded(
      generation: Int,
      detail: FestivalFlagDetail,
      at: Date,
      isOwner: Bool,
      transferFestivalID: String?,
      boardFestivalID: String? = nil,
      festivals: [BearerFlagFestival] = [],
      groupFollowerCount: Int? = nil
    )
    case loadFailed(
      generation: Int,
      error: FestivalFlagDetailError
    )
    case followFinished(Result<FestivalFlagFollowResult, FestivalFlagFollowError>)
    case pinFinished(
      requested: Bool,
      Result<String?, FestivalFlagPinError>
    )
    case reported
    case reportFailed(FestivalFlagReportError)
    case blocked([String])
    case blockFailed(FestivalFlagBlockError)
    case deleted
    case deleteFailed(BearerError)
    case invited(BearerInvite)
    case inviteFailed(BearerError)
    case clockTicked(Date)
    case toastExpired
  }

  // MARK: - Destination

  @Reducer(
    state: .equatable,
    action: .equatable
  )
  public enum Destination {
    case report(FestivalFlagReportFeature)
  }

  // MARK: - Delegate

  public typealias DelegateAction = FestivalFlagDetailDelegate

  enum CancelID: Hashable {
    case load
    case clock
    case follow
    case pin
    case report
    case block
    case delete
    case invite
    case toast
  }

  @Dependency(\.festivalFlagDetailUseCase) private var detailUseCase
  @Dependency(\.festivalFlagUseCase) private var flagUseCase
  @Dependency(\.bearerUseCase) private var bearerUseCase
  @Dependency(\.date) private var date
  @Dependency(\.metricsRecorder) private var metricsRecorder
  @Dependency(\.continuousClock) private var clock
  @Dependency(\.analyticsUseCase) private var analyticsUseCase

  public var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case .view(let viewAction):
        return handleViewAction(
          state: &state,
          action: viewAction
        )

      case .async(let asyncAction):
        return handleAsyncAction(
          state: &state,
          action: asyncAction
        )

      case .inner(let innerAction):
        return handleInnerAction(
          state: &state,
          action: innerAction
        )

      case .destination(let destinationAction):
        return handleDestinationAction(
          state: &state,
          action: destinationAction
        )

      case .reportCompletion(.presented(.confirmTapped)):
        state.reportCompletion = nil
        return startBlocking(state: &state)

      case .reportCompletion:
        state.reportCompletion = nil
        return .none

      case .blockAlert(.presented(.confirmTapped)):
        analyticsUseCase.track(.uiAction(
          action: .confirm,
          screen: .flagDetail
        ))
        state.blockAlert = nil
        return startBlocking(state: &state)

      case .blockAlert(.presented(.cancelTapped)):
        analyticsUseCase.track(.uiAction(
          action: .cancel,
          screen: .flagDetail
        ))
        state.blockAlert = nil
        return .none

      case .blockAlert:
        state.blockAlert = nil
        return .none

      case .deleteAlert(.presented(.confirmTapped)):
        state.deleteAlert = nil
        guard state.showsDeleteMenu, !state.isDeletePending else { return .none }
        state.isDeletePending = true
        return .send(.async(.delete))

      case .deleteAlert:
        state.deleteAlert = nil
        return .none

      case .inviteAlert:
        state.inviteAlert = nil
        return .none

      case .delegate:
        return .none
      }
    }
    .ifLet(
      \.$destination,
      action: \.destination
    )
    .ifLet(
      \.$blockAlert,
      action: \.blockAlert
    ) { FCConfirmAlert() }
    .ifLet(
      \.$deleteAlert,
      action: \.deleteAlert
    ) { FCConfirmAlert() }
    .ifLet(
      \.$inviteAlert,
      action: \.inviteAlert
    ) { FCConfirmAlert() }
    .ifLet(
      \.$reportCompletion,
      action: \.reportCompletion
    ) { FCConfirmAlert() }
  }

  private func startBlocking(state: inout State) -> Effect<Action> {
    guard state.showsBlockMenu, state.context.hasSession, !state.isBlockPending else { return .none }
    state.isBlockPending = true
    return .send(.async(.block))
  }
}

// MARK: - View 처리

extension FestivalFlagDetailFeature {
  private func handleViewAction(
    state: inout State,
    action: View
  ) -> Effect<Action> {
    switch action {
    case .onAppear:
      analyticsUseCase.track(.screenView(
        screen: .flagDetail,
        referrer: nil
      ))
      state.loadGeneration += 1
      state.now = date.now
      // 받은 상세가 있으면 그대로 두고 새로 불러온다.
      if case .failed = state.content { state.content = .loading }
      return .merge(
        .send(.async(.load(generation: state.loadGeneration))),
        .send(.async(.startClock))
      )

    case let .replaced(
      flagID,
      context
    ):
      let generation = state.loadGeneration
      state = State(
        flagID: flagID,
        context: context,
        now: date.now
      )
      // 이전 깃발의 늦은 응답은 버린다.
      state.loadGeneration = generation
      return .merge(
        .cancel(id: CancelID.follow),
        .cancel(id: CancelID.pin),
        .cancel(id: CancelID.report),
        .cancel(id: CancelID.block),
        .cancel(id: CancelID.delete),
        .cancel(id: CancelID.invite),
        .send(.view(.onAppear))
      )

    case .onDisappear:
      // 닫은 화면에 늦은 조회·팔로우·신고·대표 결과나 로그인 요청이 오지 않게 모두 멈춘다.
      state.loadGeneration += 1
      state.isFollowPending = false
      state.isReportPending = false
      state.isBlockPending = false
      state.reportCompletion = nil
      state.pin = State.PinState()
      return .merge(
        .cancel(id: CancelID.load),
        .cancel(id: CancelID.clock),
        .cancel(id: CancelID.follow),
        .cancel(id: CancelID.pin),
        // 차단 요청은 화면을 닫아도 끝까지 보내 차단 목록에 반영한다.
        .cancel(id: CancelID.report)
      )

    case .retryTapped:
      state.loadGeneration += 1
      if case .failed = state.content { state.content = .loading }
      return .send(.async(.load(generation: state.loadGeneration)))

    case .followTapped:
      guard state.detail != nil, !state.isFollowPending, !state.isOffline else { return .none }
      guard state.context.hasSession else { return .send(.delegate(.loginRequested)) }
      state.isFollowPending = true
      return .send(.async(.follow(!state.isFollowing)))

    case .backTapped:
      return .send(.delegate(.backRequested))

    case .blockedListTapped:
      guard state.content == .failed(.blocked), state.context.hasSession else { return .none }
      return .send(.delegate(.blockedListRequested))

    case let .lockScreenToggled(isOn):
      guard state.showsLockScreenToggle,
            !state.pin.isPending,
            !state.isOffline,
            isOn != state.isPinned else { return .none }
      // 토글은 누른 값을 먼저 보이고 응답으로 확정한다.
      state.pin = State.PinState(
        override: isOn,
        isPending: true
      )
      return .send(.async(.setPinned(isOn)))

    case .reportTapped:
      guard state.detail != nil, !state.isReportPending else { return .none }
      guard state.context.hasSession else { return .send(.delegate(.reportLoginRequested)) }
      state.destination = .report(FestivalFlagReportFeature.State())
      return .none

    case .blockTapped:
      guard state.showsBlockMenu, let detail = state.detail, !state.isBlockPending else { return .none }
      guard state.context.hasSession else { return .send(.delegate(.reportLoginRequested)) }
      state.blockAlert = .blockFlag(named: detail.name)
      return .none

    case .transferTapped:
      guard state.showsTransferMenu, let festivalID = state.transferFestivalID else { return .none }
      return .send(.delegate(.festivalTransferRequested(
        flagID: state.flagID,
        festivalID: festivalID
      )))

    case .bearerBoardTapped:
      guard state.showsBearerBoardButton, let festivalID = state.boardFestivalID else { return .none }
      return .send(.delegate(.bearerBoardRequested(
        festivalID: festivalID,
        flagID: state.flagID
      )))

    case .postPositionTapped:
      guard state.showsBearerBoardButton, let festivalID = state.boardFestivalID else { return .none }
      return .send(.delegate(.bearerBoardRequested(
        festivalID: festivalID,
        flagID: state.flagID,
        opensZonePicker: true
      )))

    case .overflowTapped:
      state.isOverflowPresented.toggle()
      return .none

    case .overflowDismissed:
      state.isOverflowPresented = false
      return .none

    case let .festivalRowTapped(festivalID):
      guard let festival = state.festivals.first(where: { $0.festivalID == festivalID }),
            festival.flagID != state.flagID else { return .none }
      return .send(.delegate(.festivalFlagRequested(
        flagID: festival.flagID,
        festivalID: festivalID
      )))

    case .editProfileTapped:
      state.isOverflowPresented = false
      // 원래 기수와 공동 기수 모두 연다. 고칠 수 있는 항목은 수정 화면이 정한다.
      guard state.showsBearerBoardButton, let festivalID = state.boardFestivalID else { return .none }
      return .send(.delegate(.profileEditRequested(
        festivalID: festivalID,
        flagID: state.flagID,
        isOwner: state.isOwner
      )))

    case .deleteTapped:
      state.isOverflowPresented = false
      guard state.showsDeleteMenu, !state.isDeletePending else { return .none }
      state.deleteAlert = .deleteOwnFlag(
        name: state.detail?.name ?? "",
        followerCount: state.groupFollowerCount ?? state.followerCount
      )
      return .none

    case .inviteTapped:
      guard state.showsInviteMenu, !state.isInvitePending else { return .none }
      state.isInvitePending = true
      return .send(.async(.invite))

    case .bearerBoardClosed:
      state.loadGeneration += 1
      return .send(.async(.load(generation: state.loadGeneration)))

    case .festivalTransferred:
      // 옮긴 페스티벌 기준 메뉴 노출은 다시 받은 값으로 정한다.
      state.transferFestivalID = nil
      state.loadGeneration += 1
      return .merge(
        .send(.async(.load(generation: state.loadGeneration))),
        .send(.async(.showToast(.transferred)))
      )

    case let .contextChanged(context):
      let isAccountChanged = context.hasSession != state.context.hasSession
        || context.accountID != state.context.accountID
      state.context = context
      guard isAccountChanged else { return .none }
      return resetForAccountChange(state: &state)
    }
  }

  /// 다른 계정의 팔로우·대표 깃발 값이 남지 않게 비우고 새 계정으로 다시 불러온다.
  private func resetForAccountChange(state: inout State) -> Effect<Action> {
    state.followOverride = nil
    state.isFollowPending = false
    state.isReportPending = false
    state.isBlockPending = false
    state.isDeletePending = false
    state.isInvitePending = false
    state.isOwner = false
    state.transferFestivalID = nil
    state.boardFestivalID = nil
    state.pin = State.PinState()
    state.destination = nil
    state.blockAlert = nil
    state.deleteAlert = nil
    state.inviteAlert = nil
    state.reportCompletion = nil
    state.content = .loading
    state.isOffline = false
    state.loadGeneration += 1
    return .merge(
      .cancel(id: CancelID.follow),
      .cancel(id: CancelID.pin),
      .cancel(id: CancelID.report),
      .cancel(id: CancelID.block),
      .cancel(id: CancelID.delete),
      .cancel(id: CancelID.invite),
      .send(.async(.load(generation: state.loadGeneration)))
    )
  }
}

// MARK: - Async 처리

extension FestivalFlagDetailFeature {
  private func handleAsyncAction(
    state: inout State,
    action: AsyncAction
  ) -> Effect<Action> {
    switch action {
    case let .load(generation):
      let flagID = state.flagID
      let hasSession = state.context.hasSession
      return .run { [detailUseCase, bearerUseCase, date] send in
        do {
          let detail = try await detailUseCase.detail(flagID: flagID)
          let ownership = hasSession
            ? await Self.ownership(
              flagID: flagID,
              bearerUseCase: bearerUseCase
            )
            : Ownership()
          await send(.inner(.loaded(
            generation: generation,
            detail: detail,
            at: date.now,
            isOwner: ownership.isOwner,
            transferFestivalID: ownership.transferFestivalID,
            boardFestivalID: ownership.boardFestivalID,
            festivals: ownership.festivals,
            groupFollowerCount: ownership.groupFollowerCount
          )))
        } catch let error as FestivalFlagDetailError {
          await send(.inner(.loadFailed(
            generation: generation,
            error: error
          )))
        } catch {
          await send(.inner(.loadFailed(
            generation: generation,
            error: .unavailable
          )))
        }
      }
      .cancellable(
        id: CancelID.load,
        cancelInFlight: true
      )

    case let .follow(following):
      let flagID = state.flagID
      return .run { [flagUseCase] send in
        do {
          let result = try await flagUseCase.setFollowing(
            following,
            flagID: flagID
          )
          await send(.inner(.followFinished(.success(result))))
        } catch let error as FestivalFlagFollowError {
          await send(.inner(.followFinished(.failure(error))))
        } catch {
          await send(.inner(.followFinished(.failure(.unavailable))))
        }
      }
      .cancellable(
        id: CancelID.follow,
        cancelInFlight: true
      )

    case let .setPinned(isOn):
      let pinnedFlagID = isOn ? state.flagID : nil
      return .run { [detailUseCase] send in
        do {
          let saved = try await detailUseCase.setPinnedFlag(pinnedFlagID)
          await send(.inner(.pinFinished(
            requested: isOn,
            .success(saved)
          )))
        } catch let error as FestivalFlagPinError {
          await send(.inner(.pinFinished(
            requested: isOn,
            .failure(error)
          )))
        } catch {
          await send(.inner(.pinFinished(
            requested: isOn,
            .failure(.unavailable)
          )))
        }
      }
      .cancellable(
        id: CancelID.pin,
        cancelInFlight: true
      )

    case let .report(reason):
      let flagID = state.flagID
      return .run { [detailUseCase] send in
        do {
          try await detailUseCase.report(
            flagID: flagID,
            reason: reason
          )
          await send(.inner(.reported))
        } catch let error as FestivalFlagReportError {
          await send(.inner(.reportFailed(error)))
        } catch {
          await send(.inner(.reportFailed(.unavailable)))
        }
      }
      .cancellable(
        id: CancelID.report,
        cancelInFlight: true
      )

    case .block:
      let flagID = state.flagID
      return .run { [detailUseCase] send in
        do {
          let flagIDs = try await detailUseCase.block(flagID: flagID)
          await send(.inner(.blocked(flagIDs)))
        } catch let error as FestivalFlagBlockError {
          await send(.inner(.blockFailed(error)))
        } catch {
          await send(.inner(.blockFailed(.unavailable)))
        }
      }
      .cancellable(
        id: CancelID.block,
        cancelInFlight: true
      )

    case .delete:
      let flagID = state.flagID
      return .run { [bearerUseCase] send in
        do {
          try await bearerUseCase.deleteFlag(flagID: flagID)
          await send(.inner(.deleted))
        } catch let error as BearerError {
          await send(.inner(.deleteFailed(error)))
        } catch {
          await send(.inner(.deleteFailed(.unavailable)))
        }
      }
      .cancellable(
        id: CancelID.delete,
        cancelInFlight: true
      )

    case .invite:
      let flagID = state.flagID
      return .run { [bearerUseCase] send in
        do {
          let invite = try await bearerUseCase.inviteCoBearer(flagID: flagID)
          await send(.inner(.invited(invite)))
        } catch let error as BearerError {
          await send(.inner(.inviteFailed(error)))
        } catch {
          await send(.inner(.inviteFailed(.unavailable)))
        }
      }
      .cancellable(
        id: CancelID.invite,
        cancelInFlight: true
      )

    case .startClock:
      return .run { [clock, date] send in
        for await _ in clock.timer(interval: .seconds(60)) {
          await send(.inner(.clockTicked(date.now)))
        }
      }
      .cancellable(
        id: CancelID.clock,
        cancelInFlight: true
      )

    case let .showToast(toast):
      state.toast = toast
      return .run { [clock] send in
        try await clock.sleep(for: .seconds(2))
        await send(.inner(.toastExpired))
      }
      .cancellable(
        id: CancelID.toast,
        cancelInFlight: true
      )
    }
  }
}

// MARK: - Inner 처리

extension FestivalFlagDetailFeature {
  private func handleInnerAction(
    state: inout State,
    action: InnerAction
  ) -> Effect<Action> {
    switch action {
    case let .loaded(
      generation,
      detail,
      at,
      isOwner,
      transferFestivalID,
      boardFestivalID,
      festivals,
      groupFollowerCount
    ):
      guard generation == state.loadGeneration else { return .none }
      state.content = .loaded(detail)
      state.isOwner = isOwner
      state.transferFestivalID = transferFestivalID
      state.boardFestivalID = boardFestivalID
      state.festivals = festivals
      state.groupFollowerCount = groupFollowerCount
      state.lastLoadedAt = at
      state.now = at
      state.isOffline = false
      state.followOverride = nil
      // 대표 깃발을 바꾸는 중이 아니면 서버 값을 따른다.
      if !state.pin.isPending { state.pin.override = nil }
      return .none

    case let .loadFailed(
      generation,
      error
    ):
      guard generation == state.loadGeneration else { return .none }
      if error == .blocked {
        state.content = .failed(.blocked)
        state.isOffline = false
        state.destination = nil
        state.blockAlert = nil
        state.reportCompletion = nil
        state.deleteAlert = nil
        state.inviteAlert = nil
        state.isOwner = false
        state.transferFestivalID = nil
        state.boardFestivalID = nil
      } else if error == .notFound {
        state.content = .failed(.notFound)
        state.isOffline = false
      } else if state.detail != nil {
        // 받은 상세는 남기고 오프라인으로 알린다.
        if !state.isOffline {
          metricsRecorder.record(MetricEvent(
            .offlineOpen,
            props: ["screen": .string("flag_detail")]
          ))
        }
        state.isOffline = true
      } else {
        state.content = .failed(.unavailable)
      }
      return .none

    case let .followFinished(result):
      // 화면을 떠나며 취소한 요청의 늦은 응답은 버린다.
      guard state.isFollowPending else { return .none }
      state.isFollowPending = false
      return handleFollowResult(
        state: &state,
        result: result
      )

    case let .pinFinished(
      requested,
      result
    ):
      guard state.pin.isPending else { return .none }
      return handlePinResult(
        state: &state,
        requested: requested,
        result: result
      )

    case .reported:
      guard state.isReportPending else { return .none }
      state.isReportPending = false
      guard state.showsBlockMenu, state.context.hasSession, !state.isBlockPending, state.blockAlert == nil else {
        return .send(.async(.showToast(.reported)))
      }
      state.reportCompletion = .flagReportReceived()
      return .none

    case let .reportFailed(error):
      guard state.isReportPending else { return .none }
      state.isReportPending = false
      switch error {
      case .loginRequired:
        return .send(.delegate(.reportLoginRequested))
      case .termsRequired:
        return .send(.delegate(.termsAcceptanceRequested))
      case .alreadyReported:
        return .send(.async(.showToast(.alreadyReported)))
      case .notFound, .invalidRequest, .invalidResponse, .unavailable:
        return .send(.async(.showToast(.reportFailed)))
      }

    case let .blocked(flagIDs):
      guard state.isBlockPending else { return .none }
      state.isBlockPending = false
      return .send(.delegate(.blocked(
        flagIDs: Set(flagIDs).union([state.flagID]),
        flagName: state.detail?.name
      )))

    case let .blockFailed(error):
      guard state.isBlockPending else { return .none }
      state.isBlockPending = false
      switch error {
      case .loginRequired:
        return .send(.delegate(.reportLoginRequested))
      case .termsRequired:
        return .send(.delegate(.termsAcceptanceRequested))
      case .cannotBlockSelf, .notFound, .invalidRequest, .invalidResponse, .unavailable:
        return .send(.async(.showToast(.blockFailed)))
      }

    case .deleted:
      guard state.isDeletePending else { return .none }
      state.isDeletePending = false
      return .send(.delegate(.deleted(flagID: state.flagID)))

    case let .deleteFailed(error):
      guard state.isDeletePending else { return .none }
      state.isDeletePending = false
      switch error {
      case .notAuthenticated:
        return .send(.delegate(.reportLoginRequested))
      case .termsRequired:
        return .send(.delegate(.termsAcceptanceRequested))
      case .notOwner, .notBearer:
        return .send(.async(.showToast(.deleteNotOwner)))
      default:
        return .send(.async(.showToast(.deleteFailed)))
      }

    case let .invited(invite):
      guard state.isInvitePending else { return .none }
      state.isInvitePending = false
      state.inviteAlert = .coBearerInvite(code: invite.code)
      return .none

    case let .inviteFailed(error):
      guard state.isInvitePending else { return .none }
      state.isInvitePending = false
      switch error {
      case .notAuthenticated:
        return .send(.delegate(.reportLoginRequested))
      case .termsRequired:
        return .send(.delegate(.termsAcceptanceRequested))
      default:
        state.inviteAlert = .coBearerInviteFailed(message: Self.inviteMessage(for: error))
        return .none
      }

    case let .clockTicked(now):
      state.now = now
      return .none

    case .toastExpired:
      state.toast = nil
      return .none
    }
  }

  private func handleFollowResult(
    state: inout State,
    result: Result<FestivalFlagFollowResult, FestivalFlagFollowError>
  ) -> Effect<Action> {
    switch result {
    case let .success(response):
      state.followOverride = State.FollowOverride(
        isFollowing: response.isFollowing,
        followerCount: response.followerCount
      )
      analyticsUseCase.track(.flagFollow(FlagFollowData(
        flagID: response.flagID,
        isFollowing: response.isFollowing
      )))
      // 첫 팔로우는 서버가 대표 깃발로 정하고, 해제하면 다른 깃발로 옮긴다. 다시 불러와 서버 값을 받는다.
      state.pin = State.PinState()
      state.loadGeneration += 1
      var effects: [Effect<Action>] = [
        .send(.delegate(.followChanged(
          flagID: response.flagID,
          isFollowing: response.isFollowing,
          followerCount: response.followerCount
        ))),
        .send(.async(.load(generation: state.loadGeneration))),
      ]
      if response.isFollowing, let name = state.detail?.name {
        effects.append(.send(.async(.showToast(.followed(name: name)))))
      }
      return .merge(effects)
    case .failure(.loginRequired):
      return .send(.delegate(.loginRequested))
    case .failure(.termsRequired):
      return .send(.delegate(.termsAcceptanceRequested))
    case .failure(.limitReached):
      return .send(.async(.showToast(.followLimit)))
    case .failure:
      return .send(.async(.showToast(.followFailed)))
    }
  }

  private func handlePinResult(
    state: inout State,
    requested: Bool,
    result: Result<String?, FestivalFlagPinError>
  ) -> Effect<Action> {
    switch result {
    case let .success(pinnedFlagID):
      state.pin = State.PinState(override: pinnedFlagID == state.flagID)
      return .none
    case let .failure(error):
      // 요청 전 값으로 되돌린다. 토글은 다른 값일 때만 요청하므로 이전 값은 요청의 반대다.
      state.pin = State.PinState(override: !requested)
      switch error {
      case .loginRequired:
        return .send(.delegate(.reportLoginRequested))
      case .termsRequired:
        return .send(.delegate(.termsAcceptanceRequested))
      case .notFollowing, .invalidRequest, .invalidResponse, .unavailable:
        return .send(.async(.showToast(.pinFailed)))
      }
    }
  }
}

// MARK: - Destination 처리

extension FestivalFlagDetailFeature {
  private func handleDestinationAction(
    state: inout State,
    action: PresentationAction<Destination.Action>
  ) -> Effect<Action> {
    switch action {
    case let .presented(.report(.delegate(.submitted(reason)))):
      state.destination = nil
      state.isReportPending = true
      analyticsUseCase.track(.uiAction(
        action: .submit,
        screen: .flagReport
      ))
      return .send(.async(.report(reason)))

    case .presented, .dismiss:
      return .none
    }
  }
}

// MARK: - 화면 파생 값

extension FestivalFlagDetailFeature.State {
  /// 이 시간 이상 지난 위치는 지금과 다를 수 있다고 알린다.
  static let staleInterval: TimeInterval = 30 * 60

  public var detail: FestivalFlagDetail? {
    guard case let .loaded(detail) = content else { return nil }
    return detail
  }

  public var isFollowing: Bool {
    return followOverride?.isFollowing ?? detail?.isFollowing ?? false
  }

  public var followerCount: Int {
    return followOverride?.followerCount ?? detail?.followerCount ?? 0
  }

  /// 히어로 태그. 서버 태그 코드를 디렉토리와 같은 이름으로 바꾼다.
  public var tagTitles: [String] {
    return (detail?.tags ?? []).map { tag in
      return FestivalFlagDirectory.Tag(rawValue: tag)?.title ?? tag
    }
  }

  /// 잠금화면 대표 깃발 여부. 누른 값 → 상세 응답 → 라이브 보드가 알려 준 대표 깃발 순으로 따른다.
  public var isPinned: Bool {
    return pin.override ?? detail?.isPinned ?? (context.pinnedFlagID == flagID)
  }

  /// '다른 페스티벌로 옮기기'는 내가 원래 기수이고 공동 기수가 없는 깃발을 연결된 상태에서 볼 때만 보인다.
  public var showsTransferMenu: Bool {
    return detail != nil && transferFestivalID != nil && !isOffline
  }

  /// Figma S05 J: 원래 기수·공동 기수가 보는 내 깃발. 신고·차단·잠금화면 표시를 숨긴다.
  public var isMine: Bool {
    return detail != nil && boardFestivalID != nil
  }

  /// 내 깃발 지금 카드의 상태별 문구(Figma S05 J)
  public var mineCard: MineCard? {
    guard let detail, detail.status != .ended else { return nil }
    let followers = followerCount.formatted()
    let minutes = Int(max(
      0,
      now.timeIntervalSince(detail.statusUpdatedAt)
    ) / 60)
    let ago: String
    switch minutes {
    case 0: ago = "방금"
    case 1..<60: ago = "\(minutes)분 전"
    default: ago = "\(minutes / 60)시간 전"
    }
    switch detail.status {
    case .scheduled:
      return MineCard(
        label: "시작 전",
        title: "오늘 깃발을 올려볼까요?",
        detail: "아직 올리지 않았어요 · 팔로워 \(followers)명이 기다려요",
        buttonTitle: "깃발 올리기"
      )
    case .resting:
      return MineCard(
        label: "지금 위치",
        title: mineZoneText ?? "",
        detail: "쉬는 중 · \(ago) · 팔로워에게 쉬는 중으로 보여요",
        buttonTitle: "지금 위치 올리기"
      )
    case .active, .ended:
      let time = minutes == 0 ? ago : "\(ago)에"
      return MineCard(
        label: "지금 위치",
        title: mineZoneText ?? "",
        detail: "\(time) 올렸어요 · 팔로워 \(followers)명에게 보여요",
        buttonTitle: "지금 위치 올리기"
      )
    }
  }

  public struct MineCard: Equatable {
    public let label: String
    public let title: String
    public let detail: String
    public let buttonTitle: String
  }

  /// '기수 보드'는 내가 원래 기수·공동 기수인 깃발을 연결된 상태에서 볼 때만 보인다.
  public var showsBearerBoardButton: Bool {
    return detail != nil && boardFestivalID != nil && !isOffline
  }

  /// '깃발 삭제'는 내가 원래 기수인 깃발을 연결된 상태에서 볼 때만 보인다. 공동 기수에게는 숨긴다.
  public var showsDeleteMenu: Bool {
    return detail != nil && isOwner && !isOffline
  }

  /// '공동 기수 초대하기'는 내가 원래 기수인 깃발을 연결된 상태에서 볼 때만 보인다. 서버가 원래 기수만 허용한다.
  public var showsInviteMenu: Bool {
    return detail != nil && isOwner && !isOffline
  }

  /// '사용자 차단'은 내 깃발이 아닌 상세를 연결된 상태에서 볼 때만 보인다.
  public var showsBlockMenu: Bool {
    guard let detail else { return false }
    return detail.isBearer != true && !isOffline
  }

  /// "잠금화면에 표시"는 로그인해 팔로우 중인 깃발에만 보인다.
  public var showsLockScreenToggle: Bool {
    return detail != nil && context.hasSession && isFollowing
  }

  /// 공유 시트로 보내는 깃발 링크(`festicore://flag/<id>`). 앱의 링크 처리가 깃발 상세로 연다.
  public var shareURL: URL {
    var components = URLComponents()
    components.scheme = "festicore"
    components.host = "flag"
    components.path = "/\(flagID)"
    return components.url ?? URL(fileURLWithPath: "/")
  }

  /// 상단 오프라인 안내. 받은 상세가 있는데 다시 불러오지 못했을 때만 보인다.
  public var offlineText: String? {
    guard isOffline else { return nil }
    return FestivalFlagDirectory.offlineText(
      receivedAt: lastLoadedAt,
      now: now
    )
  }

  var mineZoneText: String? {
    switch nowCard {
    case let .located(zone, _, _, _):
      return zone
    case .ended, nil:
      return nil
    }
  }

  var nowCard: FestivalFlagDetailNow? {
    guard let detail else { return nil }
    if detail.status == .ended { return .ended }
    let zoneID = detail.zoneID ?? detail.homeZoneID
    let zone = detail.zoneLabel ?? zoneID.flatMap { context.zoneNames[$0] } ?? "위치를 아직 알리지 않았어요"
    let isStale = now.timeIntervalSince(detail.statusUpdatedAt) >= Self.staleInterval
    return .located(
      zone: zone,
      activity: activityText(detail),
      source: sourceText(
        detail,
        isStale: isStale
      ),
      // Figma S05 F: 쉬는 중은 기본 카드로 보이고, 오래된 정보·오프라인만 흐리게 보인다.
      isMuted: isStale || isOffline
    )
  }

  var planRows: [FestivalFlagDetailPlanRow] {
    guard let detail else { return [] }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ko_KR")
    formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
    formatter.dateFormat = "HH:mm"
    // 기수가 정한 순서를 그대로 두고, 받은 팩에 없는 공연은 건너뛴다.
    return detail.planSetIDs.compactMap { id in
      guard let performance = context.performances[id] else { return nil }
      return FestivalFlagDetailPlanRow(
        id: id,
        time: formatter.string(from: performance.startsAt),
        artist: performance.artist,
        stage: performance.stageName,
        timing: timing(
          performance,
          isEnded: detail.status == .ended
        ),
        isMine: context.mySetIDs.contains(id)
      )
    }
  }

  private func activityText(_ detail: FestivalFlagDetail) -> String {
    if detail.status == .resting { return "쉬는 중" }
    // 시작 전 깃발은 활동 값이 남아 있어도 예정으로 보인다.
    if detail.status == .scheduled { return "예정" }
    switch detail.activity {
    case .slam: return "슬램"
    case .sing: return "떼창"
    case .train: return "기차놀이"
    case .calm: return "차분"
    case .resting: return "쉬는 중"
    case nil: return "활동 중"
    }
  }

  private func sourceText(
    _ detail: FestivalFlagDetail,
    isStale: Bool
  ) -> String {
    if isOffline { return "마지막으로 받은 정보예요" }
    let relative = FestivalLiveBoardPresentation.relativeTime(
      detail.statusUpdatedAt,
      now: now
    ) ?? "방금"
    if isStale { return "\(relative) 정보예요 · 지금은 다를 수 있어요" }
    return relative == "방금" ? "기수가 방금 알렸어요" : "기수가 \(relative)에 알렸어요"
  }

  private func timing(
    _ performance: FestivalFlagDetailContext.Performance,
    isEnded: Bool
  ) -> FestivalFlagDetailPlanRow.Timing {
    if isEnded || performance.endsAt <= now { return .past }
    return performance.startsAt <= now ? .now : .upcoming
  }
}

// MARK: - 다른 페스티벌로 옮기기

extension FestivalFlagDetailFeature {
  /// 내가 원래 기수인지와, 공동 기수가 없을 때 깃발의 지금 페스티벌을 돌려준다. 확인하지 못하면 두 메뉴를 숨긴다.
  static func ownership(
    flagID: String,
    bearerUseCase: any BearerUseCaseInterface
  ) async -> Ownership {
    guard let owned = try? await bearerUseCase.fetchBearerFlags(festivalID: nil)
      .first(where: { $0.id == flagID }) else { return Ownership() }
    guard owned.isOwner else {
      return Ownership(
        boardFestivalID: owned.festivalID,
        festivals: owned.festivals,
        groupFollowerCount: owned.groupFollowerCount
      )
    }
    guard let board = try? await bearerUseCase.fetchBoard(flagID: flagID),
          board.coBearers.isEmpty else {
      return Ownership(
        isOwner: true,
        boardFestivalID: owned.festivalID,
        festivals: owned.festivals,
        groupFollowerCount: owned.groupFollowerCount
      )
    }
    return Ownership(
      isOwner: true,
      transferFestivalID: owned.festivalID,
      boardFestivalID: owned.festivalID,
      festivals: owned.festivals,
      groupFollowerCount: owned.groupFollowerCount
    )
  }

  struct Ownership {
    var isOwner = false
    var transferFestivalID: String?
    var boardFestivalID: String?
    var festivals: [BearerFlagFestival] = []
    var groupFollowerCount: Int?
  }
}

extension FestivalFlagDetailFeature {
  static func inviteMessage(for error: BearerError) -> String {
    switch error {
    case .notOwner: return "처음 깃발을 만든 기수만 초대할 수 있어요."
    case .coBearerFull: return "공동 기수는 깃발마다 3명까지예요."
    case .offline: return "인터넷에 연결되지 않았어요."
    default: return "초대 코드를 만들지 못했어요. 잠시 후 다시 시도해 주세요."
    }
  }
}

extension FCAlertState where Action == FCAlertAction {
  static func coBearerInvite(code: String) -> Self {
    return .alert(
      title: "공동 기수 초대 코드",
      message: "\(code)\n24시간 안에 함께할 기수가 기수 인증 코드에 입력하면 돼요.",
      confirmTitle: "확인",
      cancelTitle: "닫기"
    )
  }

  static func coBearerInviteFailed(message: String) -> Self {
    return .alert(
      title: "초대하지 못했어요",
      message: message,
      confirmTitle: "확인",
      cancelTitle: "닫기"
    )
  }

  static func blockFlag(named name: String) -> Self {
    return .alert(
      title: "\(name.withEulReul) 차단할까요?",
      message: "이 기수의 깃발이 목록, 라이브 보드, 알림에서\n보이지 않고 팔로우도 끊겨요.",
      confirmTitle: "차단하기",
      style: .destructiveConfirmation
    )
  }

  static func deleteOwnFlag(
    name: String,
    followerCount: Int
  ) -> Self {
    return .alert(
      title: "\(name) 깃발을 삭제할까요?",
      message: "팔로워 \(followerCount.formatted())명과 오늘 계획이 함께 사라지고\n되돌릴 수 없어요.",
      confirmTitle: "삭제",
      style: .destructiveConfirmation
    )
  }
}
