//
//  MockAppUpdateRepository.swift
//  AppUpdateDomainInterface
//
//  Created by FestiCore on 12/4/26.
//

import IssueReporting

/// 테스트·프리뷰용 Repository 대역. 주입하지 않고 호출하면 미등록 이슈를 기록한다.
public struct MockAppUpdateRepository: AppUpdateRepositoryInterface {
  private let check: @Sendable () async throws(AppUpdateError) -> AppUpdateInfo

  public init(
    checkForUpdate: @escaping @Sendable () async throws(AppUpdateError) -> AppUpdateInfo = {
      reportIssue("appUpdateRepository 미등록")
      throw AppUpdateError.lookupFailed
    }
  ) {
    check = checkForUpdate
  }

  public func checkForUpdate() async throws(AppUpdateError) -> AppUpdateInfo {
    return try await check()
  }
}
