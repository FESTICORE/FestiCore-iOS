//
//  SplashFeature.swift
//  FestiCore
//
//  Created by FestiCore on 10/28/26.
//

import Foundation

import AppUpdateDomainInterface
import ComposableArchitecture
import FestiCoreLogger
import FestiCoreSharedUI

@Reducer
struct SplashFeature {
  @ObservableState
  struct State: Equatable {
    var hasStarted = false
    var didComplete = false
    var isAnimationFinished = false
    var isUpdateCheckCompleted = false
    var appStoreURL = ""
    @Presents var customAlert: FCAlertState<FCAlertAction>?
  }

  @CasePathable
  enum Action: ViewAction {
    case view(View)
    case async(AsyncAction)
    case inner(InnerAction)
    case scope(ScopeAction)
    case delegate(DelegateAction)
  }

  enum View {
    case onAppear
  }

  @CasePathable
  enum AsyncAction {
    case waitForAnimation
    case checkAppUpdate
  }

  @CasePathable
  enum InnerAction {
    case animationFinished
    case checkAppUpdateResponse(Result<AppUpdateInfo?, AppUpdateError>)
  }

  @CasePathable
  enum ScopeAction {
    case customAlert(PresentationAction<FCAlertAction>)
  }

  @CasePathable
  enum DelegateAction {
    case presentHome
  }

  private enum CancelID { case checkAppUpdate }

  @Dependency(\.continuousClock) private var clock
  @Dependency(\.appUpdateUseCase) private var appUpdateUseCase
  @Dependency(\.openURL) private var openURL

  var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case let .view(viewAction):
        return handleViewAction(state: &state, action: viewAction)

      case let .async(asyncAction):
        return handleAsyncAction(state: &state, action: asyncAction)

      case let .inner(innerAction):
        return handleInnerAction(state: &state, action: innerAction)

      case let .scope(scopeAction):
        return handleScopeAction(
          state: &state,
          action: scopeAction
        )

      case .delegate:
        return .none
      }
    }
    .ifLet(
      \.$customAlert,
      action: \.scope.customAlert
    ) { EmptyReducer() }
  }
}

private extension SplashFeature {
  func handleViewAction(
    state: inout State,
    action: View
  ) -> Effect<Action> {
    guard !state.hasStarted else { return .none }
    state.hasStarted = true
    // 애니메이션과 App Store 버전 확인을 함께 시작하고 둘 다 끝나야 다음 화면으로 넘긴다.
    return .merge(
      .send(.async(.waitForAnimation)),
      .send(.async(.checkAppUpdate))
    )
  }

  func handleAsyncAction(
    state: inout State,
    action: AsyncAction
  ) -> Effect<Action> {
    switch action {
    case .waitForAnimation:
      guard state.hasStarted, !state.didComplete else { return .none }
      return .run { send in
        try await clock.sleep(for: .seconds(2))
        await send(.inner(.animationFinished))
      }

    case .checkAppUpdate:
      guard state.hasStarted, !state.isUpdateCheckCompleted else { return .none }
      return .run { send in
        do throws(AppUpdateError) {
          let updateInfo = try await appUpdateUseCase.checkForUpdate()
          await send(.inner(.checkAppUpdateResponse(.success(updateInfo))))
        } catch {
          await send(.inner(.checkAppUpdateResponse(.failure(error))))
        }
      }
      .cancellable(
        id: CancelID.checkAppUpdate,
        cancelInFlight: true
      )
    }
  }

  func handleInnerAction(
    state: inout State,
    action: InnerAction
  ) -> Effect<Action> {
    switch action {
    case .animationFinished:
      guard state.hasStarted, !state.isAnimationFinished else { return .none }
      state.isAnimationFinished = true
      return presentHomeIfReady(state: &state)

    case let .checkAppUpdateResponse(result):
      guard state.hasStarted, !state.isUpdateCheckCompleted else { return .none }
      state.isUpdateCheckCompleted = true

      switch result {
      case let .success(updateInfo?):
        // 새 버전이 있으면 안내 팝업을 띄우고, 사용자가 고를 때까지 다음 화면으로 넘기지 않는다.
        state.appStoreURL = updateInfo.appStoreURL
        state.customAlert = .appUpdate(version: updateInfo.displayVersion)
        return .none

      case .success(nil):
        return presentHomeIfReady(state: &state)

      case let .failure(error):
        // 조회에 실패해도 앱 사용을 막지 않는다.
        FestiCoreLogger.error(
          "[Splash] 앱 업데이트 확인 실패: \(error.localizedDescription)",
          category: .app
        )
        return presentHomeIfReady(state: &state)
      }
    }
  }

  func handleScopeAction(
    state: inout State,
    action: ScopeAction
  ) -> Effect<Action> {
    switch action {
    case .customAlert(.presented(.confirmTapped)):
      // App Store 앱 페이지로 이동한다. 다음 화면으로는 넘기지 않는다(Attendance_iOS와 같다).
      state.customAlert = nil
      guard let url = URL(string: state.appStoreURL) else { return .none }
      return .run { _ in await openURL(url) }

    case .customAlert(.presented(.cancelTapped)):
      // "나중에 할게요"는 팝업을 닫고 원래 시작 흐름을 이어간다.
      state.customAlert = nil
      return presentHomeIfReady(state: &state)

    case .customAlert(.dismiss):
      return .none
    }
  }

  /// 애니메이션과 업데이트 확인이 모두 끝났고 안내 팝업이 없을 때 한 번만 다음 화면을 요청한다.
  func presentHomeIfReady(state: inout State) -> Effect<Action> {
    guard state.isAnimationFinished,
          state.isUpdateCheckCompleted,
          state.customAlert == nil,
          !state.didComplete else { return .none }
    state.didComplete = true
    return .send(.delegate(.presentHome))
  }
}
