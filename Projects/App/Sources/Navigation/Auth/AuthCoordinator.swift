//
//  AuthCoordinator.swift
//  FestiCore
//

import AuthDomainInterface
import AuthInterface
import ComposableArchitecture
import FeatureAssembly
import FestiCoreAnalyticsInterface
import FestivalDomainInterface
import Foundation
import TCAFlow

/// 홈 위에 뜨는 로그인·가입·이전 확인 시트를 맡는다. 로그인 결과는 요청 세대(`generation`)로 확인해 확정하고, 닫은 시트의 임시 세션은 버린다.
@Reducer
struct AuthCoordinator {
  @Dependency(\.authUseCase) var authUseCase
  @Dependency(\.analyticsUseCase) var analyticsUseCase
  @Dependency(\.festivalBookedStore) var bookedStore

  typealias State = AuthFlowState

  // MARK: - Action

  enum Action: ViewAction {
    case view(View)
    case inner(InnerAction)
    case delegate(Delegate)
    case login(LoginFeature.Action)
    case signUp(SignUpAction)
  }

  // MARK: - View

  @CasePathable
  enum View {
    /// 로그인 시트를 연다. 문맥이 없으면 선택한 탭에 맞는 문구를 쓴다.
    case loginRequested(LoginFeature.State.Context?)
    /// 로그인 시트의 로그인 요청(`LoginDelegate.signInRequested`)도 여기서 시트 상태를 확인한다.
    case startLogin(OAuthProvider)
    /// 화면에서 제공자를 이미 고른 로그인. 로그인 시트를 띄우지 않는다.
    case startDirectLogin(OAuthProvider)
    case dismissFlow
    case resolveMigration(Bool)
    case retryTapped
    /// 가입을 마쳤다. 같은 가입 스택에 기수 여부(S14 C)를 push한다.
    case bearerSetupRequested(preferredFestivalID: String?)
  }

  // MARK: - Inner

  @CasePathable
  enum InnerAction {
    case loginCommitted(
      AuthLoginResult,
      generation: Int,
      committed: Bool
    )
    case staleLoginDiscarded
  }

  // MARK: - Delegate

  @CasePathable
  enum Delegate {
    /// 세션 코디네이터에 새 세대의 프로필 조회를 맡긴다.
    case profileFetchRequested(generation: Int)
    /// 가입 제출 결과를 세션 코디네이터의 프로필 갱신으로 넘긴다.
    case signUpSubmitted(
      generation: Int,
      Result<AuthUser, AuthDomainError>
    )
    case retryProfileRequested
    case pendingBookmarkResolved(State.PendingBookmarkResolution)
  }

  // MARK: - SignUp

  @CasePathable
  enum SignUpAction {
    case router(IndexedRouterActionOf<SignUpScreen>)
    /// 가입 경로와 그 위 기수 흐름을 함께 그리는 라우터의 액션. 화면에 따라 `router`·`bearer`로 나눈다.
    case stack(IndexedRouterActionOf<SignUpScreen>)
    case bearer(BearerEntryCoordinator.Action)
    case view(SignUpFeature.View)
  }

  var body: some ReducerOf<Self> {
    Scope(
      state: \.login,
      action: \.login
    ) {
      LoginFeature()
    }
    Reduce { state, action in
      return handleRoute(
        state: &state,
        action: action
      )
    }
    .forEachRoute(
      \.signUpFlow.routes,
      action: \.signUp.router
    )
    .ifLet(
      \.signUpFlow.bearer,
      action: \.signUp.bearer
    ) {
      BearerEntryCoordinator()
    }
  }

  func handleRoute(
    state: inout State,
    action: Action
  ) -> Effect<Action> {
    switch action {
    case let .view(action):
      return handleViewAction(
        state: &state,
        action: action
      )
    case let .inner(action):
      return handleInnerAction(
        state: &state,
        action: action
      )
    case let .login(action):
      return handleLoginAction(
        state: &state,
        action: action
      )
    case let .signUp(action):
      return handleSignUpAction(
        state: &state,
        action: action
      )
    case .delegate:
      return .none
    }
  }
}

extension AuthCoordinator {
  private func handleViewAction(
    state: inout State,
    action: View
  ) -> Effect<Action> {
    switch action {
    case let .loginRequested(context):
      guard !state.isLoading else { return .none }
      state.generation += 1
      state.clearPendingBookmark()
      state.message = nil
      state.loginContextOverride = context
      state.isLaunchFlow = false
      state.presentation = .login
      return .none

    case let .startDirectLogin(provider):
      guard !state.isLoading, state.presentation == nil else { return .none }
      state.generation += 1
      state.clearPendingBookmark()
      state.message = nil
      state.loginContextOverride = nil
      state.isLaunchFlow = false
      state.presentation = .directLogin
      return handleViewAction(
        state: &state,
        action: .startLogin(provider)
      )

    case let .startLogin(provider):
      // 수락한 로그인을 확정하는 동안 새 로그인을 시작하면 두 결과가 서로의 임시 세션을 무효로 만든다.
      guard state.presentation?.acceptsLogin == true, state.pendingCommitSessionID == nil else { return .none }
      state.loginAttemptGeneration = state.generation
      state.message = nil
      // 닫았던 시트에서 시작한 로그인이 아직 진행 중이면 새로 시작하지 않고 그 결과를 이번 시도로 받는다.
      guard !state.login.isSigningIn else { return .none }
      return .send(.login(.view(.signIn(provider))))

    case .dismissFlow:
      // 첫 진입 화면에서 이어진 가입 정보(S14 B)를 뒤로 닫으면 메인 대신 첫 진입 화면으로 돌아간다.
      let returnsToLaunchLogin = state.isLaunchFlow
        && state.presentation == .onboarding
        && state.signUpFlow.bearer == nil
      state.isLaunchFlow = false
      state.clearPendingBookmark()
      state.generation += 1
      if state.accountOperationGeneration == nil {
        state.isLoading = false
      }
      state.loginAttemptGeneration = nil
      state.presentation = returnsToLaunchLogin ? .launchLogin : nil
      state.signUp.resetForDismissal()
      state.signUpFlow.resetNavigation()
      state.signUpFlow.bearer = nil
      state.resetSignUpRetryState()
      let pendingCommit = state.pendingCommitSessionID
      state.pendingCommitSessionID = nil
      // 확정 전이면 임시 세션을 버리고, 이미 확정됐다면 loginCommitted가 그 세션만 되돌린다.
      guard let pendingCommit else { return .none }
      return .run { _ in _ = await authUseCase.discardSession(pendingCommit) }

    case let .resolveMigration(accepted):
      guard state.presentation == .migration, let userID = state.verifiedUserID else { return .none }
      bookedStore.resolveLegacyMigration(
        accepted: accepted,
        for: userID
      )
      state.presentation = nil
      state.isLaunchFlow = false
      return .send(.delegate(.pendingBookmarkResolved(state.resolvePendingBookmark(userID: userID))))

    case .retryTapped:
      return .send(.delegate(.retryProfileRequested))

    case let .bearerSetupRequested(preferredFestivalID):
      guard state.presentation == nil
        || (state.presentation == .bearerSetup && state.signUpFlow.bearer == nil) else { return .none }
      state.presentation = .bearerSetup
      state.signUpFlow.bearerPreferredFestivalID = preferredFestivalID
      state.signUpFlow.bearer = BearerEntryCoordinator.State(
        registerPreferredFestivalID: preferredFestivalID,
        viewerUserID: state.verifiedUserID,
        asksRole: true
      )
      // 가입 정보로 돌아오면 다시 누를 수 있게 제출 중 표시를 끈다.
      return .send(.signUp(.view(.flowChanged(
        isSubmitting: false,
        message: nil,
        termsUpdateExhausted: state.termsUpdateExhausted
      ))))
    }
  }

  private func handleInnerAction(
    state: inout State,
    action: InnerAction
  ) -> Effect<Action> {
    switch action {
    case let .loginCommitted(result, generation, committed):
      guard state.generation == generation, isActiveLoginAttempt(state) else {
        // 확정하는 사이 시트가 닫혔다. 닫은 로그인의 세션은 그 식별자일 때만 되돌린다.
        guard committed, let sessionID = result.sessionID else { return .none }
        return .run { send in
          if await authUseCase.signOut(ifSession: sessionID) {
            await send(.inner(.staleLoginDiscarded))
          }
        }
      }
      state.pendingCommitSessionID = nil
      guard committed else {
        // 저장에 실패한 로그인은 시트를 유지해 다시 시도할 수 있게 한다.
        state.loginAttemptGeneration = nil
        state.isLoading = false
        state.message = State.Message.loginSaveFailed
        return .none
      }
      return .merge(
        acceptLogin(
          result,
          state: &state
        ),
        .run { _ in await AccountDeviceSync().linkDeviceForCurrentUser() }
      )

    case .staleLoginDiscarded:
      // 그 사이 포그라운드 복원이 되돌린 세션을 화면에 반영했다면 저장소 상태를 다시 읽는다.
      guard state.hasSession,
            state.loginAttemptGeneration == nil,
            state.accountOperationGeneration == nil else { return .none }
      return fetchProfile(generation: state.beginRequest())
    }
  }

  private func handleLoginAction(
    state: inout State,
    action: LoginFeature.Action
  ) -> Effect<Action> {
    switch action {
    case let .delegate(.signedIn(result)):
      return receiveSignedIn(
        result,
        state: &state
      )
    case let .delegate(.signInRequested(provider)):
      return handleViewAction(
        state: &state,
        action: .startLogin(provider)
      )
    case .delegate(.closeRequested):
      if state.presentation == .launchLogin {
        analyticsUseCase.track(.uiAction(
          action: .launchGuestContinue,
          screen: .login
        ))
      }
      return handleViewAction(
        state: &state,
        action: .dismissFlow
      )
    case let .inner(.signInFailed(error)):
      // 바로 로그인을 취소하면 아무 화면 없이 끝내고, 실패하면 오류 문구가 보이도록 로그인 시트를 연다.
      guard state.presentation == .directLogin else { return .none }
      switch error {
      case .userCancelled, .requestInProgress:
        return handleViewAction(
          state: &state,
          action: .dismissFlow
        )
      default:
        state.presentation = .login
        return .none
      }
    case .view, .async, .inner:
      return .none
    }
  }

  private func handleSignUpAction(
    state: inout State,
    action: SignUpAction
  ) -> Effect<Action> {
    switch action {
    case .view(.sheetClosed):
      state.signUpFlow.resetNavigation()
      return .send(.signUp(.router(.routeAction(
        id: 0,
        action: .signUp(.view(.sheetClosed))
      ))))

    case let .view(view):
      return .send(.signUp(.router(.routeAction(
        id: 0,
        action: .signUp(.view(view))
      ))))

    case let .stack(.routeAction(
      id: id,
      action: .bearer(bearerAction)
    )):
      return .send(.signUp(.bearer(.router(.routeAction(
        id: id - state.signUpFlow.routes.count,
        action: bearerAction
      )))))

    case let .stack(.routeAction(
      id: id,
      action: screenAction
    )):
      return .send(.signUp(.router(.routeAction(
        id: id,
        action: screenAction
      ))))

    case let .stack(.updateRoutes(routes)):
      guard state.signUpFlow.bearer != nil else { return .send(.signUp(.router(.updateRoutes(routes)))) }
      // 기수 화면을 뒤로 밀면 남은 화면만 두고, 모두 사라지면 가입 정보(B)로 돌아간다.
      let remaining = routes.count - state.signUpFlow.routes.count
      if remaining > 0 {
        state.signUpFlow.bearer?.keepRoutes(remaining)
      } else {
        state.signUpFlow.bearer = nil
      }
      return .none

    case .bearer:
      return .none

    case let .router(.routeAction(
      id: _,
      action: .signUp(.delegate(.legalDocumentRequested(
        url,
        title
      )))
    )):
      guard !state.signUpFlow.routes.contains(where: { $0.screen.is(\.legalDocument) }) else { return .none }
      state.signUpFlow.routes.push(.legalDocument(.init(
        url: url,
        title: title
      )))
      return .none

    case let .router(.routeAction(
      id: _,
      action: .signUp(.delegate(.submitRequested(submission)))
    )):
      // 가입을 마치고 가입 정보로 돌아왔다면 다시 제출하지 않고 기수 여부를 다시 연다.
      if state.presentation == .bearerSetup {
        return handleViewAction(
          state: &state,
          action: .bearerSetupRequested(preferredFestivalID: state.signUpFlow.bearerPreferredFestivalID)
        )
      }
      return submitSignUp(
        submission,
        state: &state
      )

    case .router(.routeAction(
      id: _,
      action: .signUp(.delegate(.closeRequested))
    )):
      return handleViewAction(
        state: &state,
        action: .dismissFlow
      )

    case .router(.routeAction(
      id: _,
      action: .legalDocument(.delegate(.backToRoot))
    )):
      state.signUpFlow.routes.goBack()
      return .none

    case .router:
      return .none
    }
  }
}

// MARK: - 로그인 확정

private extension AuthCoordinator {
  /// 시트가 열려 있고 현재 세대의 로그인 시도일 때만 결과를 받아들인다.
  func isActiveLoginAttempt(_ state: State) -> Bool {
    return state.presentation?.acceptsLogin == true && state.loginAttemptGeneration == state.generation
  }

  func receiveSignedIn(
    _ result: AuthLoginResult,
    state: inout State
  ) -> Effect<Action> {
    let accepted = isActiveLoginAttempt(state)
    guard let sessionID = result.sessionID else {
      guard accepted else { return .none }
      return acceptLogin(
        result,
        state: &state
      )
    }
    guard accepted else {
      // 시트를 닫은 뒤 끝난 로그인은 확정하지 않고 그 임시 세션만 버린다.
      return .run { _ in _ = await authUseCase.discardSession(sessionID) }
    }
    state.pendingCommitSessionID = sessionID
    let generation = state.generation
    return .run { send in
      let committed = await authUseCase.commitSession(sessionID)
      await send(.inner(.loginCommitted(
        result,
        generation: generation,
        committed: committed
      )))
    }
  }

  /// 세션이 바뀐 같은 액션 안에서 `MainTabCoordinator.body`가 `reconcileAccountDisplayData`로 이전 계정의 화면 데이터를 정리한다.
  func acceptLogin(
    _ result: AuthLoginResult,
    state: inout State
  ) -> Effect<Action> {
    if state.isAccountChanged(to: result.user.id) { state.clearPendingBookmark() }
    state.dropPendingBookmark(notOwnedBy: result.user.id)
    state.verifiedUserID = result.user.id
    state.hasSession = true
    state.profile = nil
    // 첫 진입 화면의 로그인이면 계정 확인·가입을 마칠 때까지 메인 탭을 덮는다.
    state.isLaunchFlow = state.presentation == .launchLogin
    state.presentation = nil
    state.loginAttemptGeneration = nil
    // 로그인이 확정된 직후 사용자 ID를 분석 도구에 연결하고, 신규 계정이면 sign_up을 남긴다.
    analyticsUseCase.identify(
      result.user.id,
      result.user.provider
    )
    analyticsUseCase.track(.festivalJourney(AnalyticsJourneyEvent(action: .loginCompleted)))
    if result.newUser, let provider = AnalyticsProvider(rawValue: result.user.provider) {
      analyticsUseCase.track(.signUp(method: provider))
    }
    return fetchProfile(generation: state.beginRequest())
  }

  func fetchProfile(generation: Int) -> Effect<Action> {
    return .send(.delegate(.profileFetchRequested(generation: generation)))
  }
}

// MARK: - 가입·이전

private extension AuthCoordinator {
  func submitSignUp(
    _ submission: SignUpSubmission,
    state: inout State
  ) -> Effect<Action> {
    guard state.presentation == .onboarding,
          let profile = state.profile,
          state.signUp.acceptedTerms,
          state.signUp.consentedVersion == profile.currentTermsVersion,
          !state.termsUpdateExhausted,
          !state.isLoading else { return .none }
    guard submission.isNicknameValid else {
      state.message = State.Message.invalidNickname
      return .none
    }
    state.isLoading = true
    state.message = nil
    let generation = state.generation
    let nickname = submission.nickname
    let pushOptIn = submission.pushOptIn
    return .run { send in
      do {
        let user = try await authUseCase.updateProfile(
          nickname: nickname,
          termsVersion: profile.currentTermsVersion,
          pushOptIn: pushOptIn
        )
        await send(.delegate(.signUpSubmitted(
          generation: generation,
          .success(user)
        )))
      } catch {
        await send(.delegate(.signUpSubmitted(
          generation: generation,
          .failure(SessionCoordinator.authFailure(error))
        )))
      }
    }
  }
}

// MARK: - 가입 시트 경로

extension AuthCoordinator {
  /// 가입 화면을 루트로 두고 약관 상세를 그 위에 쌓는 가입 시트의 push 경로
  @ObservableState
  struct SignUpFlow: Equatable {
    var routes: [Route<SignUpScreen.State>]
    /// 가입을 마친 뒤 같은 스택에 이어 push하는 기수 여부·깃발 등록·저장 완료(S14 C~E)
    var bearer: BearerEntryCoordinator.State?
    /// 기수 여부를 다시 열 때 등록 화면이 먼저 고를 페스티벌
    var bearerPreferredFestivalID: String?

    init(signUp: SignUpFeature.State = .init()) {
      routes = [.root(
        .signUp(signUp),
        embedInNavigationView: true
      )]
    }

    var signUp: SignUpFeature.State {
      get {
        guard let root = routes.first, case let .signUp(signUp) = root.screen else {
          preconditionFailure("회원가입 흐름에는 가입 화면이 루트로 있어야 합니다")
        }
        return signUp
      }
      set {
        guard !routes.isEmpty, routes[0].screen.is(\.signUp) else {
          preconditionFailure("회원가입 흐름에는 가입 화면이 루트로 있어야 합니다")
        }
        routes[0].screen = .signUp(newValue)
      }
    }

    /// 가입 경로 위에 기수 흐름을 이어 붙인 화면 경로
    var stackRoutes: [Route<SignUpScreen.State>] {
      let bearerRoutes = bearer?.pushedRoutes { SignUpScreen.State.bearer($0) } ?? []
      return routes + bearerRoutes
    }

    /// 약관 상세만 걷어 낸다. 기수 흐름은 시트를 닫을 때(`dismissFlow`) 함께 지운다.
    mutating func resetNavigation() {
      routes.removeAll { !$0.screen.is(\.signUp) }
    }
  }

  @Reducer
  enum SignUpScreen {
    case signUp(SignUpFeature)
    case legalDocument(WebFeature)
    /// 가입 뒤 기수 화면. 상태는 `SignUpFlow.bearer`가 가진다.
    case bearer(BearerEntryStep)
  }
}

extension AuthCoordinator.SignUpScreen.State: Equatable {}
