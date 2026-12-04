//
//  AppUpdateInfo.swift
//  AppUpdateDomainInterface
//
//  Created by FestiCore on 12/4/26.
//

/// App Store에 올라간 최신 버전과 현재 설치 버전을 비교한 결과.
public struct AppUpdateInfo: Equatable, Sendable {
  public let currentVersion: String
  public let latestVersion: String
  public let releaseNotes: String?
  public let appStoreURL: String
  public let isUpdateAvailable: Bool
  /// 사용자에게 보여줄 버전. 릴리스 노트에 `[v 1.0.2]`처럼 실제 배포 버전이 적혀 있으면 그 값을 쓰고,
  /// 없으면 `latestVersion`을 쓴다. 해석 규칙은 `AppUpdateUseCaseImpl`이 갖는다.
  public let displayVersion: String

  public init(
    currentVersion: String,
    latestVersion: String,
    releaseNotes: String?,
    appStoreURL: String,
    isUpdateAvailable: Bool,
    displayVersion: String? = nil
  ) {
    self.currentVersion = currentVersion
    self.latestVersion = latestVersion
    self.releaseNotes = releaseNotes
    self.appStoreURL = appStoreURL
    self.isUpdateAvailable = isUpdateAvailable
    self.displayVersion = displayVersion ?? latestVersion
  }
}
