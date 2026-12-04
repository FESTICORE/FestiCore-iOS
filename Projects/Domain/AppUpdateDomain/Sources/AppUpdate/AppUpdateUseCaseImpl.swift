//
//  AppUpdateUseCaseImpl.swift
//  AppUpdateDomain
//
//  Created by FestiCore on 12/4/26.
//

import Foundation

import AppUpdateDomainInterface
import Dependencies

/// 스토어 조회 결과에서 새 버전이 있을 때만 안내용 정보를 돌려준다.
/// 릴리스 노트의 `[v x.y.z]`를 표시 버전으로 쓰는 해석 규칙도 여기서 정한다.
public struct AppUpdateUseCaseImpl: AppUpdateUseCaseInterface {
  @Dependency(\.appUpdateRepository) private var repository

  public init() {}

  public func checkForUpdate() async throws(AppUpdateError) -> AppUpdateInfo? {
    let updateInfo = try await repository.checkForUpdate()
    guard updateInfo.isUpdateAvailable else { return nil }
    return updateInfo.resolvingDisplayVersion()
  }
}

private extension AppUpdateInfo {
  /// 스토어 버전과 릴리스 노트의 버전이 어긋날 수 있어 노트에 버전이 있으면 그 값을 보여준다.
  func resolvingDisplayVersion() -> AppUpdateInfo {
    return AppUpdateInfo(
      currentVersion: currentVersion,
      latestVersion: latestVersion,
      releaseNotes: releaseNotes,
      appStoreURL: appStoreURL,
      isUpdateAvailable: isUpdateAvailable,
      displayVersion: Self.extractVersion(from: releaseNotes) ?? latestVersion
    )
  }

  /// `[v 1.0.2]` 또는 `v 1.0.2` 패턴에서 버전을 뽑는다. 없으면 nil.
  static func extractVersion(from releaseNotes: String?) -> String? {
    guard let releaseNotes else { return nil }

    let patterns = [
      #"\[v\s*([0-9]+\.[0-9]+\.[0-9]+)\]"#,
      #"v\s*([0-9]+\.[0-9]+\.[0-9]+)"#
    ]

    for pattern in patterns {
      guard let regex = try? NSRegularExpression(
        pattern: pattern,
        options: .caseInsensitive
      ) else { continue }
      let range = NSRange(
        releaseNotes.startIndex...,
        in: releaseNotes
      )
      guard
        let match = regex.firstMatch(
          in: releaseNotes,
          range: range
        ),
        let versionRange = Range(
          match.range(at: 1),
          in: releaseNotes
        )
      else { continue }
      return String(releaseNotes[versionRange])
    }

    return nil
  }
}
