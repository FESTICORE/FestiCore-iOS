//
//  MainTabCoordinator.swift
//  FestiCore
//
//  Created by FestiCore on 10/30/26.
//

import AuthDomainInterface
import ComposableArchitecture
import FeatureAssembly
import FestivalDomainInterface
import FestiCoreAnalyticsInterface
import FestiCoreDesignKit
import FestiCoreSharedUI
import Foundation
import FestiCoreUtility
import UIKit

@Reducer
struct MainTabCoordinator {
  typealias Tab = FCTabBar.Tab
  @Dependency(\.analyticsUseCase) private var analyticsUseCase
  @Dependency(\.festivalBookedStore) private var bookedStore
  @Dependency(\.festivalFlagDetailUseCase) private var flagDetailUseCase
  @Dependency(\.date.now) var now
  @Dependency(\.openURL) private var openURL

  @ObservableState
  struct State: Equatable {
    var selectedTab: Tab
    var previousTab: Tab = .live
    var festivalState: FestivalCoordinator.State
    var timetableCoordinatorState = TimetableCoordinator.State()
    var timetableState: TimetableFeature.State {
      get { return timetableCoordinatorState.timetableState }
      set { timetableCoordinatorState.timetableState = newValue }
    }
    var flagCoordinatorState = FlagCoordinator.State()
    /// 깃발 탭 루트의 디렉토리. 축제·계정 동기화가 읽고 쓴다.
    var flagState: FestivalFlagFeature.State {
      get { return flagCoordinatorState.directory }
      set { flagCoordinatorState.directory = newValue }
    }
    /// 마이 탭 스택. 마이 화면과 그 위에 push한 기수 설정 흐름을 가진다.
    var profileCoordinatorState = ProfileCoordinator.State()
    var profileState: ProfileFeature.State {
      get { return profileCoordinatorState.root }
      set { profileCoordinatorState.root = newValue }
    }
    var authFlow = AuthFlowState()
    /// 알림 꺼짐 안내. 거부 결과를 받으면 세션에서 한 번만 띄운다.
    @Presents var notificationSettingsAlert: FCAlertState<FCAlertAction>?
    var hasShownNotificationSettingsAlert = false
    /// 첫 진입 흐름이 메인 탭을 덮는 동안 받은 거부 결과. 덮개가 걷히면 안내를 띄운다.
    var isNotificationSettingsAlertPending = false

    /// 기수 코드를 넣을 페스티벌. 라이브 탭에서 연 페스티벌, 없으면 받은 팩이 하나일 때 그 팩이다.
    var bearerFestivalID: String? {
      if let festivalID = festivalState.routes
        .last(where: { $0.screen.is(\.liveBoard) })?
        .screen.liveBoard?.selectedFestivalID {
        return festivalID
      }
      return profileState.packs.count == 1 ? profileState.packs.first?.id : nil
    }

    /// 모달이 열려도 기존 탭바 공간은 유지해 뒤 화면이 이동하지 않게 한다.
    var shouldReserveTabBarSpace: Bool {
      if selectedTab == .timetable,
         timetableState.destination?.schedulePick != nil || timetableCoordinatorState.setList != nil {
        return false
      }
      if selectedTab == .my, profileCoordinatorState.hidesTabBarForRoute {
        return false
      }
      if selectedTab == .flag, isFlagRoutePushed {
        return false
      }
      return selectedTab != .live
        || (festivalState.routes.count != 1 && !isNotificationInboxOnTop && !isCrewOnTop)
    }

    /// 깃발 탭에서 디렉토리 위에 상세(·옮기기)를 push했다. 맨 아래 삭제·신고 줄이 가리지 않게 탭바 없이 표시한다.
    var isFlagRoutePushed: Bool {
      return flagCoordinatorState.routes.count > 1
    }

    var isNotificationInboxOnTop: Bool {
      return festivalState.routes.last?.screen.is(\.notificationInbox) == true
    }

    /// 크루(S07)·참여 확인(S08)·크루 만들기·준비 안내(S15)는 아래 고정 영역이 있어 탭바 없이 표시한다.
    var isCrewOnTop: Bool {
      guard let screen = festivalState.routes.last?.screen else { return false }
      return screen.is(\.crew)
        || screen.is(\.crewJoin)
        || screen.is(\.crewCreate)
        || screen.is(\.prepSchedule)
        || screen.is(\.prepFlags)
        || screen.is(\.prepChecklist)
    }

    var shouldHideTabBar: Bool {
      if authFlow.presentation != nil { return true }
      switch selectedTab {
      case .live:
        return festivalState.routes.count == 1
          || isNotificationInboxOnTop
          || isCrewOnTop
          || festivalState.routes.last?.screen.liveBoard?.alert != nil
          || festivalState.routes.last?.screen.liveBoard?.festivalSwitcher != nil
      case .timetable:
        return timetableState.destination?.schedulePick != nil
          || timetableState.setDetail != nil
          || timetableCoordinatorState.setList != nil
      case .my:
        // 마이의 공지·약관·팩 상세와 팝업·바텀시트가 떠 있는 동안은 탭바 없이 표시한다.
        return profileState.isProfileOverlayPresented
          || profileCoordinatorState.hidesTabBarForRoute
      case .flag:
        return isFlagRoutePushed
      }
    }

    init(selectedTab: Tab = .live) {
      self.selectedTab = selectedTab
      festivalState = .init()
    }
  }

  @CasePathable
  enum Action {
    case tabTapped(Tab)
    case selectTab(Tab)
    case tabReselected(Tab)
    case openDeeplink(FestiCoreDeeplink)
    case festival(FestivalCoordinator.Action)
    case timetable(TimetableFeature.Action)
    case timetableCoordinator(TimetableCoordinator.Action)
    case flagCoordinator(FlagCoordinator.Action)
    case profileCoordinator(ProfileCoordinator.Action)
    case auth(AuthCoordinator.Action)
    case session(SessionCoordinator.Action)
    case account(AccountCoordinator.Action)
    case authInputsChanged(previous: AuthInputs?, current: AuthInputs)
    case completePendingBookmark(id: String, userID: String, shouldBeBooked: Bool)
    case notificationPermissionResolved(NotificationPermissionResult)
    case notificationSettingsAlert(PresentationAction<FCAlertAction>)
    /// 서버의 차단 목록을 받아 앱의 차단 목록을 채웠다. 이미 받은 목록에서 차단한 깃발을 빼도록 다시 받는다.
    case blockedFlagsLoaded
  }

  private enum CancelID {
    case blockedFlags
  }

  var body: some ReducerOf<Self> {
    Reduce { state, action in
      // 자식 기능이 세션을 바꾸면 같은 액션 안에서 이전 계정의 화면 데이터를 비운다.
      let previousSession = state.authInputs.session
      let effect = features.reduce(
        into: &state,
        action: action
      )
      state.reconcileAccountDisplayData(previousSession: previousSession)
      state.presentPendingNotificationSettingsAlert()
      return effect
    }
  }

  @ReducerBuilder<State, Action>
  private var features: some ReducerOf<Self> {
    Scope(
      state: \.festivalState,
      action: \.festival
    ) {
      FestivalCoordinator()
    }
    Scope(
      state: \.timetableCoordinatorState,
      action: \.timetableCoordinator
    ) {
      TimetableCoordinator()
    }
    Scope(
      state: \.flagCoordinatorState,
      action: \.flagCoordinator
    ) {
      FlagCoordinator()
    }
    Scope(
      state: \.profileCoordinatorState,
      action: \.profileCoordinator
    ) {
      ProfileCoordinator()
    }
    Scope(
      state: \.authFlow,
      action: \.auth
    ) {
      AuthCoordinator()
    }
    Scope(
      state: \.authFlow,
      action: \.session
    ) {
      SessionCoordinator()
    }
    Scope(
      state: \.authFlow,
      action: \.account
    ) {
      AccountCoordinator()
    }

    Reduce { state, action in
      return handleRoute(
        state: &state,
        action: action
      )
    }
    .ifLet(
      \.$notificationSettingsAlert,
      action: \.notificationSettingsAlert
    ) {
      FCConfirmAlert()
    }
  }

  func handleRoute(
    state: inout State,
    action: Action
  ) -> Effect<Action> {
    switch action {
    case let .tabTapped(tab):
      guard tab != state.selectedTab else { return .send(.tabReselected(tab)) }
      let action: AnalyticsButton = switch tab {
      case .live: .tabLive
      case .timetable: .tabTimetable
      case .flag: .tabFlag
      case .my: .tabMy
      }
      analyticsUseCase.track(.uiAction(
        action: action,
        screen: .mainTab
      ))
      return .send(.selectTab(tab))

    case let .selectTab(tab):
      return handleSelectTab(
        state: &state,
        tab: tab
      )

    case .tabReselected:
      return .none

    case let .openDeeplink(deeplink):
      return handleDeeplink(
        state: &state,
        deeplink: deeplink
      )

    case .festival,
         .timetable,
         .timetableCoordinator,
         .flagCoordinator,
         .profileCoordinator,
         .auth,
         .session,
         .account:
      return handleScopeAction(
        state: &state,
        action: action
      )

    case .blockedFlagsLoaded:
      return refreshBlockedFlagLists(state: state)

    case let .authInputsChanged(previous, current):
      return handleAuthInputsChanged(
        state: &state,
        previous: previous,
        current: current
      )

    case let .completePendingBookmark(id, userID, shouldBeBooked):
      return handleCompletePendingBookmark(
        state: &state,
        id: id,
        userID: userID,
        shouldBeBooked: shouldBeBooked
      )

    case let .notificationPermissionResolved(result):
      return handleNotificationPermissionResolved(
        state: &state,
        result: result
      )

    case let .notificationSettingsAlert(action):
      return handleNotificationSettingsAlert(
        state: &state,
        action: action
      )
    }
  }
}

// MARK: - 알림 권한 안내

extension MainTabCoordinator {
  /// 거부 결과만 안내를 예약한다. 허용·조회 실패는 표시 기록을 소모하지 않는다.
  /// 실제 표시는 첫 진입 흐름이 걷힌 뒤 `presentPendingNotificationSettingsAlert()`가 한다.
  func handleNotificationPermissionResolved(
    state: inout State,
    result: NotificationPermissionResult
  ) -> Effect<Action> {
    guard result == .denied, !state.hasShownNotificationSettingsAlert else { return .none }
    state.hasShownNotificationSettingsAlert = true
    state.isNotificationSettingsAlertPending = true
    return .none
  }

  /// 확인은 설정 앱을 열고, 확인·취소 모두 안내를 닫는다.
  func handleNotificationSettingsAlert(
    state: inout State,
    action: PresentationAction<FCAlertAction>
  ) -> Effect<Action> {
    switch action {
    case .presented(.confirmTapped):
      state.notificationSettingsAlert = nil
      guard let url = URL(string: UIApplication.openSettingsURLString) else { return .none }
      return .run { _ in await openURL(url) }

    case .presented(.cancelTapped):
      state.notificationSettingsAlert = nil
      return .none

    case .dismiss:
      return .none
    }
  }
}

extension MainTabCoordinator.State {
  /// 온보딩 뒤 S14 A 첫 진입 화면이 바로 이어지도록, 첫 진입 흐름이 메인 탭을 덮는 동안은 안내를 미룬다.
  mutating func presentPendingNotificationSettingsAlert() {
    guard isNotificationSettingsAlertPending, !authFlow.coversMainTab else { return }
    isNotificationSettingsAlertPending = false
    notificationSettingsAlert = .notificationSettings()
  }
}

// MARK: - 탭·딥링크

extension MainTabCoordinator {
  func handleSelectTab(
    state: inout State,
    tab: Tab
  ) -> Effect<Action> {
    select(
      tab,
      state: &state
    )
    switch tab {
    case .timetable:
      return syncTimetable(
        state: &state,
        appearing: true
      )
    case .flag:
      return syncFlag(state: &state)
    case .live:
      return .send(.festival(.reloadCachedPacks))
    case .my:
      return .none
    }
  }

  /// 위젯·푸시로 연 화면. 축제·크루 초대 경로는 라이브 탭, 깃발 경로는 깃발 탭, 공연 경로는 타임테이블 탭에서 연다.
  func handleDeeplink(
    state: inout State,
    deeplink: FestiCoreDeeplink
  ) -> Effect<Action> {
    switch deeplink {
    case .festivalList:
      select(
        .live,
        state: &state
      )
      return .send(.festival(.showFestivalList))

    case let .festival(id):
      select(
        .live,
        state: &state
      )
      return .send(.festival(.openWidgetFestival(id)))

    case let .set(festivalID, setID):
      // 공연 10분 전 알림: 축제를 고른 뒤 타임테이블에서 그 공연 상세를 연다.
      return .concatenate(
        .send(.festival(.openWidgetFestival(festivalID))),
        .send(.selectTab(.timetable)),
        .send(.timetable(.view(.setTapped(setID))))
      )

    case let .crewInvite(code):
      select(
        .live,
        state: &state
      )
      return .send(.festival(.openCrewInvite(code)))

    case let .flag(id):
      let context = flagDetailContext(state)
      return .concatenate(
        .send(.selectTab(.flag)),
        .send(.flagCoordinator(.navigation(.showDetail(
          flagID: id,
          context: context
        ))))
      )
    }
  }

  func select(
    _ tab: Tab,
    state: inout State
  ) {
    if state.selectedTab != tab { state.previousTab = state.selectedTab }
    state.selectedTab = tab
  }
}

// MARK: - 계정 입력·대기 예약

extension MainTabCoordinator {
  func handleAuthInputsChanged(
    state: inout State,
    previous: AuthInputs?,
    current: AuthInputs
  ) -> Effect<Action> {
    // 기수 등록은 로그인한 사용자의 흐름이라 세션이 바뀌면 마이·가입 스택에서 걷어 낸다.
    if previous?.session != current.session {
      state.profileCoordinatorState.bearer = nil
      state.authFlow.signUpFlow.bearer = nil
      if state.authFlow.presentation == .bearerSetup {
        state.authFlow.presentation = nil
      }
    }
    return .merge(
      synchronizeAuthInputs(
        previous: previous,
        current: current
      ),
      synchronizeBlockedFlags(
        previous: previous,
        current: current
      )
    )
  }

  /// 차단 목록은 계정마다 다르다. 세션이 바뀌면 바로 비우고, 로그인 상태면 서버 목록을 받아 채운 뒤 목록 화면을 다시 받는다.
  /// 이전 계정의 늦은 응답이 새 계정의 목록을 덮지 않게 진행 중인 조회는 취소한다.
  private func synchronizeBlockedFlags(
    previous: AuthInputs?,
    current: AuthInputs
  ) -> Effect<Action> {
    guard previous?.session != current.session else { return .none }
    flagDetailUseCase.clearBlockedFlags()
    guard current.session.hasSession else { return .cancel(id: CancelID.blockedFlags) }
    return .run { [flagDetailUseCase] send in
      do {
        _ = try await flagDetailUseCase.blockedFlagIDs()
        await send(.blockedFlagsLoaded)
      } catch {
        // 받지 못하면 다음 세션 변경이나 앱 시작에 다시 받는다. 차단 목록 없이도 화면은 동작한다.
      }
    }
    .cancellable(
      id: CancelID.blockedFlags,
      cancelInFlight: true
    )
  }

  /// 차단 목록이 바뀐 뒤 보이는 깃발 디렉토리와 열려 있는 라이브 보드가 차단한 깃발을 빼도록 다시 받는다.
  func refreshBlockedFlagLists(state: State) -> Effect<Action> {
    var effects: [Effect<Action>] = []
    // 보이지 않는 디렉토리는 다음에 나타날 때 다시 받으므로 보일 때만 새로 받는다.
    if state.flagState.isVisible {
      effects.append(.send(.flagDirectory(.view(.refresh))))
    }
    if let index = state.festivalState.routes.lastIndex(where: { $0.screen.is(\.liveBoard) }) {
      effects.append(.send(.festival(.router(.routeAction(
        id: index,
        action: .liveBoard(.view(.retryLiveBoard))
      )))))
    }
    return .merge(effects)
  }

  func handleCompletePendingBookmark(
    state: inout State,
    id: String,
    userID: String,
    shouldBeBooked: Bool
  ) -> Effect<Action> {
    guard state.authFlow.verifiedUserID == userID,
          (state.authFlow.profile?.isEligible == true
            || (state.authFlow.profile == nil && bookedStore.offlineEligible(userID))) else { return .none }
    bookedStore.setBookmark(
      id,
      booked: shouldBeBooked,
      for: userID
    )
    return .run { send in
      await send(.festival(.reloadBookmarks(userID: userID)))
      await send(.festival(.bookmarkSaved(
        id: id,
        booked: shouldBeBooked
      )))
    }
  }

  /// 계정 입력의 소유자인 홈에서 각 기능에 필요한 변경만 순서대로 전달한다.
  private func synchronizeAuthInputs(
    previous: AuthInputs?,
    current: AuthInputs
  ) -> Effect<Action> {
    guard previous != current else { return .none }
    return .run { send in
      if previous?.login != current.login, let login = current.login {
        await send(.auth(.login(.view(.contextChanged(
          login.context,
          flowMessage: login.message
        )))))
      }

      if previous?.signUp != current.signUp {
        if let signUp = current.signUp {
          await send(.auth(.signUp(.view(.flowChanged(
            isSubmitting: signUp.isSubmitting,
            message: signUp.message,
            termsUpdateExhausted: signUp.termsUpdateExhausted
          )))))
        } else if previous?.signUp != nil {
          await send(.auth(.signUp(.view(.sheetClosed))))
        }
      }

      if previous?.account != current.account {
        let account = current.account
        await send(.profileCoordinator(.profile(.view(.accountChanged(
          profile: account.profile,
          hasSession: account.hasSession,
          isLoading: account.isLoading,
          message: account.message
        )))))
      }

      let oldSession = previous?.session ?? .init(
        hasSession: false,
        userID: nil
      )
      let session = current.session
      if oldSession != session {
        let accountChanged = oldSession.userID != nil && oldSession.userID != session.userID
        let refreshAccountData = (!oldSession.hasSession && session.hasSession)
          || accountChanged
          || (oldSession.hasSession && !session.hasSession)
        if refreshAccountData {
          await send(.flagDirectory(.view(.accountChanged)))
        }
        if accountChanged || (oldSession.hasSession && !session.hasSession) {
          BearerBoardSnapshot.removeAll()
          await send(.timetable(.view(.accountChanged)))
        }
        await send(.festival(.sessionChanged(
          hasSession: session.hasSession,
          userID: session.userID
        )))
      }
    }
  }
}

extension MainTabCoordinator.Action {
  /// 깃발 탭 루트 디렉토리로 보내는 액션
  static func flagDirectory(_ action: FestivalFlagFeature.Action) -> Self {
    return .flagCoordinator(.router(.routeAction(
      id: 0,
      action: .directory(action)
    )))
  }
}

// MARK: - 계정 화면 데이터

extension MainTabCoordinator.State {
  /// 비동기 입력 액션 전에 개인 데이터가 화면에 남지 않도록 동기 정리한다.
  mutating func clearAccountDisplayData() {
    festivalState.clearAccountData()
    flagState.clearAccountData()
    timetableState.mySetIDs = []
    timetableState.scheduleSync = .idle
    timetableState.isScheduleLimitReached = false
    timetableState.setDetail = nil
    timetableState.destination = nil
    profileState.destination = nil
  }

  /// 확인한 계정이 바뀌면 이전 계정 데이터를 모두 비우고, 새로 로그인하면 비로그인 깃발 목록만 비운다.
  mutating func reconcileAccountDisplayData(previousSession: MainTabCoordinator.AuthInputs.Session) {
    let currentSession = authInputs.session
    if previousSession.userID != nil && previousSession.userID != currentSession.userID {
      clearAccountDisplayData()
    } else if !previousSession.hasSession && currentSession.hasSession {
      flagState.clearAccountData()
    }
  }
}
