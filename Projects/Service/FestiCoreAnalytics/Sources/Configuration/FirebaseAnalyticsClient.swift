//
//  FirebaseAnalyticsClient.swift
//  FestiCoreAnalytics
//
//  Created by FestiCore on 11/29/26.
//

import FestiCoreAnalyticsInterface
import FestiCoreConfig
import FirebaseAnalytics

/// Firebase에서 허용하는 수집·이벤트 동작만 노출한다.
struct FirebaseAnalyticsClient: Sendable {
  let configure: @Sendable (Bool) -> Bool
  let isConfigured: @Sendable () -> Bool
  let setCollectionEnabled: @Sendable (Bool) -> Void
  let setAnalyticsConsent: @Sendable (Bool) -> Void
  let clearIdentity: @Sendable () -> Void
  let resetAnalyticsData: @Sendable () -> Void
  let registerBaseProperties: @Sendable () -> Void
  let track: @Sendable (AnalyticsEvent) -> Void

  static let live = Self(
    configure: { FestiCoreConfig.FirebaseConfiguration.configure(collectionEnabled: $0) },
    isConfigured: { FestiCoreConfig.FirebaseConfiguration.isConfigured },
    setCollectionEnabled: { Analytics.setAnalyticsCollectionEnabled($0) },
    setAnalyticsConsent: { enabled in
      Analytics.setConsent([
        .analyticsStorage: enabled ? .granted : .denied,
        .adStorage: .denied,
        .adUserData: .denied,
        .adPersonalization: .denied
      ])
    },
    clearIdentity: {
      Analytics.setUserID(nil)
      Analytics.setUserProperty(
        nil,
        forName: "login_provider"
      )
    },
    resetAnalyticsData: { Analytics.resetAnalyticsData() },
    registerBaseProperties: {
      Analytics.setDefaultEventParameters(AnalyticsUseCase.baseSuperProperties().mapValues { $0 as Any })
    },
    track: { event in
      Analytics.logEvent(
        AnalyticsUseCase.eventName(event),
        parameters: AnalyticsUseCase.firebaseProperties(for: event)
      )
    }
  )

  func applyCollectionPreference(_ enabled: Bool) {
    guard configure(enabled) else { return }
    if enabled {
      clearIdentity()
      setAnalyticsConsent(true)
      setCollectionEnabled(true)
    } else {
      setCollectionEnabled(false)
      setAnalyticsConsent(false)
      reset()
    }
  }

  func reset() {
    guard isConfigured() else { return }
    clearIdentity()
    resetAnalyticsData()
  }
}
