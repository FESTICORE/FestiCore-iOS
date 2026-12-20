//
//  AnalyticsUseCase+Live.swift
//  FestiCoreAnalytics
//
//  Created by FestiCore on 11/3/26.
//

import Foundation

import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreLogger
import FestiCoreMetricsInterface
import FestiCoreStorageInterface
import FirebaseAnalytics
import Mixpanel
@preconcurrency import SentrySwift

// MARK: - Live

extension AnalyticsUseCase: DependencyKey {
  /// 모든 이벤트에 자동 첨부되는 공통 슈퍼 프로퍼티(플랫폼/버전). is_logged_in은 identify/reset이 관리.
  public static func baseSuperProperties() -> Properties {
    let info = Bundle.main.infoDictionary
    return [
      "os_type": "ios",
      "environment": (info?["FestiCoreEnvironment"] as? String) ?? "unknown",
      "app_version": (info?["CFBundleShortVersionString"] as? String) ?? "",
      "build": (info?["CFBundleVersion"] as? String) ?? ""
    ]
  }

  /// 토큰이 없어 Mixpanel을 시작하지 않았으면 `safeMainInstance()`가 nil이라 보내지 않는다.
  /// Sentry도 시작하지 않았으면 호출이 무시된다.
  public static let liveValue = makeLiveValue(
    firebase: .live,
    collectionEnabled: { FestiCoreAnalyticsConfiguration.isCollectionEnabled },
    firebaseCollectionEnabled: { FestiCoreAnalyticsConfiguration.isFirebaseCollectionEnabled }
  )

  static func makeLiveValue(
    firebase: FirebaseAnalyticsClient,
    collectionEnabled: @escaping @Sendable () -> Bool,
    firebaseCollectionEnabled: @escaping @Sendable () -> Bool,
    trackMixpanel: @escaping @Sendable (
      String,
      Properties
    ) -> Void = { name, properties in
      Mixpanel.safeMainInstance()?.track(
        event: name,
        properties: properties
      )
    }
  ) -> AnalyticsUseCase {
    return AnalyticsUseCase(
    registerBaseProperties: {
      guard collectionEnabled() else { return }
      Mixpanel.safeMainInstance()?.registerSuperProperties(baseSuperProperties())
      if firebaseCollectionEnabled(), firebase.isConfigured() {
        firebase.registerBaseProperties()
      }
    },
    identify: { userID, method in
      guard !userID.isEmpty, collectionEnabled() else { return }
      if let mixpanel = Mixpanel.safeMainInstance() {
        mixpanel.identify(distinctId: userID)

        // 로그인 컨텍스트를 슈퍼 프로퍼티로 등록 → 이후 모든 이벤트에 자동 첨부.
        var superProps: Properties = ["is_logged_in": true]
        if let method, !method.isEmpty {
          superProps["login_provider"] = method
          mixpanel.people.set(properties: ["provider": method])
        }
        mixpanel.registerSuperProperties(superProps)
      }

      // Sentry 이슈에도 같은 사용자를 붙여 Mixpanel과 같은 ID로 대조한다.
      let user = User(userId: userID)
      if let method, !method.isEmpty {
        user.data = ["login_provider": method]
      }
      SentrySDK.setUser(user)
    },
    track: { event in
      // 서버 운영 지표는 사용자 식별 없이 기기 단위로 쌓이므로 분석 수집 동의와 별개로 보낸다.
      recordScreenOpenMetric(event)
      guard collectionEnabled() else { return }
      let name = eventName(event)
      let properties = eventProperties(event)
      FestiCoreLogger.debug(
        "Analytics event — name: \(name), property_keys: \(properties.keys.sorted())",
        category: .app
      )
      trackMixpanel(
        name,
        properties
      )
      if firebaseCollectionEnabled(), firebase.isConfigured() {
        firebase.track(event)
      }
      monitorInSentry(
        name: name,
        properties: properties,
        includesMetric: includesSentryInteractionMetric(event)
      )
    },
    reset: {
      firebase.reset()
      if let mixpanel = Mixpanel.safeMainInstance() {
        mixpanel.reset() // 슈퍼 프로퍼티 포함 전체 초기화 → 계정 분리.
        mixpanel.registerSuperProperties(baseSuperProperties()) // 공통 프로퍼티 재등록(is_logged_in 미포함 = 로그아웃).
      }
      SentrySDK.setUser(nil) // 다음 이슈가 이전 계정에 붙지 않도록 함께 끊는다.
    },
    setCollectionEnabled: { enabled in
      @Shared(.analyticsCollectionEnabled) var storedConsent
      $storedConsent.withLock { $0 = enabled }
      FestiCoreAnalyticsConfiguration.applyCollectionPreference()
    }
    )
  }

  /// 주요 화면 진입을 서버 운영 지표(screen.open)로 보낸다. 축제 ID는 기록기가 선택한 축제로 채운다.
  private static func recordScreenOpenMetric(_ event: AnalyticsEvent) {
    switch event {
    case let .screenView(screen, _):
      switch screen {
      case .festivalList, .festivalFlag, .flagDetail, .liveBoard, .timetable, .crew,
           .notificationInbox, .prepGuide, .zoneMap:
        @Dependency(\.metricsRecorder) var metrics
        metrics.record(MetricEvent(
          .screenOpen,
          props: ["screen": .string(screen.rawValue)]
        ))
      default:
        break
      }
    default:
      break
    }
  }

  /// 추적한 사용자 동작을 Sentry에도 남긴다. breadcrumb는 이슈 맥락, 카운트는 추이용이다.
  /// 앱 로그를 Sentry Logs로 보내는 일은 `SentryLogSink`가 따로 맡는다.
  private static func monitorInSentry(
    name: String,
    properties: Properties,
    includesMetric: Bool
  ) {
    let breadcrumb = Breadcrumb(level: .info, category: "user.action")
    breadcrumb.message = name
    breadcrumb.data = properties.mapValues { $0 as Any }
    SentrySDK.addBreadcrumb(breadcrumb)

    guard includesMetric else { return }
    var metricAttributes: [String: any SentryAttributeValue] = ["event": name]
    for (key, value) in properties.compactMapValues({ $0 as? String }) {
      metricAttributes[key] = value
    }
    SentrySDK.metrics.count(key: "user.action.count", value: 1, attributes: metricAttributes)
  }

  static func includesSentryInteractionMetric(_ event: AnalyticsEvent) -> Bool {
    switch event {
    case let .screenView(screen, _):
      switch screen {
      case .festivalList, .festivalFlag, .flagDetail, .liveBoard, .timetable, .crew,
           .notificationInbox, .prepGuide, .profile, .web:
        return true
      default:
        return false
      }

    case let .uiAction(action, _):
      switch action {
      case .loginGoogle, .loginApple, .loginRetry, .tabLive, .tabTimetable, .tabFlag, .tabMy,
           .festivalLiveActivity, .festivalSearch, .festivalFilter, .festivalRefresh, .festivalTicket,
           .festivalDirections, .festivalPackDownload, .flagSort, .flagFollow, .timetableSearch,
           .timetableNotify, .timetableMineOnly, .timetableDaySelect, .crewJoin, .crewInviteLink,
           .crewStateShare, .crewGather, .notificationOpen, .prepGuideNext, .prepGuideSkip,
           .profileSettings, .profileLogout, .profileWithdraw:
        return true
      default:
        return false
      }

    default:
      return true
    }
  }

  static func eventName(_ event: AnalyticsEvent) -> String {
    switch event {
    case .signUp: "sign_up"
    case .screenView: "screen_view"
    case .uiAction: "ui_action"
    case .flagFollow: "flag_follow"
    case .timetableAction: "timetable_action"
    case .packSync: "pack_sync"
    case .festivalJourney: "festival_journey"
    case .crewAction: "crew_action"
    case .liveActivityAction: "live_activity_action"
    }
  }

  static func eventProperties(_ event: AnalyticsEvent) -> Properties {
    switch event {
    case let .signUp(method):
      return ["method": method.rawValue]

    case let .screenView(screen, referrer):
      var properties: Properties = ["screen": screen.rawValue]
      if let referrer {
        properties["referrer"] = referrer.rawValue
      }
      return properties

    case let .uiAction(action, screen):
      return ["action": action.rawValue, "screen": screen.rawValue]

    case let .flagFollow(data):
      return ["is_following": data.isFollowing]

    case let .timetableAction(data):
      let properties: Properties = [
        "action": data.action.rawValue
      ]
      return properties

    case let .packSync(data):
      return ["result": data.result.rawValue]

    case let .festivalJourney(data):
      return ["action": data.action.rawValue]

    case let .crewAction(data):
      return [
        "action": data.action.rawValue,
        "result": data.result.rawValue
      ]

    case let .liveActivityAction(data):
      return [
        "action": data.action.rawValue,
        "result": data.result.rawValue
      ]
    }
  }

  static func firebaseProperties(for event: AnalyticsEvent) -> [String: Any] {
    switch event {
    case let .signUp(method):
      return ["method": method.rawValue]
    case let .screenView(screen, referrer):
      var parameters: [String: Any] = [
        AnalyticsParameterScreenName: screen.rawValue,
        AnalyticsParameterScreenClass: screen.rawValue
      ]
      if let referrer {
        parameters["referrer_screen"] = referrer.rawValue
      }
      return parameters
    case let .uiAction(action, screen):
      return ["action": action.rawValue, "screen": screen.rawValue]
    case let .flagFollow(data):
      return ["is_following": data.isFollowing ? 1 : 0]
    case let .timetableAction(data):
      return ["action": data.action.rawValue]
    case let .packSync(data):
      return ["result": data.result.rawValue]
    case let .festivalJourney(data):
      return ["action": data.action.rawValue]
    case let .crewAction(data):
      return ["action": data.action.rawValue, "result": data.result.rawValue]
    case let .liveActivityAction(data):
      return ["action": data.action.rawValue, "result": data.result.rawValue]
    }
  }
}
