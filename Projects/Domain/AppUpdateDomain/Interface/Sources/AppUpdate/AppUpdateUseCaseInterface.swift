//
//  AppUpdateUseCaseInterface.swift
//  AppUpdateDomainInterface
//
//  Created by FestiCore on 12/4/26.
//

import Dependencies

/// 앱 시작 때 새 버전 안내가 필요한지 판단하는 UseCase 계약.
/// 새 버전이 있을 때만 값을 돌려주고 최신이면 nil을 돌려준다.
public protocol AppUpdateUseCaseInterface: Sendable {
  func checkForUpdate() async throws(AppUpdateError) -> AppUpdateInfo?
}

public enum AppUpdateUseCaseDependency: TestDependencyKey {
  public static var testValue: any AppUpdateUseCaseInterface { return MockAppUpdateUseCase() }
  public static var previewValue: any AppUpdateUseCaseInterface { return testValue }
}

public extension DependencyValues {
  var appUpdateUseCase: any AppUpdateUseCaseInterface {
    get { self[AppUpdateUseCaseDependency.self] }
    set { self[AppUpdateUseCaseDependency.self] = newValue }
  }
}
