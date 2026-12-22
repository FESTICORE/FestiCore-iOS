//
//  MainTabCoordinator+Scope.swift
//  FestiCore
//
//  Created by FestiCore on 11/11/26.
//

import ComposableArchitecture
import FeatureAssembly

// MARK: - 하위 기능 알림

extension MainTabCoordinator {
  /// 각 탭과 계정 흐름의 하위 기능이 보낸 액션을 기능별 처리 함수로 나눈다.
  func handleScopeAction(
    state: inout State,
    action: Action
  ) -> Effect<Action> {
    switch action {
    case let .festival(festivalAction):
      return handleFestivalScope(
        state: &state,
        action: festivalAction
      )

    case let .timetable(timetableAction):
      return .send(.timetableCoordinator(.timetable(timetableAction)))

    case let .timetableCoordinator(timetableAction):
      return handleTimetableScope(
        state: &state,
        action: timetableAction
      )

    case let .flagCoordinator(flagAction):
      return handleFlagScope(
        state: &state,
        action: flagAction
      )

    case let .profileCoordinator(profileAction):
      return handleProfileScope(
        state: &state,
        action: profileAction
      )

    case let .auth(.signUp(.bearer(.delegate(delegate)))):
      return handleBearerDelegate(
        state: &state,
        host: .signUp,
        delegate: delegate
      )

    case let .auth(authAction):
      return handleAuthScope(action: authAction)

    case let .session(sessionAction):
      return handleSessionScope(
        state: &state,
        action: sessionAction
      )

    case let .account(accountAction):
      return handleAccountScope(
        state: &state,
        action: accountAction
      )

    default:
      return .none
    }
  }
}

// MARK: - 라이브 탭

extension MainTabCoordinator {
  func handleFestivalScope(
    state: inout State,
    action: FestivalCoordinator.Action
  ) -> Effect<Action> {
    switch action {
    case .delegate(.loginRequested):
      return .send(.auth(.view(.loginRequested(nil))))

    case let .delegate(.bookmarkRequested(id)):
      // 예약 요청도 다른 축제 동작처럼 선택한 탭을 먼저 맞춘 뒤 프로필 확인을 시작한다.
      return .merge(
        syncSelectedTab(state: &state),
        .send(.session(.view(.bookmarkRequested(
          id: id,
          displayedAsBooked: flagBoard(state)?.bookedFestivalIDs.contains(id) == true
        ))))
      )

    case .delegate(.timetableRequested):
      return .send(.selectTab(.timetable))

    case .delegate(.lockScreenSettingsRequested):
      return .concatenate(
        .send(.selectTab(.my)),
        .send(.profileCoordinator(.profile(.view(.lockScreenSettingsRequested))))
      )

    case .delegate(.flagTabRequested):
      return .send(.selectTab(.flag))

    case .delegate(.crewLoginRequested):
      return .send(.auth(.view(.loginRequested(.crew))))

    case let .delegate(.crewJoinLoginRequested(crewName)):
      return .send(.auth(.view(.loginRequested(.crewJoin(crewName: crewName)))))

    case .delegate(.followLoginRequested):
      return .send(.auth(.view(.loginRequested(.follow))))

    case .delegate(.termsAcceptanceRequested):
      return .send(.session(.view(.retryProfile)))

    case let .delegate(.prepScheduleSaved(festivalID, setIDs)):
      // 준비 안내에서 저장한 내 일정을 같은 페스티벌의 타임테이블과 라이브 보드에 반영한다.
      let timetableEffect: Effect<Action> = state.timetableState.festivalID == festivalID
        ? .send(.timetable(.view(.mySetIDsChanged(setIDs))))
        : .none
      return .merge(
        timetableEffect,
        .send(.festival(.myScheduleSaved(
          festivalID: festivalID,
          setIDs: setIDs
        )))
      )

    case .delegate(.flagDirectoryRequested):
      return .send(.selectTab(.flag))

    case let .delegate(.packDirectionsRequested(festivalID, title)):
      return .concatenate(
        .send(.selectTab(.my)),
        .send(.profileCoordinator(.profile(.view(.openPackDirections(
          festivalID: festivalID,
          title: title
        )))))
      )

    default:
      return syncSelectedTab(state: &state)
    }
  }
}

// MARK: - 타임테이블 탭

extension MainTabCoordinator {
  func handleTimetableScope(
    state: inout State,
    action: TimetableCoordinator.Action
  ) -> Effect<Action> {
    switch action {
    case let .delegate(.scheduleSaved(id, ids)):
      return .send(.festival(.myScheduleSaved(
        festivalID: id,
        setIDs: ids
      )))

    case .delegate(.lockScreenSettingsRequested):
      return .concatenate(
        .send(.selectTab(.my)),
        .send(.profileCoordinator(.profile(.view(.lockScreenSettingsRequested))))
      )

    case .delegate(.retry):
      guard let index = state.festivalState.routes.lastIndex(where: { $0.screen.is(\.liveBoard) }) else {
        return .none
      }
      return .send(.festival(.router(.routeAction(
        id: index,
        action: .liveBoard(.view(.onlineDetailOnAppear))
      ))))

    default:
      return .none
    }
  }
}

// MARK: - 깃발 탭

extension MainTabCoordinator {
  func handleFlagScope(
    state: inout State,
    action: FlagCoordinator.Action
  ) -> Effect<Action> {
    switch action {
    case let .delegate(.detailRequested(flagID)):
      return .send(.flagCoordinator(.navigation(.showDetail(
        flagID: flagID,
        context: flagDetailContext(state)
      ))))

    case .delegate(.loginRequested):
      return .send(.auth(.view(.loginRequested(nil))))

    case .delegate(.followLoginRequested):
      return .send(.auth(.view(.loginRequested(.follow))))

    case .delegate(.reportLoginRequested):
      return .send(.auth(.view(.loginRequested(.report))))

    case .delegate(.termsAcceptanceRequested):
      return .send(.session(.view(.retryProfile)))

    case .delegate(.flagBlocked):
      return refreshBlockedFlagLists(state: state)

    case .delegate(.flagDeleted):
      // Figma S05 J-2: 삭제하면 마이로 돌아간다.
      // 지운 깃발이 디렉토리·라이브 보드·마이 내 깃발에 남지 않게 다시 읽는다.
      return .merge(
        .send(.selectTab(.my)),
        refreshBlockedFlagLists(state: state),
        .send(.profileCoordinator(.profile(.view(.bearerFlagsRefreshRequested))))
      )

    case let .delegate(.bearerBoardRequested(
      festivalID,
      flagID,
      opensZonePicker
    )):
      return .send(.flagCoordinator(.navigation(.showBearerBoard(
        festivalID: festivalID,
        flagID: flagID,
        viewerUserID: state.authFlow.verifiedUserID,
        opensZonePicker: opensZonePicker
      ))))

    case let .delegate(.festivalFlagRequested(
      flagID,
      festivalID
    )):
      return .send(.flagCoordinator(.navigation(.showDetail(
        flagID: flagID,
        context: flagDetailContext(
          state,
          festivalID: festivalID
        )
      ))))

    case let .delegate(.profileEditRequested(
      festivalID,
      flagID,
      isOwner
    )):
      state.profileCoordinatorState.bearer = BearerEntryCoordinator.State(
        festivalID: festivalID,
        flagID: flagID,
        viewerUserID: state.authFlow.verifiedUserID,
        opensBoard: false,
        isOwner: isOwner
      )
      return .send(.selectTab(.my))

    case .delegate(.blockedListRequested):
      return .concatenate(
        .send(.selectTab(.my)),
        .send(.profileCoordinator(.profile(.view(.blockedListRequested))))
      )

    default:
      return .none
    }
  }
}

// MARK: - 마이 탭

extension MainTabCoordinator {
  func handleProfileScope(
    state: inout State,
    action: ProfileCoordinator.Action
  ) -> Effect<Action> {
    switch action {
    case .profile(.delegate(.loginRequested)):
      return .send(.auth(.view(.loginRequested(nil))))

    case let .profile(.delegate(.socialLoginRequested(provider))):
      // 카드에서 제공자를 이미 골랐으니 로그인 시트 없이 바로 Apple·Google 로그인을 시작한다.
      return .send(.auth(.view(.startDirectLogin(provider))))

    case let .profile(.delegate(.blocksChanged(userID))):
      let refreshLists = refreshBlockedFlagLists(state: state)
      guard let userID else { return refreshLists }
      let refreshCrews: [Effect<Action>] = state.festivalState.routes.enumerated().compactMap { index, route in
        guard route.screen.is(\.crew) else { return nil }
        return .send(.festival(.router(.routeAction(
          id: index,
          action: .crew(.inner(.memberUnblocked(userID: userID)))
        ))))
      }
      return .merge([refreshLists] + refreshCrews)

    case .profile(.delegate(.bearerRequested)):
      return handleBearerRequested(state: &state)

    case let .profile(.delegate(.flagDetailRequested(
      flagID,
      festivalID
    ))):
      // Figma 마이 D: 깃발 줄은 상세(S05 J)를 연다. 상세는 깃발 탭 경로에 있다.
      return .concatenate(
        .send(.selectTab(.flag)),
        .send(.flagCoordinator(.navigation(.showDetail(
          flagID: flagID,
          context: flagDetailContext(
            state,
            festivalID: festivalID
          )
        ))))
      )

    case .profile(.delegate(.festivalListRequested)):
      return handleDeeplink(
        state: &state,
        deeplink: .festivalList
      )

    case .profile(.delegate(.profileRefreshRequested)):
      return .send(.session(.view(.retryProfile)))

    case .profile(.delegate(.logoutRequested)):
      return .send(.account(.view(.signOutRequested)))

    case .profile(.delegate(.withdrawRequested)):
      return .send(.account(.view(.withdrawRequested)))

    case let .profile(.delegate(.profileUpdated(user))):
      return .send(.session(.view(.profileUpdated(user))))

    case let .profile(.delegate(.bearerModeUpdated(
      userID,
      enabled
    ))):
      return .send(.session(.view(.bearerModeUpdated(
        userID: userID,
        enabled: enabled
      ))))

    case .profile(.destination(.presented(.packDetail(.delegate(.packDeleted))))),
         .profile(.destination(.presented(.packDetail(.delegate(.packChanged))))):
      return .send(.festival(.reloadCachedPacks))

    case let .bearer(.delegate(delegate)):
      return handleBearerDelegate(
        state: &state,
        host: .my,
        delegate: delegate
      )

    default:
      return .none
    }
  }

  /// 기수 흐름을 이어 push한 스택. 마이는 기수 화면만 걷어 내고, 가입은 가입 시트까지 닫는다.
  enum BearerHost {
    case my
    case signUp
  }

  func handleBearerDelegate(
    state: inout State,
    host: BearerHost,
    delegate: BearerEntryCoordinator.Delegate
  ) -> Effect<Action> {
    // 등록·수정한 깃발이 마이 내 깃발 카드에 바로 보이게 다시 읽는다.
    let refreshFlags: Effect<Action> = .send(.profileCoordinator(.profile(.view(.bearerFlagsRefreshRequested))))
    switch delegate {
    case .backRequested:
      // Figma S14 C: 가입 스택은 기수 여부를 걷어 내고 가입 정보(B)로 돌아간다.
      switch host {
      case .my:
        state.profileCoordinatorState.bearer = nil
        return refreshFlags
      case .signUp:
        state.authFlow.signUpFlow.bearer = nil
        return .none
      }

    case .closeRequested:
      return .merge(
        closeBearerFlow(
          state: &state,
          host: host
        ),
        refreshFlags
      )

    case .flagDeleted:
      // 지운 깃발이 디렉토리·라이브 보드·마이 내 깃발에 남지 않게 흐름을 닫고 다시 읽는다.
      // 상세의 ⋯ 메뉴에서 연 수정이면 지운 깃발의 상세도 걷고 마이에 머문다(S05 J-2).
      let deletedFlagID = state.profileCoordinatorState.bearer?.routes.first?.screen.profile?.flagID
      let removeDetail: Effect<Action> = deletedFlagID.map {
        Effect<Action>.send(.flagCoordinator(.navigation(.removeDeletedFlag($0))))
      } ?? .none
      return .merge(
        removeDetail,
        closeBearerFlow(
          state: &state,
          host: host
        ),
        refreshFlags,
        refreshBlockedFlagLists(state: state)
      )

    case let .festivalPinRequested(festivalID):
      // Figma S14 E: 깃발을 만든 페스티벌을 자동으로 핀해 라이브 탭이 그 페스티벌로 열린다.
      // 등록하면 서버가 기수 모드를 켜므로 마이에서 연 흐름은 계정 정보를 다시 읽어 '내 역할' 토글을 맞춘다.
      // 가입 흐름은 기수 설정 중이라 계정을 다시 확인하지 않는다.
      let refreshProfile: Effect<Action> = host == .my ? .send(.session(.view(.retryProfile))) : .none
      return .merge(
        .send(.festival(.pinFestival(festivalID))),
        refreshFlags,
        refreshProfile
      )

    case let .packRequested(festivalID):
      // 팩 받기 카드는 그 페스티벌 라이브 보드 맨 위에 있다.
      let close = closeBearerFlow(
        state: &state,
        host: host
      )
      select(
        .live,
        state: &state
      )
      return .concatenate(
        close,
        .send(.festival(.showFestivalList)),
        .send(.festival(.pinFestival(festivalID)))
      )
    }
  }

  /// 마이 스택은 기수 화면만 걷어 내고, 가입 스택은 가입 시트를 닫아 경로를 정리한다.
  private func closeBearerFlow(
    state: inout State,
    host: BearerHost
  ) -> Effect<Action> {
    switch host {
    case .my:
      state.profileCoordinatorState.bearer = nil
      return .none
    case .signUp:
      return .send(.auth(.view(.dismissFlow)))
    }
  }

  /// 마이 '기수이신가요?'·'다른 페스티벌 깃발 만들기'는 코드 없는 깃발 등록(S14 D)을 연다. 로그인과 가입 완료가 필요하다.
  /// 페스티벌은 등록 화면에서 고르고, 라이브 탭에서 연 페스티벌을 먼저 골라 둔다.
  private func handleBearerRequested(state: inout State) -> Effect<Action> {
    guard state.authFlow.hasSession else { return .send(.auth(.view(.loginRequested(nil)))) }
    // 가입 정보·약관을 마치지 않은 계정은 프로필을 다시 읽어 가입 화면(S14 B)부터 띄운다.
    guard state.authFlow.profile?.isEligible == true else {
      return .send(.session(.view(.fetchProfile(generation: state.authFlow.beginRequest()))))
    }
    state.profileCoordinatorState.bearer = BearerEntryCoordinator.State(
      registerPreferredFestivalID: state.bearerFestivalID,
      viewerUserID: state.authFlow.verifiedUserID,
      asksRole: false
    )
    return .none
  }
}

// MARK: - 로그인·세션·계정

extension MainTabCoordinator {
  func handleAuthScope(action: AuthCoordinator.Action) -> Effect<Action> {
    guard case let .delegate(delegate) = action else { return .none }
    switch delegate {
    case let .profileFetchRequested(generation):
      return .send(.session(.view(.fetchProfile(generation: generation))))

    case let .signUpSubmitted(generation, result):
      return .send(.session(.view(.signUpSubmitted(
        generation: generation,
        result
      ))))

    case .retryProfileRequested:
      return .send(.session(.view(.retryProfile)))

    case let .pendingBookmarkResolved(resolution):
      return resolvePendingBookmark(resolution)
    }
  }

  func handleSessionScope(
    state: inout State,
    action: SessionCoordinator.Action
  ) -> Effect<Action> {
    guard case let .delegate(delegate) = action else { return .none }
    switch delegate {
    case .accountDataCleared:
      state.clearAccountDisplayData()
      return .send(.festival(.accountChanged))

    case .accountChanged:
      return .send(.festival(.accountChanged))

    case let .bookmarksReloadRequested(userID):
      return .send(.festival(.reloadBookmarks(userID: userID)))

    case let .pendingBookmarkResolved(resolution):
      return resolvePendingBookmark(resolution)

    case .accountOperationInterrupted:
      // 계정 작업이 같은 홈 범위에 있어 그 효과를 바로 취소한다.
      return .send(.account(.view(.cancelOperation)))

    case .signUpCompleted:
      // Figma S14 C·C2: 가입 직후 같은 가입 스택에 기수 여부를 push하고, 기수면 코드 없는 깃발 등록(D)으로 잇는다.
      return .send(.auth(.view(.bearerSetupRequested(preferredFestivalID: state.bearerFestivalID))))
    }
  }

  func handleAccountScope(
    state: inout State,
    action: AccountCoordinator.Action
  ) -> Effect<Action> {
    switch action {
    case .delegate(.accountDataCleared):
      state.clearAccountDisplayData()
      return .send(.festival(.accountChanged))

    case .delegate(.sessionExpired):
      return .send(.session(.view(.sessionExpired)))

    default:
      return .none
    }
  }

  /// 세션·로그인 코디네이터가 정한 대로 대기 예약을 계정에 반영하거나 예약 목록만 다시 읽는다.
  private func resolvePendingBookmark(_ resolution: AuthFlowState.PendingBookmarkResolution) -> Effect<Action> {
    switch resolution {
    case let .reloadBookmarks(userID):
      return .send(.festival(.reloadBookmarks(userID: userID)))

    case let .complete(id, userID, shouldBeBooked):
      return .send(.completePendingBookmark(
        id: id,
        userID: userID,
        shouldBeBooked: shouldBeBooked
      ))
    }
  }
}
