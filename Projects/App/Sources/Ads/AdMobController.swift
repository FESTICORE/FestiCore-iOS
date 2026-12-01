//
//  AdMobController.swift
//  FestiCore
//
//  Created by FestiCore on 12/2/26.
//

#if FESTICORE_ADMOB_SDK
import FestiCoreDesignKit
import GoogleMobileAds
import SwiftUI
import UserMessagingPlatform

/// 앱 시작과 광고 개인정보 재설정 사이에서 하나의 UMP 및 SDK 초기화 흐름을 유지한다.
@MainActor
@Observable
final class AdMobController {
  typealias Placement = FCNativeAdCard.Placement

  private var ads: [Placement: NativeAd] = [:]
  private var requiresPrivacyOptions = false
  private var isPresentingPrivacyOptions = false

  @ObservationIgnored private var loaders: [Placement: NativeAdRequest] = [:]
  @ObservationIgnored private var requested: Set<Placement> = []
  @ObservationIgnored private var eligible: Set<Placement> = []
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var hasUpdatedConsent = false
  @ObservationIgnored private var hasStartedSDK = false
  @ObservationIgnored private var isRefreshing = false

  var views: [Placement: AnyView] {
    return ads.mapValues { AnyView(AdMobNativeCard(ad: $0)) }
  }

  var privacyOptions: (@MainActor () -> Void)? {
    guard requiresPrivacyOptions else { return nil }
    return { [weak self] in
      Task { await self?.showPrivacyOptions() }
    }
  }

  func refresh() async {
    guard !isRefreshing, !isPresentingPrivacyOptions, let unitID else { return }
    isRefreshing = true
    defer { isRefreshing = false }

    let allowed: Set<Placement>
    if isLocalTest {
      allowed = Set(Placement.allCases)
    } else {
      allowed = (try? await FestiCoreAdConfiguration.fetch()) ?? []
    }
    guard !Task.isCancelled else { return }

    if eligible != allowed {
      eligible = allowed
      invalidateAds()
    }
    guard !eligible.isEmpty else { return }

    if !hasUpdatedConsent {
      do {
        try await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
        try await ConsentForm.loadAndPresentIfRequired(from: nil)
        hasUpdatedConsent = true
      } catch {
        requiresPrivacyOptions = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        return
      }
    }
    requiresPrivacyOptions = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
    guard !Task.isCancelled else { return }
    await requestAds(unitID)
  }
}

private extension AdMobController {
  var isLocalTest: Bool {
    #if DEBUG && targetEnvironment(simulator)
    return Bundle.main.object(forInfoDictionaryKey: "FestiCoreAdMode") as? String == "stage-test"
      && Bundle.main.object(forInfoDictionaryKey: "FestiCoreEnvironment") as? String == "stage"
      && ProcessInfo.processInfo.arguments.contains("-festicore-admob-test")
    #else
    return false
    #endif
  }

  var unitID: String? {
    guard let mode = Bundle.main.object(forInfoDictionaryKey: "FestiCoreAdMode") as? String,
          mode == "production" || isLocalTest else { return nil }
    if mode == "production" {
      guard Bundle.main.object(forInfoDictionaryKey: "FestiCoreEnvironment") as? String == "production" else { return nil }
    }
    return Bundle.main.object(forInfoDictionaryKey: "FestiCoreAdNativeUnitID") as? String
  }

  func requestAds(_ unitID: String) async {
    guard !eligible.isEmpty, !Task.isCancelled, !isPresentingPrivacyOptions,
          ConsentInformation.shared.canRequestAds else { return }
    let currentGeneration = generation
    if !hasStartedSDK {
      hasStartedSDK = true
      MobileAds.shared.disableMediationInitialization()
      MobileAds.shared.requestConfiguration.setPublisherFirstPartyIDEnabled(false)
      _ = await MobileAds.shared.start()
    }
    guard !Task.isCancelled, !isPresentingPrivacyOptions, generation == currentGeneration,
          ConsentInformation.shared.canRequestAds else { return }
    for placement in eligible.subtracting(requested) {
      requested.insert(placement)
      let request = NativeAdRequest(
        unitID: unitID,
        onResponse: { [weak self] result in
          guard let self, self.generation == currentGeneration, self.eligible.contains(placement) else { return }
          self.loaders[placement] = nil
          guard ConsentInformation.shared.canRequestAds, let result else {
            self.requested.remove(placement)
            return
          }
          self.ads[placement] = result
        }
      )
      loaders[placement] = request
      request.load()
    }
  }

  func invalidateAds() {
    generation += 1
    ads.removeAll()
    loaders.removeAll()
    requested.removeAll()
  }

  func showPrivacyOptions() async {
    guard !isPresentingPrivacyOptions, let unitID else { return }
    isPresentingPrivacyOptions = true
    invalidateAds()
    do {
      try await ConsentForm.presentPrivacyOptionsForm(from: nil)
      isPresentingPrivacyOptions = false
      await requestAds(unitID)
    } catch {
      isPresentingPrivacyOptions = false
    }
    requiresPrivacyOptions = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
  }
}

@MainActor
private final class NativeAdRequest: NSObject, NativeAdLoaderDelegate {
  private let loader: AdLoader
  private let onResponse: (NativeAd?) -> Void

  init(
    unitID: String,
    onResponse: @escaping (NativeAd?) -> Void
  ) {
    let options = NativeAdViewAdOptions()
    options.preferredAdChoicesPosition = .topRightCorner
    self.loader = AdLoader(
      adUnitID: unitID,
      rootViewController: nil,
      adTypes: [.native],
      options: [options]
    )
    self.onResponse = onResponse
    super.init()
    loader.delegate = self
  }

  func load() {
    loader.load(Request())
  }

  func adLoader(
    _ adLoader: AdLoader,
    didReceive nativeAd: NativeAd
  ) {
    onResponse(nativeAd)
  }

  func adLoader(
    _ adLoader: AdLoader,
    didFailToReceiveAdWithError error: any Error
  ) {
    onResponse(nil)
  }
}
#endif
