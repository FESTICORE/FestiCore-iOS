//
//  SettingsHomeFeatureTests.swift
//  Profile
//
//  Created by FestiCore on 11/12/26.
//

import AuthDomainInterface
import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreStorageInterface
import FestiCoreSharedUI
import FestivalDomainInterface
import Foundation
import Testing
@testable import Profile

@MainActor
struct SettingsHomeFeatureTests {
  @Test func analyticsConsentDefaultsOffAndCanBeWithdrawn() async {
    @Shared(.analyticsCollectionEnabled) var consent = false
    let requests = LockIsolated<[Bool]>([])
    let store = TestStore(initialState: SettingsHomeFeature.State()) { SettingsHomeFeature() }
      withDependencies: {
        $0.analyticsUseCase = .previewValue
        $0.analyticsUseCase.setCollectionEnabled = { enabled in
          requests.withValue { $0.append(enabled) }
          $consent.withLock { $0 = enabled }
        }
      }
    #expect(!store.state.analyticsCollectionEnabled)
    await store.send(.view(.analyticsCollectionChanged(true))) { _ in
      $consent.withLock { $0 = true }
    }
    await store.send(.view(.analyticsCollectionChanged(false))) { _ in
      $consent.withLock { $0 = false }
    }
    #expect(requests.value == [true, false])
  }

  @Test("로그아웃 상태의 설정 홈은 계정 그룹을 숨기고 계정 줄 입력을 무시한다")
  func guestHidesAccountGroup() async {
    #expect(!SettingsHomeFeature.State().showsAccount)
    #expect(SettingsHomeFeature.State(hasSession: true).showsAccount)

    let store = TestStore(initialState: SettingsHomeFeature.State()) { SettingsHomeFeature() }
    await store.send(.view(.accountTapped))
    await store.send(.view(.blockedListTapped))
  }

  @Test("차단 목록은 로그인한 경우 열리고 세션을 잃으면 닫힌다")
  func accountControlsBlockedList() async {
    let store = TestStore(initialState: signedInState()) { SettingsHomeFeature() }

    await store.send(.view(.blockedListTapped)) {
      $0.destination = .blockedList(.init())
    }
    await store.send(.view(.accountChanged(
      profile: nil,
      hasSession: false,
      isLoading: false,
      message: nil
    ))) {
      $0.hasSession = false
      $0.destination = nil
    }
  }

  @Test("기존 세션의 프로필이 로드돼도 차단 목록과 확인을 유지한다")
  func profileHydrationPreservesBlockedListConfirmation() async {
    let profile = accountProfile(userID: "user-a")
    let target = BlockedListFeature.Target.crewMember(.init(
      userID: "member-a",
      nickname: "준호"
    ))
    var blockedList = BlockedListFeature.State()
    blockedList.confirmationTarget = target
    blockedList.confirmation = .alert(title: "준호 차단을 풀까요?")
    var state = signedInState()
    state.destination = .blockedList(blockedList)
    state.isLoading = true
    let store = TestStore(initialState: state) { SettingsHomeFeature() }

    await store.send(.view(.accountChanged(
      profile: profile,
      hasSession: true,
      isLoading: false,
      message: nil
    ))) {
      $0.profile = profile
      $0.isLoading = false
    }
    #expect(store.state.destination?.blockedList?.confirmationTarget == target)
  }

  @Test("로그인한 계정이 바뀌면 차단 목록을 닫는다")
  func changingAccountClosesBlockedList() async {
    let replacement = accountProfile(userID: "user-b")
    var state = SettingsHomeFeature.State(
      profile: accountProfile(userID: "user-a"),
      hasSession: true
    )
    state.destination = .blockedList(.init())
    let store = TestStore(initialState: state) { SettingsHomeFeature() }

    await store.send(.view(.accountChanged(
      profile: replacement,
      hasSession: true,
      isLoading: false,
      message: nil
    ))) {
      $0.profile = replacement
      $0.destination = nil
    }
  }

  @Test(
    "로그인 여부와 상관없이 서비스 문의 이메일을 연다",
    arguments: [false, true]
  )
  func contactOpensSupportEmail(hasSession: Bool) async {
    let urls = LockIsolated<[URL]>([])
    let store = TestStore(initialState: SettingsHomeFeature.State(hasSession: hasSession)) {
      SettingsHomeFeature()
    } withDependencies: {
      $0.openURL = .init { url in
        urls.withValue { $0.append(url) }
        return true
      }
    }

    await store.send(.view(.contactTapped)).finish()
    #expect(urls.value.map(\.absoluteString) == ["mailto:suhwj81@gmail.com"])
  }

  @Test("뒤로 가기는 마이 화면에 닫기를 요청한다")
  func backRequestsDismiss() async {
    let store = TestStore(initialState: SettingsHomeFeature.State()) { SettingsHomeFeature() }

    await store.send(.view(.backTapped))
    await store.receive(\.delegate.backRequested)
  }

  @Test func accountTapOpensAccountScreenAndForwardsAccountChanges() async {
    let store = TestStore(initialState: signedInState()) { SettingsHomeFeature() }

    await store.send(.view(.accountTapped)) {
      $0.destination = .account(.init(profile: nil))
    }
    await store.send(.view(.accountChanged(
      profile: nil,
      hasSession: true,
      isLoading: true,
      message: nil
    ))) {
      $0.isLoading = true
    }
    await store.receive(\.destination.presented.account.view.accountChanged) {
      $0.destination = .account(.init(
        profile: nil,
        isLoading: true
      ))
    }
  }

  @Test func losingSessionClosesAccountScreen() async {
    var state = signedInState()
    state.destination = .account(.init(profile: nil))
    let store = TestStore(initialState: state) { SettingsHomeFeature() }

    await store.send(.view(.accountChanged(
      profile: nil,
      hasSession: false,
      isLoading: false,
      message: nil
    ))) {
      $0.hasSession = false
      $0.destination = nil
    }
  }

  @Test func accountScreenRequestsAreForwardedToProfile() async {
    let user = AuthUser(
      id: "user-a",
      provider: "apple",
      email: nil,
      nickname: "새이름",
      nicknameConfirmed: true,
      termsAcceptedAt: "2026-10-01",
      termsVersion: "2026-10",
      pushOptIn: false,
      profileImageURL: nil
    )
    var state = signedInState()
    state.destination = .account(.init(profile: nil))
    let store = TestStore(initialState: state) { SettingsHomeFeature() }

    await store.send(.destination(.presented(.account(.delegate(.logoutRequested)))))
    await store.receive(\.delegate.logoutRequested)
    await store.send(.destination(.presented(.account(.delegate(.withdrawRequested)))))
    await store.receive(\.delegate.withdrawRequested)
    await store.send(.destination(.presented(.account(.delegate(.refreshRequested)))))
    await store.receive(\.delegate.profileRefreshRequested)
    await store.send(.destination(.presented(.account(.delegate(.nicknameUpdated(user))))))
    await store.receive(\.delegate.profileUpdated)
    await store.send(.destination(.presented(.account(.delegate(.backRequested))))) {
      $0.destination = nil
    }
  }

  @Test func notificationsTapOpensNotificationSettings() async {
    let store = TestStore(initialState: SettingsHomeFeature.State()) { SettingsHomeFeature() }

    await store.send(.view(.notificationsTapped)) {
      $0.destination = .notifications(.init())
    }
    await store.send(.destination(.presented(.notifications(.delegate(.backRequested))))) {
      $0.destination = nil
    }
  }

  @Test(arguments: [true, false])
  func closingNotificationSettingsStillSendsUnsavedChanges(viaBackButton: Bool) async {
    let sent = LockIsolated<[[NotificationSettingsFeature.Kind: Bool]]>([])
    var notifications = NotificationSettingsFeature.State()
    notifications.settings = FestivalNotificationSettings(
      flagStatus: false,
      crewStatus: false
    )
    notifications.isSaving = true
    notifications.savingChanges = [.flagStatus: false]
    notifications.pendingChanges = [.crewStatus: false]
    var state = SettingsHomeFeature.State()
    state.destination = .notifications(notifications)
    let store = TestStore(initialState: state) {
      SettingsHomeFeature()
    } withDependencies: {
      $0.festivalNotificationSettingsUseCase = MockFestivalNotificationSettingsUseCase(
        updateSettings: { changes in
          sent.withValue { $0.append(changes) }
          return FestivalNotificationSettings(
            flagStatus: false,
            crewStatus: false
          )
        }
      )
    }

    if viaBackButton {
      await store.send(.destination(.presented(.notifications(.delegate(.backRequested))))) {
        $0.destination = nil
      }
    } else {
      // 뒤로 밀어 닫으면 내비게이션이 dismiss를 보낸다.
      await store.send(.destination(.dismiss)) { $0.destination = nil }
    }
    await store.finish()
    #expect(sent.value == [[.flagStatus: false, .crewStatus: false]])
  }

  @Test func missingLegalConfigurationShowsDismissibleError() async {
    let store = TestStore(initialState: SettingsHomeFeature.State()) {
      SettingsHomeFeature()
    }

    await store.send(.view(.termsTapped)) {
      $0.destination = .alert(.legalLinkUnavailable())
    }
    // 이미 떠 있는 팝업에 같은 동작이 다시 와도 새로 띄우지 않는다.
    await store.send(.view(.privacyTapped))
    await store.send(.destination(.presented(.alert(.confirmTapped)))) {
      $0.destination = nil
    }
  }

  @Test func lockScreenRowOpensScreenAndBackReturnsToSettings() async {
    let store = TestStore(initialState: SettingsHomeFeature.State()) { SettingsHomeFeature() }

    await store.send(.view(.lockScreenTapped)) {
      $0.destination = .lockScreen(.init())
    }
    await store.send(.destination(.presented(.lockScreen(.delegate(.backRequested))))) {
      $0.destination = nil
    }
  }

  @Test func appearanceRowOpensScreenAndBackReturnsToSettings() async {
    let store = TestStore(initialState: SettingsHomeFeature.State()) { SettingsHomeFeature() }

    await store.send(.view(.appearanceTapped)) {
      $0.destination = .appearance(.init())
    }
    await store.send(.destination(.presented(.appearance(.delegate(.backRequested))))) {
      $0.destination = nil
    }
  }

  @Test func noticeRowOpensListAndBackReturnsToSettings() async {
    let store = TestStore(initialState: SettingsHomeFeature.State()) { SettingsHomeFeature() }

    await store.send(.view(.noticeTapped)) {
      $0.destination = .noticeList(.init())
    }
    await store.send(.destination(.presented(.noticeList(.delegate(.backRequested))))) {
      $0.destination = nil
    }
  }

  private func accountProfile(userID: String) -> AuthProfile {
    return AuthProfile(
      user: AuthUser(
        id: userID,
        provider: "apple",
        email: nil,
        nickname: "민지",
        nicknameConfirmed: true,
        termsAcceptedAt: "2026-10-01",
        termsVersion: "2026-10",
        pushOptIn: false,
        profileImageURL: nil
      ),
      currentTermsVersion: "2026-10",
      bearerMode: false
    )
  }

  private func signedInState() -> SettingsHomeFeature.State {
    return SettingsHomeFeature.State(hasSession: true)
  }
}
