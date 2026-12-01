//
//  FestivalFlagModerationRepositoryTests.swift
//  FestivalDomainTests
//
//  Created by FestiCore on 12/2/26.
//

import Dependencies
import FestiCoreAuthInterface
import FestiCoreNetworkInterface
import FestivalDomain
import FestivalDomainInterface
import Foundation
import Testing

@Suite("깃발 차단 목록과 필터 동기화")
struct FestivalFlagModerationRepositoryTests {
  private let sessionID = UUID()

  @Test("설정 화면을 열어도 이미 차단한 깃발 ID가 필터에서 사라지지 않는다")
  func displayListDoesNotChangeBlockedIDs() async throws {
    let client = FlagModerationClient(refreshSucceeds: false)
    let store = FestivalBlockedFlagStore()
    store.replace(["flag_selected", "flag_related"])

    let list = try await repository(
      client: client,
      store: store
    ).blockedList()

    #expect(list.flags.map(\.flagID) == ["flag_selected"])
    #expect(store.flagIDs == ["flag_selected", "flag_related"])
    #expect(await client.requests.map(\.path) == ["api/v1/flags/blocked/list"])
  }

  @Test(
    "차단 해제 후 서버 필터를 반영하고 조회 실패 시 남은 차단을 유지한다",
    arguments: [true, false]
  )
  func reconcilesBlockedIDsAfterUnblock(refreshSucceeds: Bool) async throws {
    let client = FlagModerationClient(refreshSucceeds: refreshSucceeds)
    let store = FestivalBlockedFlagStore()
    store.replace(["flag_selected", "flag_related", "flag_stale"])

    try await repository(
      client: client,
      store: store
    ).unblockFlag(flagID: "flag_selected")

    #expect(store.flagIDs == (refreshSucceeds ? ["flag_related", "flag_other"] : ["flag_related", "flag_stale"]))
    let requests = await client.requests
    #expect(requests.map(\.method) == ["DELETE", "GET"])
    #expect(requests.map(\.path) == ["api/v1/flags/blocked/flag_selected", "api/v1/flags/blocked"])
    #expect(requests.map(\.authorization) == [.sessionBound(sessionID), .sessionBound(sessionID)])
  }

  private func repository(
    client: FlagModerationClient,
    store: FestivalBlockedFlagStore
  ) -> FestivalFlagDetailRepositoryImpl {
    return withDependencies {
      $0.networkClient = client
      $0.authService = FlagModerationAuthService(sessionID: sessionID)
      $0.festivalBlockedFlagStore = store
    } operation: {
      FestivalFlagDetailRepositoryImpl()
    }
  }
}

private actor FlagModerationClient: FestiCoreNetworkClient {
  struct Request: Sendable {
    let path: String
    let method: String
    let authorization: FestiCoreAuthorization
  }

  private let refreshSucceeds: Bool
  private(set) var requests: [Request] = []

  init(refreshSucceeds: Bool) {
    self.refreshSucceeds = refreshSucceeds
  }

  func send<R: FestiCoreDataRequest, T: Decodable & Sendable>(
    _ request: R,
    as type: T.Type
  ) async throws(FestiCoreNetworkError) -> T {
    let response = try await sendResponse(request)
    if response.statusCode == 204, let empty = FestiCoreEmptyResponse() as? T { return empty }
    do {
      return try JSONDecoder().decode(
        type,
        from: response.data
      )
    } catch {
      throw .decoding(.failed(error))
    }
  }

  func send<R: FestiCoreDataRequest>(_ request: R) async throws(FestiCoreNetworkError) -> R.Response {
    return try await send(
      request,
      as: R.Response.self
    )
  }

  func sendResponse<R: FestiCoreDataRequest>(
    _ request: R
  ) async throws(FestiCoreNetworkError) -> FestiCoreHTTPResponse {
    requests.append(.init(
      path: request.path,
      method: request.method.rawValue,
      authorization: request.authorization
    ))
    switch request.path {
    case "api/v1/flags/blocked/flag_selected":
      return .init(
        statusCode: 204,
        data: Data()
      )
    case "api/v1/flags/blocked":
      guard refreshSucceeds else { throw .transport(.timedOut) }
      let json = #"{"code":"SUCCESS","message":"OK","data":{"flagIds":["flag_related","flag_other"]}}"#
      return .init(
        statusCode: 200,
        data: Data(json.utf8)
      )
    case "api/v1/flags/blocked/list":
      let json = #"{"code":"SUCCESS","message":"OK","data":{"flags":[{"flagId":"flag_selected","name":"선택 깃발"}],"crewMembers":[]}}"#
      return .init(
        statusCode: 200,
        data: Data(json.utf8)
      )
    default:
      throw .request(.invalidURL)
    }
  }

  func upload<R: FestiCoreUploadRequest>(_ request: R) async throws(FestiCoreNetworkError) -> R.Response {
    throw .request(.invalidURL)
  }

  func upload(_ request: some FestiCoreFileUploadRequest) async throws(FestiCoreNetworkError) {
    throw .request(.invalidURL)
  }
}

private struct FlagModerationAuthService: AuthService {
  let sessionID: UUID

  var isLoggedIn: Bool { return true }
  var refreshToken: String? { return nil }
  var currentUserID: String? { return nil }
  var authenticatedSessionID: UUID? { return sessionID }
  var hasPendingLocalClear: Bool { return false }
  var hasUnconfirmedRevocation: Bool { return false }
  var hasPendingSignOutCleanup: Bool { return false }
  var hasPendingWithdrawalAuthorizationCleanup: Bool { return false }
  var hasPendingWithdrawalCleanup: Bool { return false }

  func stageSession(
    accessToken _: String,
    refreshToken _: String
  ) async -> UUID { return sessionID }
  func commitSession(_: UUID) async -> Bool { return false }
  func discardSession(_: UUID) async -> Bool { return false }
  func signOut(ifSession _: UUID) async -> Bool { return false }
  func rememberUserID(_: String) async {}
  func signOut() async -> Bool { return false }
  func signOut(ifSessionIDMatches _: UUID) async -> Bool { return false }
  func prepareRevocation(
    _: AuthRevocationKind,
    ifSessionIDMatches _: UUID
  ) async -> Bool { return false }
  func finishRevocationRequest() async {}
  func confirmSignOut() async -> Bool { return false }
  func confirmWithdrawalAuthorizationRejected() async -> Bool { return false }
  func retryUnconfirmedLocalCleanup() async -> Bool { return false }
  func completeWithdrawal() async -> Bool { return false }
}
