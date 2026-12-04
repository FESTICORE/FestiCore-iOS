import ComposableArchitecture
import Testing
import UIKit
@testable import Onboarding

@MainActor
struct OnboardingFeatureTests {
  @Test func reachingLastPageCompletesAfterDelay() async {
    let clock = TestClock()
    let store = TestStore(initialState: OnboardingFeature.State()) {
      OnboardingFeature()
    } withDependencies: {
      $0.continuousClock = clock
    }
    for page in 1...3 {
      await store.send(.view(.nextTapped)) { $0.page = page }
    }
    await clock.advance(by: .milliseconds(399))
    await clock.advance(by: .milliseconds(1))
    await store.receive(\.delegate.completed)
  }

  @Test func nextOnLastPageCompletesImmediately() async {
    let clock = TestClock()
    let store = TestStore(initialState: OnboardingFeature.State()) {
      OnboardingFeature()
    } withDependencies: {
      $0.continuousClock = clock
    }
    await store.send(.view(.pageChanged(3))) { $0.page = 3 }
    await store.send(.view(.nextTapped))
    await store.receive(\.delegate.completed)
    await clock.advance(by: .seconds(1))
  }

  @Test func leavingLastPageCancelsAutoComplete() async {
    let clock = TestClock()
    let store = TestStore(initialState: OnboardingFeature.State()) {
      OnboardingFeature()
    } withDependencies: {
      $0.continuousClock = clock
    }
    await store.send(.view(.pageChanged(3))) { $0.page = 3 }
    await store.send(.view(.pageChanged(2))) { $0.page = 2 }
    await clock.advance(by: .seconds(1))
  }

  @Test func pageSelectionClampsAndSkipCompletes() async {
    let clock = TestClock()
    let store = TestStore(initialState: OnboardingFeature.State()) {
      OnboardingFeature()
    } withDependencies: {
      $0.continuousClock = clock
    }
    await store.send(.view(.pageChanged(99))) { $0.page = 3 }
    await store.send(.view(.skipTapped))
    await store.receive(\.delegate.completed)
    await clock.advance(by: .seconds(1))
  }

  @Test func downloadedIllustrationsLoadFromFeatureAssets() {
    let bundle = Bundle(for: OnboardingBundleMarker.self)
    for page in OnboardingPage.all {
      let image = UIImage(
        named: page.imageAsset.rawValue,
        in: bundle,
        compatibleWith: nil
      )
      #expect(image?.size == CGSize(width: 345, height: 431))
      #expect(image?.scale == 3)
    }
  }
}
