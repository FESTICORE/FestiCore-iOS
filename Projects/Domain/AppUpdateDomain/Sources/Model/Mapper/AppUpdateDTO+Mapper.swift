//
//  AppUpdateDTO+Mapper.swift
//  AppUpdateDomain
//
//  Created by FestiCore on 12/4/26.
//

import Foundation

import AppUpdateDomainInterface

extension AppStoreInfoDTO {
  /// 스토어 버전이 현재 버전보다 숫자 기준으로 클 때만 업데이트가 있다고 본다(`1.10.0` > `1.9.0`).
  func toDomain(currentVersion: String) -> AppUpdateInfo {
    let isUpdateAvailable = version.compare(
      currentVersion,
      options: .numeric
    ) == .orderedDescending

    return AppUpdateInfo(
      currentVersion: currentVersion,
      latestVersion: version,
      releaseNotes: releaseNotes,
      appStoreURL: trackViewUrl,
      isUpdateAvailable: isUpdateAvailable
    )
  }
}
