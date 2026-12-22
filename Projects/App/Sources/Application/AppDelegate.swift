//
//  AppDelegate.swift
//  FestiCore
//
//  Created by FestiCore on 10/22/26.
//

import UIKit
import ComposableArchitecture
import CoreAssembly
import FestiCoreAnalyticsInterface
import FestiCoreAuthInterface
import FestiCoreMetricsInterface
import ServiceAssembly

@MainActor
class AppDelegate: UIResponder, UIApplicationDelegate {
  var secureStorage = StorageAssembly.secureStorage()
  @Dependency(\.authService) var authService
  @Dependency(\.deviceRegistrationService) var deviceRegistrationService
  @Dependency(\.liveActivityRegistrationService) var liveActivityRegistrationService
  @Dependency(\.analyticsUseCase) var analyticsUseCase
  @Dependency(\.metricsRecorder) var metricsRecorder
  var deviceRegistration = DeviceRegistrationRuntime()
  var notificationAuthorization = NotificationAuthorizationRuntime()
  /// 화면이 떠 있을 때만 RootView가 등록한다. 씬 없이 백그라운드로 실행되면 비어 있다.
  var remoteContentHandler: ((RemoteContentRefreshRequest) -> Void)?
  /// 첫 잠금 해제 전에 시작한 프로세스가 잠금 해제를 기다리는 관찰자.
  var protectedDataObserver: NSObjectProtocol?

  @MainActor
  struct DeviceRegistrationRuntime {
    var task: Task<Void, Never>?
    var lastMetadata: DeviceRegistrationMetadata?
    var liveActivityStartToken: String?
    var liveActivityStartTokenTask: Task<Void, Never>?
    var liveActivityDismissalTasks: [Task<Void, Never>] = []
    var liveActivityTokenSync: LiveActivityTokenSync?
  }

  @MainActor
  struct NotificationAuthorizationRuntime {
    var client = NotificationAuthorizationClient.live
    var task: Task<NotificationPermissionResult, Never>?
    var hasRequestedAPNsRegistration = false
  }

  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    relaunchAfterFirstUnlockIfNeeded(application)
    configure()
    configurePushNotifications()
    return true
  }

  func application(
    _ application: UIApplication,
    configurationForConnecting connectingSceneSession: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    return UISceneConfiguration(
      name: "Default Configuration",
      sessionRole: connectingSceneSession.role
    )
  }

  func application(
    _ application: UIApplication,
    didDiscardSceneSessions sceneSessions: Set<UISceneSession>
  ) {}
}
