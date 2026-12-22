//
//  BearerFestivalAddFeature.swift
//  Bearer
//
//  Created by FestiCore on 12/22/26.
//

import BearerDomainInterface
import ComposableArchitecture
import FestivalDomainInterface
import Foundation

/// Figma S10 F-2 "참여할 페스티벌 추가" 시트
@Reducer
public struct BearerFestivalAddFeature {
  public init() {}

  /// 한 번에 더할 수 있는 페스티벌 수(서버 규칙)
  static let selectionLimit = 10

  @ObservableState
  public struct State: Equatable {
    public let flagID: String
    /// 이미 참여 중이라 빼는 페스티벌
    public let joinedIDs: [String]
    public var options: [BearerFestivalOption] = []
    public var isLoading = true
    public var selectedIDs: [String] = []
    public var isSaving = false
    public var errorMessage: String?
    /// 같은 선택을 다시 보낼 때 쓰는 요청 키
    var pendingKey: PendingKey?

    public init(
      flagID: String,
      joinedIDs: [String]
    ) {
      self.flagID = flagID
      self.joinedIDs = joinedIDs
    }

    public var canAdd: Bool {
      return !selectedIDs.isEmpty && !isSaving
    }
  }

  struct PendingKey: Equatable {
    let festivalIDs: [String]
    let key: String
  }

  @CasePathable
  public enum Action: ViewAction, Equatable {
    case view(View)
    case inner(InnerAction)
    case delegate(DelegateAction)
  }

  // MARK: - ViewAction

  @CasePathable
  public enum View: Equatable {
    case onAppear
    case festivalTapped(String)
    case addTapped
  }

  // MARK: - InnerAction

  @CasePathable
  public enum InnerAction: Equatable {
    case loaded([BearerFestivalOption])
    case added([BearerFlagFestival])
    case addFailed(BearerError)
  }

  // MARK: - DelegateAction

  @CasePathable
  public enum DelegateAction: Equatable {
    case added([BearerFlagFestival])
  }

  @Dependency(\.bearerUseCase) private var bearerUseCase
  @Dependency(\.festivalCatalogUseCase) private var catalogUseCase
  @Dependency(\.festivalReceivedPackUseCase) private var receivedPackUseCase
  @Dependency(\.date.now) private var now
  @Dependency(\.calendar) private var calendar
  @Dependency(\.uuid) private var uuid

  public var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case let .view(viewAction):
        return handleViewAction(
          state: &state,
          action: viewAction
        )

      case let .inner(innerAction):
        return handleInnerAction(
          state: &state,
          action: innerAction
        )

      case .delegate:
        return .none
      }
    }
  }
}

extension BearerFestivalAddFeature {
  private func handleViewAction(
    state: inout State,
    action: View
  ) -> Effect<Action> {
    switch action {
    case .onAppear:
      let joined = Set(state.joinedIDs)
      let today = BearerRegisterFeature.dayString(
        now,
        calendar: calendar
      )
      return .run { send in
        let packs = (try? await receivedPackUseCase.receivedPacks()) ?? []
        let catalog = (try? await catalogUseCase.cachedFestivals()) ?? []
        // 예매함(받은 팩)에 담은 끝나지 않은 페스티벌만 보인다.
        let received = BearerRegisterFeature.options(
          packs: packs,
          catalog: catalog,
          today: today
        ).received
        await send(.inner(.loaded(received.filter { !joined.contains($0.id) })))
      }

    case let .festivalTapped(festivalID):
      guard !state.isSaving else { return .none }
      state.errorMessage = nil
      if let index = state.selectedIDs.firstIndex(of: festivalID) {
        state.selectedIDs.remove(at: index)
      } else if state.selectedIDs.count < Self.selectionLimit {
        state.selectedIDs.append(festivalID)
      }
      return .none

    case .addTapped:
      guard state.canAdd else { return .none }
      let festivalIDs = state.selectedIDs
      let key: String
      if let pending = state.pendingKey, pending.festivalIDs == festivalIDs {
        key = pending.key
      } else {
        key = "add-\(uuid().uuidString.lowercased())"
      }
      state.pendingKey = PendingKey(
        festivalIDs: festivalIDs,
        key: key
      )
      state.isSaving = true
      let flagID = state.flagID
      return .run { send in
        do {
          await send(.inner(.added(try await bearerUseCase.addFestivals(
            flagID: flagID,
            festivalIDs: festivalIDs,
            idempotencyKey: key
          ))))
        } catch let error as BearerError {
          await send(.inner(.addFailed(error)))
        } catch {
          await send(.inner(.addFailed(.unavailable)))
        }
      }
    }
  }

  private func handleInnerAction(
    state: inout State,
    action: InnerAction
  ) -> Effect<Action> {
    switch action {
    case let .loaded(options):
      state.options = options
      state.isLoading = false
      return .none

    case let .added(festivals):
      state.isSaving = false
      state.pendingKey = nil
      return .send(.delegate(.added(festivals)))

    case let .addFailed(error):
      state.isSaving = false
      // 응답을 못 받았을 수 있으면 같은 키를 남긴다.
      if error.cause != .offline { state.pendingKey = nil }
      let name = state.options.first { $0.id == error.festivalID }?.name
      state.errorMessage = error.festivalMessage(name: name)
      return .none
    }
  }
}
