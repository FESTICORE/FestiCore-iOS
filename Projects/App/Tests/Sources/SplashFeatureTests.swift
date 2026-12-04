//
//  SplashFeatureTests.swift
//  FestiCoreTests
//
//  Created by FestiCore on 10/28/26.
//

import AppUpdateDomainInterface
import Clocks
import ComposableArchitecture
import FestiCoreSharedUI
import Foundation
import Testing
@testable import FestiCore

@MainActor
struct SplashFeatureTests {
  @Test func completesOnceAfterTwoSeconds() async {
    let clock = TestClock()
    let store = TestStore(initialState: SplashFeature.State()) {
      SplashFeature()
    } withDependencies: {
      $0.continuousClock = clock
      $0.appUpdateUseCase = MockAppUpdateUseCase { nil }
    }

    await store.send(.view(.onAppear)) {
      $0.hasStarted = true
    }
    await store.receive(\.async.waitForAnimation)
    await store.receive(\.async.checkAppUpdate)
    await store.receive(\.inner.checkAppUpdateResponse) {
      $0.isUpdateCheckCompleted = true
    }
    await store.send(.view(.onAppear))

    await clock.advance(by: .seconds(1))
    await clock.advance(by: .seconds(1))

    await store.receive(\.inner.animationFinished) {
      $0.isAnimationFinished = true
      $0.didComplete = true
    }
    await store.receive(\.delegate.presentHome)
    await store.send(.inner(.animationFinished))
    await store.send(.async(.waitForAnimation))
  }

  @Test func ignoresCompletionBeforeAppear() async {
    let clock = TestClock()
    let store = TestStore(initialState: SplashFeature.State()) {
      SplashFeature()
    } withDependencies: {
      $0.continuousClock = clock
      $0.appUpdateUseCase = MockAppUpdateUseCase { nil }
    }

    await store.send(.inner(.animationFinished))
    await store.send(.async(.waitForAnimation))
    await store.send(.inner(.checkAppUpdateResponse(.success(nil))))
    await store.send(.async(.checkAppUpdate))

    await store.send(.view(.onAppear)) {
      $0.hasStarted = true
    }
    await store.receive(\.async.waitForAnimation)
    await store.receive(\.async.checkAppUpdate)
    await store.receive(\.inner.checkAppUpdateResponse) {
      $0.isUpdateCheckCompleted = true
    }
    await clock.advance(by: .seconds(2))
    await store.receive(\.inner.animationFinished) {
      $0.isAnimationFinished = true
      $0.didComplete = true
    }
    await store.receive(\.delegate.presentHome)
  }

  @Test func waitsForSlowUpdateCheckBeforePresentingHome() async {
    let store = TestStore(initialState: SplashFeature.State(hasStarted: true)) {
      SplashFeature()
    }

    await store.send(.inner(.animationFinished)) {
      $0.isAnimationFinished = true
    }
    await store.send(.inner(.checkAppUpdateResponse(.success(nil)))) {
      $0.isUpdateCheckCompleted = true
      $0.didComplete = true
    }
    await store.receive(\.delegate.presentHome)
  }

  @Test func updateCheckFailureContinuesWithoutPopup() async {
    let store = TestStore(initialState: SplashFeature.State(
      hasStarted: true,
      isAnimationFinished: true
    )) {
      SplashFeature()
    }

    await store.send(.inner(.checkAppUpdateResponse(.failure(.lookupFailed)))) {
      $0.isUpdateCheckCompleted = true
      $0.didComplete = true
    }
    await store.receive(\.delegate.presentHome)
  }

  @Test func newVersionPresentsOptionalUpdatePopupAndHoldsHome() async {
    let store = TestStore(initialState: SplashFeature.State(
      hasStarted: true,
      isAnimationFinished: true
    )) {
      SplashFeature()
    }

    await store.send(.inner(.checkAppUpdateResponse(.success(Self.updateInfo)))) {
      $0.isUpdateCheckCompleted = true
      $0.appStoreURL = Self.appStoreURL
      $0.customAlert = .appUpdate(version: "1.2.0")
    }
    #expect(store.state.customAlert?.confirmTitle == "지금 업데이트")
    #expect(store.state.customAlert?.cancelTitle == "나중에 할게요")
    #expect(store.state.didComplete == false)
  }

  @Test func laterDismissesPopupAndPresentsHome() async {
    var initialState = SplashFeature.State(
      hasStarted: true,
      isAnimationFinished: true,
      isUpdateCheckCompleted: true,
      appStoreURL: Self.appStoreURL
    )
    initialState.customAlert = .appUpdate(version: "1.2.0")
    let store = TestStore(initialState: initialState) {
      SplashFeature()
    }

    await store.send(.scope(.customAlert(.presented(.cancelTapped)))) {
      $0.customAlert = nil
      $0.didComplete = true
    }
    await store.receive(\.delegate.presentHome)
  }

  @Test func laterBeforeAnimationEndsWaitsForAnimation() async {
    var initialState = SplashFeature.State(
      hasStarted: true,
      isUpdateCheckCompleted: true,
      appStoreURL: Self.appStoreURL
    )
    initialState.customAlert = .appUpdate(version: "1.2.0")
    let store = TestStore(initialState: initialState) {
      SplashFeature()
    }

    await store.send(.scope(.customAlert(.presented(.cancelTapped)))) {
      $0.customAlert = nil
    }
    await store.send(.inner(.animationFinished)) {
      $0.isAnimationFinished = true
      $0.didComplete = true
    }
    await store.receive(\.delegate.presentHome)
  }

  @Test func updateOpensAppStorePageWithoutPresentingHome() async {
    let openedURLs = LockIsolated<[URL]>([])
    var initialState = SplashFeature.State(
      hasStarted: true,
      isAnimationFinished: true,
      isUpdateCheckCompleted: true,
      appStoreURL: Self.appStoreURL
    )
    initialState.customAlert = .appUpdate(version: "1.2.0")
    let store = TestStore(initialState: initialState) {
      SplashFeature()
    } withDependencies: {
      $0.openURL = OpenURLEffect { url in
        openedURLs.withValue { $0.append(url) }
        return true
      }
    }

    await store.send(.scope(.customAlert(.presented(.confirmTapped)))) {
      $0.customAlert = nil
    }
    await store.finish()
    #expect(openedURLs.value == [URL(string: Self.appStoreURL)])
  }
}

private extension SplashFeatureTests {
  static let appStoreURL = "https://apps.apple.com/kr/app/festicore/id6825643987"

  static let updateInfo = AppUpdateInfo(
    currentVersion: "1.0.0",
    latestVersion: "1.2.0",
    releaseNotes: nil,
    appStoreURL: appStoreURL,
    isUpdateAvailable: true
  )
}
