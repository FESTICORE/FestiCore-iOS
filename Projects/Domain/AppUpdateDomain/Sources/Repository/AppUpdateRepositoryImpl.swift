//
//  AppUpdateRepositoryImpl.swift
//  AppUpdateDomain
//
//  Created by FestiCore on 12/4/26.
//

import Foundation

import AppUpdateDomainInterface
import FestiCoreLogger

/// iTunes Lookup API로 FestiCore의 한국 App Store 최신 버전을 조회해 현재 설치 버전과 비교한다.
/// 앱 서버가 아닌 공개 Apple API라 공용 `networkClient` 대신 `URLSession`으로 요청한다(Attendance_iOS와 같다).
public struct AppUpdateRepositoryImpl: AppUpdateRepositoryInterface {
  /// App Store Connect의 FestiCore 앱 ID(번들 ID `io.festiCore.co`).
  static let appStoreID = "6825643987"
  static let country = "kr"
  /// 스플래시가 조회 결과를 기다리므로 응답이 없을 때 오래 붙잡지 않는다.
  static let timeoutInterval: TimeInterval = 5

  private let urlSession: URLSession
  private let currentVersion: String

  public init(
    urlSession: URLSession = .shared,
    currentVersion: String? = nil
  ) {
    self.urlSession = urlSession
    self.currentVersion = currentVersion
      ?? Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
      ?? "1.0.0"
  }

  public func checkForUpdate() async throws(AppUpdateError) -> AppUpdateInfo {
    let appInfo = try await fetchAppStoreInfo()
    return appInfo.toDomain(currentVersion: currentVersion)
  }

  static var lookupURL: URL? {
    var components = URLComponents(string: "https://itunes.apple.com/lookup")
    components?.queryItems = [
      URLQueryItem(
        name: "id",
        value: appStoreID
      ),
      URLQueryItem(
        name: "country",
        value: country
      )
    ]
    return components?.url
  }
}

private extension AppUpdateRepositoryImpl {
  func fetchAppStoreInfo() async throws(AppUpdateError) -> AppStoreInfoDTO {
    guard let url = Self.lookupURL else { throw .lookupFailed }
    let request = URLRequest(
      url: url,
      cachePolicy: .reloadIgnoringLocalCacheData,
      timeoutInterval: Self.timeoutInterval
    )

    let data: Data
    do {
      (data, _) = try await urlSession.data(for: request)
    } catch {
      FestiCoreLogger.error(
        "[AppUpdate] 스토어 조회 실패: \(error.localizedDescription)",
        category: .network
      )
      throw .lookupFailed
    }

    let response: AppUpdateResponseDTO
    do {
      response = try JSONDecoder().decode(
        AppUpdateResponseDTO.self,
        from: data
      )
    } catch {
      FestiCoreLogger.error(
        "[AppUpdate] 스토어 응답 해석 실패: \(error.localizedDescription)",
        category: .network
      )
      throw .invalidResponse
    }

    guard let appInfo = response.results.first else { throw .appNotFound }
    return appInfo
  }
}
