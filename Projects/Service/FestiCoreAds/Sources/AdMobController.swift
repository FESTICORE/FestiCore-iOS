//
//  AdMobController.swift
//  FestiCoreAds
//
//  Created by FestiCore on 12/2/26.
//

#if FESTICORE_ADMOB_SDK
import AppTrackingTransparency
import FestiCoreDesignKit
import GoogleMobileAds
import SwiftUI
import UIKit
import UserMessagingPlatform

/// 앱 시작과 광고 개인정보 재설정 사이에서 하나의 UMP 및 SDK 초기화 흐름을 유지한다.
@MainActor
@Observable
final class AdMobController {
  typealias Placement = FCNativeAdCard.Placement

  /// 광고 자리 하나. 페스티벌 목록만 여러 자리(index)를 쓴다.
  struct Slot: Hashable {
    let placement: Placement
    let index: Int
  }

  /// 페스티벌 목록에서 미리 불러올 광고 수. 카드 3개마다 1개씩 쓴다.
  static let festivalListSlotCount = 5

  private var ads: [Slot: NativeAd] = [:]
  private var requiresPrivacyOptions = false
  private var isPresentingPrivacyOptions = false

  @ObservationIgnored private var loaders: [Slot: NativeAdRequest] = [:]
  @ObservationIgnored private var requested: Set<Slot> = []
  @ObservationIgnored private var eligible: Set<Placement> = []
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var hasUpdatedConsent = false
  @ObservationIgnored private var hasStartedSDK = false
  @ObservationIgnored private var hasRequestedTracking = false
  @ObservationIgnored private var isRefreshing = false

  var views: [Placement: AnyView] {
    var views: [Placement: AnyView] = [:]
    let singleSlots = ads.filter { $0.key.index == 0 && $0.key.placement != .festivalList }
    for entry in singleSlots {
      views[entry.key.placement] = AnyView(AdMobNativeCard(ad: entry.value))
    }
    return views
  }

  var festivalListViews: [AnyView] {
    return ads
      .filter { $0.key.placement == .festivalList }
      .sorted { $0.key.index < $1.key.index }
      .map { AnyView(AdMobNativeCard(ad: $0.value)) }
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
    await requestTrackingAuthorizationIfNeeded()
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
    let unitID = Bundle.main.object(forInfoDictionaryKey: "FestiCoreAdNativeUnitID") as? String ?? ""
    if mode == "production" {
      guard Bundle.main.object(forInfoDictionaryKey: "FestiCoreEnvironment") as? String == "production",
            hasValidProductionIDs(unitID: unitID) else { return nil }
    }
    return unitID.isEmpty ? nil : unitID
  }

  /// 운영 빌드는 xcconfig의 실제 ID가 비었거나 Google 테스트 ID면 광고를 띄우지 않는다.
  func hasValidProductionIDs(unitID: String) -> Bool {
    let appID = Bundle.main.object(forInfoDictionaryKey: "GADApplicationIdentifier") as? String ?? ""
    let testPublisher = "ca-app-pub-3940256099942544"
    return !appID.hasPrefix(testPublisher) && !unitID.hasPrefix(testPublisher)
      && appID.range(
        of: #"^ca-app-pub-[0-9]{16}~[0-9]{10}$"#,
        options: .regularExpression
      ) != nil
      && unitID.range(
        of: #"^ca-app-pub-[0-9]{16}/[0-9]{10}$"#,
        options: .regularExpression
      ) != nil
      && appID.split(separator: "~").first == unitID.split(separator: "/").first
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
    let slots = eligible.flatMap { placement in
      let count = placement == .festivalList ? Self.festivalListSlotCount : 1
      return (0..<count).map { index in
        return Slot(
          placement: placement,
          index: index
        )
      }
    }
    for slot in Set(slots).subtracting(requested) {
      requested.insert(slot)
      let request = NativeAdRequest(
        unitID: unitID,
        onResponse: { [weak self] result in
          guard let self, self.generation == currentGeneration, self.eligible.contains(slot.placement) else { return }
          self.loaders[slot] = nil
          guard ConsentInformation.shared.canRequestAds, let result else {
            self.requested.remove(slot)
            return
          }
          self.ads[slot] = result
        }
      )
      loaders[slot] = request
      request.load()
    }
  }

  /// UMP 동의 뒤, SDK 시작 전에 ATT를 한 번만 묻는다. 거부해도 광고는 비개인화로 요청한다.
  func requestTrackingAuthorizationIfNeeded() async {
    guard !hasRequestedTracking,
          ConsentInformation.shared.canRequestAds,
          ATTrackingManager.trackingAuthorizationStatus == .notDetermined,
          UIApplication.shared.applicationState == .active else { return }
    hasRequestedTracking = true
    _ = await ATTrackingManager.requestTrackingAuthorization()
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
