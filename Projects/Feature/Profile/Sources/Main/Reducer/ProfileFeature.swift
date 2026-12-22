//
//  ProfileFeature.swift
//  Profile
//
//  Created by FestiCore on 10/30/26.
//

import AuthDomainInterface
import BearerDomainInterface
import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreSharedUI
import FestiCoreStorageInterface
import FestivalDomainInterface
import Foundation
import ProfileInterface
import Web
import WebInterface

@Reducer
public struct ProfileFeature {
  public init() {}

  @ObservableState
  public struct State: Equatable {
    /// 앱이 `accountChanged`로 알려 주는 계정 상태
    public var profile: AuthProfile?
    public var hasSession = false
    public var isLoading = false
    public var message: String?
    /// 기기에 받아 둔 팩
    public var packs: [FestivalReceivedPack] = []
    /// 새 버전이 있는 팩의 바뀐 공연 수(내 버전 기준). 읽지 못하면 비워 두고 버전만 보인다.
    public var packChangedSets: [String: Int] = [:]
    public var packLoad = PackLoad.idle
    /// More D 내 깃발. 로그인했을 때만 읽는다.
    public var bearerFlags = BearerFlagsLoad.idle
    /// 기수 모드 변경을 요청한 계정. 요청 중이면 토글을 막고, 다른 계정의 응답은 버린다.
    public var bearerModeRequestUserID: String?
    /// 내 깃발 목록을 확인하기 전에 누른 켜기. 목록을 읽은 뒤 이어서 처리한다.
    public var isBearerModeOnPending = false
    /// 기수 모드를 바꾸지 못했을 때 '내 역할' 그룹 아래에 보이는 오류
    public var bearerModeMessage: String?
    /// 아직 연결되지 않은 이동은 누를 수 없게 둔다.
    public var isSearchAvailable = false
    /// 팝업과 마이 화면의 하위 목적지
    @Presents public var destination: Destination.State?

    /// 로그인하지 않았으면 맨 위에 로그인 유도 카드를 보인다. 계정 상태를 확인하는 동안에는 숨긴다.
    public var showsLoginPrompt: Bool {
      return profile == nil && !hasSession && !isLoading
    }

    /// Figma More A·D: '내 역할' 그룹은 로그인해 계정 정보를 받았을 때만 맨 위에 둔다.
    public var showsRoleSection: Bool {
      return profile != nil
    }

    /// 요청 중이거나 내 깃발 확인을 기다리는 동안 토글을 막는다.
    public var isBearerModeUpdating: Bool {
      return bearerModeRequestUserID != nil || isBearerModeOnPending
    }

    /// '내 역할' 토글 값. 서버 기본값이 켜짐이라, 내가 소유한 깃발이 없다고 확인되면 관객으로 본다.
    public var isBearerMode: Bool {
      guard let profile, profile.bearerMode else { return false }
      guard case let .loaded(flags) = bearerFlags else { return true }
      return flags.contains { $0.isOwner }
    }

    /// Figma More D "내 깃발" 목록. 서버가 최근 등록순으로 준다.
    /// 기수 모드를 끈 관객(More A)에게는 '내 깃발' 그룹을 두지 않는다.
    public var myFlags: [BearerOwnedFlag] {
      guard hasSession || profile != nil,
            profile?.bearerMode != false,
            case let .loaded(flags) = bearerFlags else { return [] }
      // 페스티벌마다 행이 있어도 깃발 하나는 한 줄이다.
      var groups: Set<String> = []
      let grouped = Dictionary(
        grouping: flags,
        by: \.groupID
      )
      return flags
        .filter { groups.insert($0.groupID).inserted }
        .map { Self.representative(grouped[$0.groupID] ?? [$0]) ?? $0 }
    }

    /// 묶음의 대표 행. 운영 중·쉬는 중인 행이 먼저고, 없으면 끝나지 않은 것 중 시작일이 가장 가까운 행이다.
    private static func representative(_ rows: [BearerOwnedFlag]) -> BearerOwnedFlag? {
      guard rows.count > 1 else { return rows.first }
      if let running = rows.first(where: { $0.lifecycle == .active || $0.lifecycle == .resting }) {
        return running
      }
      @Dependency(\.date.now) var now
      let formatter = DateFormatter()
      formatter.locale = Locale(identifier: "en_US_POSIX")
      formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
      formatter.dateFormat = "yyyy-MM-dd"
      let today = formatter.string(from: now)
      return rows
        .compactMap { row -> (row: BearerOwnedFlag, startDate: String)? in
          let festival = row.festivals.first { $0.festivalID == row.festivalID }
          if let endDate = festival?.endDate, endDate < today { return nil }
          guard let startDate = festival?.startDate else { return nil }
          return (
            row,
            startDate
          )
        }
        .min { $0.startDate < $1.startDate }?
        .row
    }

    public init() {}
  }

  /// 받은 팩 목록을 읽는 상태. 처음 읽는 동안만 스켈레톤을 보인다.
  public enum PackLoad: Equatable {
    case idle
    case loading
    case loaded
    case failed
  }

  /// 내가 기수인 깃발을 읽는 상태
  public enum BearerFlagsLoad: Equatable {
    case idle
    case loading
    case loaded([BearerOwnedFlag])
    case failed
  }

  private enum CancelID { case packs, bearerFlags, bearerMode }

  @Reducer
  public enum Destination {
    case alert(FCConfirmAlert)
    case packDetail(PackDetailFeature)
    case settings(SettingsHomeFeature)
  }

  @CasePathable
  public enum Action: ViewAction, Equatable {
    case destination(PresentationAction<Destination.Action>)
    case view(View)
    case async(AsyncAction)
    case inner(InnerAction)
    case delegate(DelegateAction)
  }

  // MARK: - ViewAction

  @CasePathable
  public enum View: Equatable {
    /// 앱 코디네이터가 계정 상태가 바뀔 때 보내는 입력
    case accountChanged(profile: AuthProfile?, hasSession: Bool, isLoading: Bool, message: String?)
    case onAppear
    case packsRetryTapped
    case loginTapped
    case socialLoginTapped(OAuthProvider)
    /// '내 역할'의 기수 모드 토글
    case bearerModeToggled(Bool)
    case searchTapped
    case packTapped(String)
    case openPackDirections(festivalID: String, title: String)
    case settingsTapped
    case blockedListRequested
    /// 타임테이블의 잠금화면 안내에서 연 S13 C
    case lockScreenSettingsRequested
    /// 받은 팩이 없을 때 빈 카드의 '페스티벌 둘러보기'
    case browseFestivalsTapped
    /// More D 내 깃발 줄
    case myFlagTapped(String)
    case otherFestivalFlagTapped
    /// 기수 등록·수정을 마친 뒤 앱이 내 깃발을 다시 읽게 한다.
    case bearerFlagsRefreshRequested
  }

  // MARK: - AsyncAction 비동기 처리 액션

  @CasePathable
  public enum AsyncAction: Equatable {
    case fetchPacks
    case fetchBearerFlags
    case setBearerMode(Bool)
    case fetchPackChanges(
      festivalID: String,
      fromVersion: Int
    )
  }

  // MARK: - 앱내에서 사용하는 액션

  @CasePathable
  public enum InnerAction: Equatable {
    case bearerFlagsLoaded([BearerOwnedFlag])
    case bearerFlagsFailed
    case bearerModeUpdated(
      userID: String,
      enabled: Bool
    )
    case bearerModeFailed(userID: String)
    case packsLoaded([FestivalReceivedPack])
    /// 서버 목록으로 새 버전 여부를 갱신한 결과
    case packsRefreshed([FestivalReceivedPack])
    case packsFailed
    case packChangesLoaded(
      festivalID: String,
      changedSets: Int?
    )
  }

  // MARK: - DelegateAction

  /// 이동 계약은 ProfileInterface에 있다.
  public typealias DelegateAction = ProfileDelegate

  @Dependency(\.festivalReceivedPackUseCase) private var receivedPackUseCase
  @Dependency(\.festivalPackDetailUseCase) private var packDetailUseCase
  @Dependency(\.bearerUseCase) private var bearerUseCase
  @Dependency(\.analyticsUseCase) private var analyticsUseCase
  @Dependency(\.authUseCase) private var authUseCase

  public var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case .destination(let destinationAction):
        return handleDestinationAction(state: &state, action: destinationAction)

      case .view(let viewAction):
        return handleViewAction(state: &state, action: viewAction)

      case .async(let asyncAction):
        return handleAsyncAction(state: &state, action: asyncAction)

      case .inner(let innerAction):
        return handleInnerAction(state: &state, action: innerAction)

      case .delegate(let delegateAction):
        return handleDelegateAction(state: &state, action: delegateAction)
      }
    }
    .ifLet(\.$destination, action: \.destination)
  }
}

extension ProfileFeature.Destination.State: Equatable {}
extension ProfileFeature.Destination.Action: Equatable {}

extension ProfileFeature {
  private func handleViewAction(
    state: inout State,
    action: View
  ) -> Effect<Action> {
    switch action {
    case let .accountChanged(profile, hasSession, isLoading, message):
      // 로그아웃하거나 다른 계정으로 바뀌면 진행 중인 기수 모드 요청을 버린다.
      let otherAccount = profile.map { $0.user.id != state.bearerModeRequestUserID } ?? false
      let cancelBearerMode: Effect<Action>
      if state.bearerModeRequestUserID != nil, !hasSession || otherAccount {
        state.bearerModeRequestUserID = nil
        cancelBearerMode = .cancel(id: CancelID.bearerMode)
      } else {
        cancelBearerMode = .none
      }
      // 다른 계정으로 바뀌면 이전 계정의 깃발 조회와 켜기 대기를 버리고 새 계정 깃발을 다시 읽는다.
      let previousUserID = state.profile?.user.id
      let switchedAccount = previousUserID != nil && profile != nil && profile?.user.id != previousUserID
      let lostSession = state.hasSession && !hasSession
      let cancelBearerFlags: Effect<Action> = switchedAccount || lostSession
        ? .cancel(id: CancelID.bearerFlags)
        : .none
      if switchedAccount {
        state.bearerFlags = .idle
        state.isBearerModeOnPending = false
        state.bearerModeMessage = nil
      }
      let applied = applyAccountChanged(
        state: &state,
        profile: profile,
        hasSession: hasSession,
        isLoading: isLoading,
        message: message
      )
      return .merge(
        cancelBearerMode,
        .concatenate(
          cancelBearerFlags,
          switchedAccount ? refreshBearerFlags(state: &state) : .none
        ),
        applied
      )

    case .onAppear:
      analyticsUseCase.track(.screenView(
        screen: .profile,
        referrer: nil
      ))
      let bearerFlags = refreshBearerFlags(state: &state)
      guard state.packLoad != .loading else { return bearerFlags }
      // 이미 보여 준 목록은 다시 읽는 동안 그대로 둔다.
      if state.packLoad != .loaded { state.packLoad = .loading }
      return .merge(
        .send(.async(.fetchPacks)),
        bearerFlags
      )

    case .bearerFlagsRefreshRequested:
      return refreshBearerFlags(state: &state)

    case let .myFlagTapped(flagID):
      guard let flag = state.myFlags.first(where: { $0.id == flagID }) else { return .none }
      return .send(.delegate(.flagDetailRequested(
        flagID: flagID,
        festivalID: flag.festivalID
      )))

    case .otherFestivalFlagTapped:
      return .send(.delegate(.bearerRequested))

    case .packsRetryTapped:
      guard state.packLoad == .failed else { return .none }
      state.packLoad = .loading
      return .send(.async(.fetchPacks))

    case .loginTapped:
      return .send(.delegate(.loginRequested))

    case let .socialLoginTapped(provider):
      return .send(.delegate(.socialLoginRequested(provider)))

    case .bearerModeToggled(let isOn):
      guard state.profile != nil,
            !state.isBearerModeUpdating,
            isOn != state.isBearerMode else { return .none }
      state.bearerModeMessage = nil
      // Figma More E: 끄기는 확인 팝업을 거친다.
      guard isOn else {
        state.destination = .alert(Self.bearerModeOffAlert)
        return .none
      }
      // 내 깃발을 확인하기 전이면 켜기를 받아 두고 목록을 읽은 뒤 이어서 처리한다. 실패했던 목록은 다시 읽는다.
      guard case let .loaded(flags) = state.bearerFlags else {
        state.isBearerModeOnPending = true
        guard state.bearerFlags != .loading else { return .none }
        return refreshBearerFlags(state: &state)
      }
      return turnOnBearerMode(flags: flags)

    case .searchTapped:
      return .send(.delegate(.searchRequested))

    case .packTapped(let id):
      guard let pack = state.packs.first(where: { $0.id == id }) else { return .none }
      state.destination = .packDetail(.init(festivalID: pack.id, title: pack.name))
      return .none

    case let .openPackDirections(
      festivalID,
      title
    ):
      state.destination = .packDetail(.init(
        festivalID: festivalID,
        title: title
      ))
      return .none

    case .settingsTapped:
      analyticsUseCase.track(.uiAction(
        action: .profileSettings,
        screen: .profile
      ))
      state.destination = .settings(settingsState(state))
      return .none

    case .lockScreenSettingsRequested:
      if state.destination?.settings == nil {
        state.destination = .settings(settingsState(state))
      }
      return .send(.destination(.presented(.settings(.view(.lockScreenTapped)))))

    case .blockedListRequested:
      guard state.hasSession || state.profile != nil else { return .none }
      if state.destination?.settings == nil {
        state.destination = .settings(settingsState(state))
      }
      return .send(.destination(.presented(.settings(.view(.blockedListTapped)))))

    case .browseFestivalsTapped:
      return .send(.delegate(.festivalListRequested))
    }
  }

  private func settingsState(_ state: State) -> SettingsHomeFeature.State {
    return .init(
      profile: state.profile,
      hasSession: state.hasSession,
      isLoading: state.isLoading,
      message: state.message
    )
  }

  private func handleAsyncAction(
    state: inout State,
    action: AsyncAction
  ) -> Effect<Action> {
    switch action {
    case .fetchBearerFlags:
      return .run { send in
        do {
          await send(.inner(.bearerFlagsLoaded(try await bearerUseCase.fetchBearerFlags(festivalID: nil))))
        } catch is CancellationError {
          return
        } catch {
          await send(.inner(.bearerFlagsFailed))
        }
      }
      .cancellable(
        id: CancelID.bearerFlags,
        cancelInFlight: true
      )

    case .setBearerMode(let enabled):
      guard let userID = state.profile?.user.id else { return .none }
      state.bearerModeRequestUserID = userID
      analyticsUseCase.track(.uiAction(
        action: .changePreference,
        screen: .profile
      ))
      return .run { send in
        do {
          let bearerMode = try await authUseCase.setBearerMode(enabled: enabled)
          await send(.inner(.bearerModeUpdated(
            userID: userID,
            enabled: bearerMode
          )))
        } catch is CancellationError {
          return
        } catch {
          await send(.inner(.bearerModeFailed(userID: userID)))
        }
      }
      .cancellable(
        id: CancelID.bearerMode,
        cancelInFlight: true
      )

    case .fetchPacks:
      return .run { send in
        do {
          await send(.inner(.packsLoaded(try await receivedPackUseCase.receivedPacks())))
        } catch {
          await send(.inner(.packsFailed))
          return
        }
        // 서버 목록을 받지 못하면 저장된 목록 기준으로 보여 준 값을 유지한다.
        if let refreshed = try? await receivedPackUseCase.refreshReceivedPacks() {
          await send(.inner(.packsRefreshed(refreshed)))
        }
      }
      .cancellable(id: CancelID.packs, cancelInFlight: true)

    case let .fetchPackChanges(
      festivalID,
      fromVersion
    ):
      return .run { send in
        // 실패·오프라인이면 아무것도 보내지 않아 버전 표시를 그대로 둔다.
        guard let changes = try? await packDetailUseCase.packChanges(
          festivalID: festivalID,
          fromVersion: fromVersion
        ) else { return }
        await send(.inner(.packChangesLoaded(
          festivalID: festivalID,
          changedSets: changes.changedSets
        )))
      }
    }
  }

  private func handleInnerAction(
    state: inout State,
    action: InnerAction
  ) -> Effect<Action> {
    switch action {
    case .bearerFlagsLoaded(let flags):
      // 숨긴 깃발은 마이 카드에 올리지 않는다.
      let visible = flags.filter { !$0.isHidden }
      state.bearerFlags = .loaded(visible)
      // 목록을 기다리던 켜기를 이어서 처리한다. 그사이 이미 켜졌으면 그대로 둔다.
      guard state.isBearerModeOnPending else { return .none }
      state.isBearerModeOnPending = false
      guard state.profile != nil, !state.isBearerMode else { return .none }
      return turnOnBearerMode(flags: visible)

    case .bearerFlagsFailed:
      if state.isBearerModeOnPending {
        state.isBearerModeOnPending = false
        state.bearerModeMessage = Self.bearerModeFailureMessage
      }
      // 이미 보여 준 깃발이 있으면 그대로 둔다.
      if case .loaded = state.bearerFlags { return .none }
      state.bearerFlags = .failed
      return .none

    case let .bearerModeUpdated(
      userID,
      enabled
    ):
      // 로그아웃·계정 전환 뒤 늦게 온 응답은 버린다.
      guard state.bearerModeRequestUserID == userID else { return .none }
      state.bearerModeRequestUserID = nil
      if let profile = state.profile, profile.user.id == userID {
        state.profile = AuthProfile(
          user: profile.user,
          currentTermsVersion: profile.currentTermsVersion,
          bearerMode: enabled
        )
      }
      // 앱 세션의 계정 정보도 같은 값으로 맞춰, 다음 계정 상태 전달이 토글을 되돌리지 않게 한다.
      return .send(.delegate(.bearerModeUpdated(
        userID: userID,
        enabled: enabled
      )))

    case .bearerModeFailed(let userID):
      guard state.bearerModeRequestUserID == userID else { return .none }
      // 토글은 바뀌지 않은 계정 값을 그대로 따르므로 원래 자리로 돌아간다.
      state.bearerModeRequestUserID = nil
      state.bearerModeMessage = Self.bearerModeFailureMessage
      return .none

    case .packsLoaded(let packs):
      state.packs = packs
      state.packLoad = .loaded
      return .none

    case .packsRefreshed(let packs):
      state.packs = packs
      state.packLoad = .loaded
      // 새 버전이 있는 팩만 바뀐 공연 수를 묻는다(시안 More: "새 버전이 있어요 · 시간표 N개 변경").
      let updatable = packs.filter(\.hasUpdate)
      state.packChangedSets = state.packChangedSets.filter { entry in
        return updatable.contains { $0.id == entry.key }
      }
      return .merge(updatable.map { pack in
        return .send(.async(.fetchPackChanges(
          festivalID: pack.id,
          fromVersion: pack.packVersion
        )))
      })

    case let .packChangesLoaded(
      festivalID,
      changedSets
    ):
      state.packChangedSets[festivalID] = changedSets
      return .none

    case .packsFailed:
      // 이미 보여 준 목록이 있으면 실패로 바꾸지 않는다.
      if state.packLoad != .loaded { state.packLoad = .failed }
      return .none
    }
  }

  private func handleDestinationAction(
    state: inout State,
    action: PresentationAction<Destination.Action>
  ) -> Effect<Action> {
    switch action {
    case .presented(.alert(.confirmTapped)):
      // 마이의 확인 팝업은 기수 모드 끄기 하나뿐이다.
      state.destination = nil
      return .send(.async(.setBearerMode(false)))

    case .presented(.alert):
      analyticsUseCase.track(.uiAction(
        action: .cancel,
        screen: .profile
      ))
      state.destination = nil
      return .none

    case .presented(.settings(.delegate(let delegateAction))):
      switch delegateAction {
      case .backRequested:
        state.destination = nil
        return .none
      case let .blocksChanged(userID):
        return .send(.delegate(.blocksChanged(unblockedCrewMemberID: userID)))
      case .logoutRequested:
        return .send(.delegate(.logoutRequested))
      case .withdrawRequested:
        return .send(.delegate(.withdrawRequested))
      case .profileRefreshRequested:
        return .send(.delegate(.profileRefreshRequested))
      case .profileUpdated(let user):
        return .send(.delegate(.profileUpdated(user)))
      }

    case .presented(.settings):
      return .none

    case .presented(.packDetail(.delegate(.backRequested))):
      state.destination = nil
      return .none

    case .presented(.packDetail(.delegate(.packDeleted))):
      state.destination = nil
      return .send(.async(.fetchPacks))

    case .presented(.packDetail(.delegate(.packChanged))):
      return .send(.async(.fetchPacks))

    case .presented(.packDetail):
      return .none

    case .dismiss:
      // 설정 홈째로 닫히면 알림 설정의 저장 효과가 취소되므로 남은 변경을 마이 화면 수명에서 보낸다.
      guard case let .settings(settings) = state.destination else { return .none }
      return SettingsHomeFeature()
        .flushNotificationChanges(settings)
        .map { .destination(.presented(.settings($0))) }
    }
  }

  private func handleDelegateAction(
    state: inout State,
    action: DelegateAction
  ) -> Effect<Action> {
    return .none
  }

  /// 계정 상태를 반영하고, 설정 홈이 열려 있으면 같은 값을 전달한다.
  private func applyAccountChanged(
    state: inout State,
    profile: AuthProfile?,
    hasSession: Bool,
    isLoading: Bool,
    message: String?
  ) -> Effect<Action> {
    let lostSession = state.hasSession && !hasSession
    if lostSession {
      state.bearerFlags = .idle
      state.bearerModeMessage = nil
      state.isBearerModeOnPending = false
    }
    state.profile = profile
    state.hasSession = hasSession
    state.isLoading = isLoading
    state.message = message
    guard let settings = state.destination?.settings else { return .none }
    // 계정 화면에서 로그아웃되면 설정 홈째로 닫고 마이로 돌아온다.
    if lostSession, settings.destination?.account != nil {
      state.destination = nil
      return .none
    }
    // 설정 홈이 열려 있으면 계정 줄과 계정 화면이 같은 값을 보이게 전달한다.
    return .send(.destination(.presented(.settings(.view(.accountChanged(
      profile: profile,
      hasSession: hasSession,
      isLoading: isLoading,
      message: message
    ))))))
  }

  /// 내 소유 깃발이 없으면 코드 없는 깃발 등록(S14 D)을 연다. 등록하면 서버가 기수 모드를 켠다.
  private func turnOnBearerMode(flags: [BearerOwnedFlag]) -> Effect<Action> {
    guard flags.contains(where: { $0.isOwner }) else { return .send(.delegate(.bearerRequested)) }
    return .send(.async(.setBearerMode(true)))
  }

  /// 로그인했을 때만 내 깃발을 읽는다. 이미 보여 준 카드는 다시 읽는 동안 그대로 둔다.
  private func refreshBearerFlags(state: inout State) -> Effect<Action> {
    guard state.hasSession else { return .none }
    if case .loaded = state.bearerFlags {} else { state.bearerFlags = .loading }
    return .send(.async(.fetchBearerFlags))
  }

  /// Figma More E: 기수 모드 끄기 확인. 띄울 때마다 새로 만들어 등장 애니메이션을 다시 재생한다.
  static var bearerModeOffAlert: FCAlertState<FCAlertAction> {
    return .alert(
      title: "기수 모드를 끌까요?",
      message: "관객으로 바뀌어요. 내 깃발은 깃발 목록과 지도에서 숨겨지고, 프로필과 팔로워는 그대로 남아요. 다시 켜면 바로 보여요.",
      confirmTitle: "끄기",
      cancelTitle: "취소"
    )
  }

  static let bearerModeFailureMessage = "기수 모드를 바꾸지 못했어요. 다시 시도해 주세요."

  /// 예) `팔로워 1,284 · 오늘 활동 중 · 참여 페스티벌 2`
  static func myFlagMeta(_ flag: BearerOwnedFlag) -> String {
    let lifecycle = flag.lifecycle.map { $0 == .active ? "오늘 활동 중" : lifecycleTitle($0) }
    return [
      "팔로워 \(flag.groupFollowerCount.formatted())",
      lifecycle,
      flag.festivals.isEmpty ? nil : "참여 페스티벌 \(flag.festivals.count)",
    ]
    .compactMap { $0 }
    .joined(separator: " · ")
  }

  static func lifecycleTitle(_ lifecycle: BearerFlagLifecycle) -> String {
    switch lifecycle {
    case .scheduled: return "예정"
    case .active: return "운영 중"
    case .resting: return "쉬는 중"
    case .ended: return "오늘 종료"
    }
  }
}
