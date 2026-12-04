//
//  AppUpdateRepositoryInterface.swift
//  AppUpdateDomainInterface
//
//  Created by FestiCore on 12/4/26.
//

import Dependencies

/// App Store 조회 결과를 현재 설치 버전과 비교해 돌려주는 Repository 계약.
/// 스토어 통신은 구현 쪽에 두고 UseCase는 이 계약만 쓴다.
public protocol AppUpdateRepositoryInterface: Sendable {
  func checkForUpdate() async throws(AppUpdateError) -> AppUpdateInfo
}

public enum AppUpdateRepositoryDependency: TestDependencyKey {
  public static var testValue: any AppUpdateRepositoryInterface { return MockAppUpdateRepository() }
  public static var previewValue: any AppUpdateRepositoryInterface { return testValue }
}

public extension DependencyValues {
  var appUpdateRepository: any AppUpdateRepositoryInterface {
    get { self[AppUpdateRepositoryDependency.self] }
    set { self[AppUpdateRepositoryDependency.self] = newValue }
  }
}
