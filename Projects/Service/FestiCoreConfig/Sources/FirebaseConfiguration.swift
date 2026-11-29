//
//  FirebaseConfiguration.swift
//  FestiCoreConfig
//
//  Created by FestiCore on 10/28/26.
//

import FirebaseCore
import Foundation
import OSLog
import os

/// 앱에 포함된 GoogleService-Info.plist로 Firebase를 초기화한다.
public enum FirebaseConfiguration {
  private enum InitializationState {
    case pending
    case configured
    case unavailable
  }

  private static let initialization = OSAllocatedUnfairLock(initialState: InitializationState.pending)

  static func loggerLevel(environment: String?) -> FirebaseLoggerLevel? {
    return switch environment {
    case "stage": .notice
    case "production": .error
    default: nil
    }
  }

  public static var isConfigured: Bool {
    return initialization.withLock { $0 == .configured }
  }

  /// 공유 GA4 설정에서 SDK의 저장된 수집 상태보다 먼저 환경과 동의를 확인한다.
  public static func configure(collectionEnabled: Bool) -> Bool {
    guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return false }
    let environment = Bundle.main.infoDictionary?["FestiCoreEnvironment"] as? String
    if let level = loggerLevel(environment: environment) {
      FirebaseCore.FirebaseConfiguration.shared.setLoggerLevel(level)
    }

    guard collectionEnabled, environment == "production" else { return isConfigured }
    return initialization.withLock { state in
      guard state == .pending else { return state == .configured }
      guard let options = options(at: Bundle.main.url(
        forResource: "GoogleService-Info",
        withExtension: "plist"
      )) else {
        state = .unavailable
        Logger(
          subsystem: "io.festiCore.co",
          category: "configuration"
        )
          .error("Firebase configuration is unavailable in this build")
        return false
      }
      FirebaseApp.configure(options: options)
      state = .configured
      return true
    }
  }

  static func options(at url: URL?) -> FirebaseOptions? {
    guard let url,
          let data = try? Data(contentsOf: url),
          let plist = try? PropertyListSerialization.propertyList(
            from: data,
            options: [],
            format: nil
          ) as? [String: Any],
          let appID = plist["GOOGLE_APP_ID"] as? String,
          let senderID = plist["GCM_SENDER_ID"] as? String,
          !senderID.isEmpty,
          appID.range(
            of: #"\A1:[0-9]+:ios:[0-9a-fA-F]+\z"#,
            options: .regularExpression
          ) != nil
    else { return nil }
    return FirebaseOptions(contentsOfFile: url.path)
  }
}
