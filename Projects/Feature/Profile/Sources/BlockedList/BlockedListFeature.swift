//
//  BlockedListFeature.swift
//  Profile
//
//  Created by FestiCore on 12/1/26.
//

import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreSharedUI
import FestivalDomainInterface

/// Figma S17 F–H. 확인을 거쳐 차단을 풀고 현재 목록에 반영한다.
@Reducer
public struct BlockedListFeature {
  public init() {}

  @ObservableState
  public struct State: Equatable {
    var load = Load.idle
    var confirmationTarget: Target?
    var pendingUnblock: Target?
    var showsUnblockFailure = false
    @Presents public var confirmation: FCAlertState<FCAlertAction>?

    public init() {}
  }

  enum Load: Equatable {
    case idle
    case loading
    case loaded(FestivalBlockedList)
    case failed
  }

  public enum Target: Equatable, Sendable {
    case flag(FestivalBlockedFlag)
    case crewMember(FestivalBlockedCrewMember)
  }

  @CasePathable
  public enum Action: ViewAction, Equatable {
    case view(View)
    case async(AsyncAction)
    case inner(InnerAction)
    case confirmation(PresentationAction<FCAlertAction>)
    case delegate(Delegate)
  }

  @CasePathable
  public enum View: Equatable {
    case onAppear
    case backTapped
    case retryTapped
    case unblockTapped(Target)
  }

  @CasePathable
  public enum AsyncAction: Equatable {
    case load
    case unblock(Target)
  }

  @CasePathable
  public enum InnerAction: Equatable {
    case loaded(FestivalBlockedList)
    case loadFailed
    case unblocked(Target)
    case unblockFailed
  }

  @CasePathable
  public enum Delegate: Equatable {
    case backRequested
    case blocksChanged(unblockedCrewMemberID: String?)
  }

  @Dependency(\.analyticsUseCase) private var analyticsUseCase
  @Dependency(\.festivalFlagDetailUseCase) private var useCase

  public var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case let .view(action):
        return handleViewAction(
          state: &state,
          action: action
        )
      case let .async(action):
        return handleAsyncAction(action)
      case let .inner(action):
        return handleInnerAction(
          state: &state,
          action: action
        )
      case .confirmation(.presented(.confirmTapped)):
        guard let target = state.confirmationTarget,
              state.pendingUnblock == nil else { return .none }
        analyticsUseCase.track(.uiAction(
          action: .confirm,
          screen: .blockedList
        ))
        state.confirmation = nil
        state.confirmationTarget = nil
        state.pendingUnblock = target
        return .send(.async(.unblock(target)))
      case .confirmation(.presented(.cancelTapped)):
        analyticsUseCase.track(.uiAction(
          action: .cancel,
          screen: .blockedList
        ))
        state.confirmation = nil
        state.confirmationTarget = nil
        return .none
      case .confirmation:
        state.confirmation = nil
        state.confirmationTarget = nil
        return .none
      case .delegate:
        return .none
      }
    }
    .ifLet(
      \.$confirmation,
      action: \.confirmation
    ) { FCConfirmAlert() }
  }
}

private extension BlockedListFeature {
  func handleViewAction(
    state: inout State,
    action: View
  ) -> Effect<Action> {
    switch action {
    case .onAppear:
      guard state.load == .idle else { return .none }
      state.load = .loading
      return .send(.async(.load))
    case .backTapped:
      return .send(.delegate(.backRequested))
    case .retryTapped:
      guard state.load == .failed else { return .none }
      state.load = .loading
      return .send(.async(.load))
    case let .unblockTapped(target):
      guard case let .loaded(list) = state.load,
            target.isIn(list),
            state.pendingUnblock == nil,
            state.confirmation == nil else { return .none }
      state.showsUnblockFailure = false
      state.confirmationTarget = target
      state.confirmation = .alert(
        title: "\(target.name) 차단을 풀까요?",
        message: target.confirmationMessage,
        confirmTitle: "차단 해제"
      )
      return .none
    }
  }

  func handleAsyncAction(_ action: AsyncAction) -> Effect<Action> {
    switch action {
    case .load:
      return .run { send in
        do {
          await send(.inner(.loaded(try await useCase.blockedList())))
        } catch {
          await send(.inner(.loadFailed))
        }
      }
    case let .unblock(target):
      return .run { send in
        do {
          switch target {
          case let .flag(flag):
            try await useCase.unblockFlag(flagID: flag.flagID)
          case let .crewMember(member):
            try await useCase.unblockCrewMember(userID: member.userID)
          }
          await send(.inner(.unblocked(target)))
        } catch {
          await send(.inner(.unblockFailed))
        }
      }
    }
  }

  func handleInnerAction(
    state: inout State,
    action: InnerAction
  ) -> Effect<Action> {
    switch action {
    case let .loaded(list):
      state.load = .loaded(list)
      return .none
    case .loadFailed:
      state.load = .failed
      return .none
    case let .unblocked(target):
      guard case let .loaded(list) = state.load else { return .none }
      state.pendingUnblock = nil
      switch target {
      case let .flag(flag):
        state.load = .loaded(.init(
          flags: list.flags.filter { $0.flagID != flag.flagID },
          crewMembers: list.crewMembers
        ))
        return .send(.delegate(.blocksChanged(unblockedCrewMemberID: nil)))
      case let .crewMember(member):
        state.load = .loaded(.init(
          flags: list.flags,
          crewMembers: list.crewMembers.filter { $0.userID != member.userID }
        ))
        return .send(.delegate(.blocksChanged(unblockedCrewMemberID: member.userID)))
      }
    case .unblockFailed:
      state.pendingUnblock = nil
      state.showsUnblockFailure = true
      return .none
    }
  }
}

extension BlockedListFeature.Target {
  var name: String {
    switch self {
    case let .flag(flag): return flag.name
    case let .crewMember(member): return member.nickname
    }
  }

  fileprivate var confirmationMessage: String {
    switch self {
    case .flag: return "깃발 목록과 라이브 보드에서 다시 보여요. 팔로우는 다시 눌러야 해요."
    case .crewMember: return "크루에서 이 크루원의 상태와 모이기 응답이 다시 보여요."
    }
  }

  fileprivate func isIn(_ list: FestivalBlockedList) -> Bool {
    switch self {
    case let .flag(flag): return list.flags.contains(flag)
    case let .crewMember(member): return list.crewMembers.contains(member)
    }
  }
}
