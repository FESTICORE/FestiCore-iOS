//
//  AppUpdateUseCaseTests.swift
//  AppUpdateDomainTests
//
//  Created by FestiCore on 12/4/26.
//

import Dependencies
import Foundation
import Testing

import AppUpdateDomainInterface
@testable import AppUpdateDomain

@Suite("앱 업데이트 UseCase")
struct AppUpdateUseCaseTests {
  @Test("업데이트가 필요하면 업데이트 정보를 돌려준다")
  func returnsAvailableUpdate() async throws {
    let expected = AppUpdateInfo(
      currentVersion: "1.0.0",
      latestVersion: "1.1.0",
      releaseNotes: "새 기능",
      appStoreURL: "https://apps.apple.com/kr/app/id6825643987",
      isUpdateAvailable: true
    )

    let result = try await check(returning: .success(expected))

    #expect(result == expected)
  }

  @Test("최신 버전이면 nil을 돌려준다")
  func returnsNilWhenAlreadyCurrent() async throws {
    let current = AppUpdateInfo(
      currentVersion: "1.1.0",
      latestVersion: "1.1.0",
      releaseNotes: nil,
      appStoreURL: "https://apps.apple.com/kr/app/id6825643987",
      isUpdateAvailable: false
    )

    let result = try await check(returning: .success(current))

    #expect(result == nil)
  }

  @Test("릴리스 노트의 [v x.y.z]를 표시 버전으로 쓴다")
  func prefersVersionInReleaseNotes() async throws {
    let info = AppUpdateInfo(
      currentVersion: "1.0.0",
      latestVersion: "1.1.0",
      releaseNotes: "[v 1.0.2]\n- 버그 수정",
      appStoreURL: "https://apps.apple.com/kr/app/id6825643987",
      isUpdateAvailable: true
    )

    let result = try await check(returning: .success(info))

    #expect(result?.displayVersion == "1.0.2")
    #expect(result?.latestVersion == "1.1.0")
  }

  @Test("대괄호가 없는 v x.y.z도 인식한다")
  func acceptsBareVersionPattern() async throws {
    let info = AppUpdateInfo(
      currentVersion: "1.0.0",
      latestVersion: "1.1.0",
      releaseNotes: "v 2.3.4 릴리스",
      appStoreURL: "https://apps.apple.com/kr/app/id6825643987",
      isUpdateAvailable: true
    )

    let result = try await check(returning: .success(info))

    #expect(result?.displayVersion == "2.3.4")
  }

  @Test("릴리스 노트에 버전이 없으면 latestVersion을 쓴다")
  func fallsBackToLatestVersion() async throws {
    let info = AppUpdateInfo(
      currentVersion: "1.0.0",
      latestVersion: "1.1.0",
      releaseNotes: "버그를 고쳤습니다",
      appStoreURL: "https://apps.apple.com/kr/app/id6825643987",
      isUpdateAvailable: true
    )

    let result = try await check(returning: .success(info))

    #expect(result?.displayVersion == "1.1.0")
  }

  @Test("Repository 오류를 그대로 전달한다")
  func forwardsRepositoryError() async {
    await #expect(throws: AppUpdateError.lookupFailed) {
      try await check(returning: .failure(.lookupFailed))
    }
  }

  @Test(
    "스토어 버전이 숫자 기준으로 더 클 때만 업데이트로 본다",
    arguments: [
      ("1.1.0", "1.0.0", true),
      ("1.10.0", "1.9.0", true),
      ("2.0", "1.9.9", true),
      ("1.0.1", "1.0.0", true),
      ("1.0.0", "1.0.0", false),
      ("1.0.0", "1.0.1", false),
      ("1.9.0", "1.10.0", false)
    ]
  )
  func comparesVersionsNumerically(
    storeVersion: String,
    currentVersion: String,
    expected: Bool
  ) {
    let dto = AppStoreInfoDTO(
      version: storeVersion,
      releaseNotes: nil,
      trackViewUrl: "https://apps.apple.com/kr/app/id6825643987"
    )

    let info = dto.toDomain(currentVersion: currentVersion)

    #expect(info.isUpdateAvailable == expected)
    #expect(info.latestVersion == storeVersion)
    #expect(info.currentVersion == currentVersion)
    #expect(info.appStoreURL == "https://apps.apple.com/kr/app/id6825643987")
  }

  @Test("한국 스토어에서 FestiCore 앱 ID로 조회한다")
  func lookupURLUsesAppIDAndKoreanStore() throws {
    let url = try #require(AppUpdateRepositoryImpl.lookupURL)

    #expect(url.absoluteString == "https://itunes.apple.com/lookup?id=6825643987&country=kr")
  }
}

private extension AppUpdateUseCaseTests {
  func check(returning result: Result<AppUpdateInfo, AppUpdateError>) async throws -> AppUpdateInfo? {
    let useCase = withDependencies {
      $0.appUpdateRepository = MockAppUpdateRepository { () async throws(AppUpdateError) -> AppUpdateInfo in
        return try result.get()
      }
    } operation: {
      AppUpdateUseCaseImpl()
    }
    return try await useCase.checkForUpdate()
  }
}
