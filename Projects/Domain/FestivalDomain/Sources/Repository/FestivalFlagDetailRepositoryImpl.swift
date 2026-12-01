//
//  FestivalFlagDetailRepositoryImpl.swift
//  FestivalDomain
//
//  Created by FestiCore on 11/7/26.
//

import APIEndpoint
import Dependencies
import FestiCoreAuthInterface
import FestiCoreNetworkInterface
import FestivalDomainInterface
import Foundation

/// 공용 네트워크 클라이언트로 깃발 상세를 받고 신고·차단·대표 깃발 지정을 보낸다. 사진 경로는 앱의 이미지 주소 해석기를 쓴다.
public struct FestivalFlagDetailRepositoryImpl: FestivalFlagDetailRepositoryInterface {
  @Dependency(\.networkClient) private var client
  @Dependency(\.authService) private var authService
  @Dependency(\.festivalCatalogService) private var catalogService
  @Dependency(\.festivalBlockedFlagStore) private var blockedFlagStore

  public init() {}

  public func detail(flagID: String) async throws(FestivalFlagDetailError) -> FestivalFlagDetail {
    // 경로 한 칸에 들어가는 서버 ID 형식만 보낸다.
    guard Self.isValidID(flagID) else { throw .notFound }
    guard !blockedFlagStore.flagIDs.contains(flagID) else { throw .blocked }
    let response: FestivalFlagDetailResponseDTO
    do {
      response = try await client.send(
        PublicFlagRequest.detail(flagID: flagID),
        as: FestivalFlagDetailResponseDTO.self
      )
    } catch {
      throw Self.map(error)
    }
    guard response.code == "SUCCESS", response.data.id == flagID else { throw .invalidResponse }
    return try response.data.toDomain(imageURL: catalogService.imageURL(for:))
  }

  // MARK: - 신고

  public func report(
    flagID: String,
    reason: FestivalFlagReportReason
  ) async throws(FestivalFlagReportError) {
    guard Self.isValidID(flagID) else { throw .invalidRequest }
    let response: FestivalFlagReportResponseDTO
    do {
      response = try await client.send(
        FlagUserRequest.report(
          flagID: flagID,
          body: FestivalFlagActionBodyMapper.reportBody(reason)
        ),
        as: FestivalFlagReportResponseDTO.self
      )
    } catch {
      throw Self.mapReport(error)
    }
    guard response.code == "SUCCESS", !response.data.reportId.isEmpty else { throw .invalidResponse }
  }

  // MARK: - 사용자 차단

  public func block(flagID: String) async throws(FestivalFlagBlockError) -> [String] {
    guard Self.isValidID(flagID) else { throw .invalidRequest }
    let response: FestivalFlagBlockResponseDTO
    do {
      response = try await client.send(
        FlagUserRequest.block(flagID: flagID),
        as: FestivalFlagBlockResponseDTO.self
      )
    } catch {
      throw Self.mapBlock(error)
    }
    guard response.code == "SUCCESS", response.data.flagId == flagID else { throw .invalidResponse }
    blockedFlagStore.replace(response.data.blockedFlagIds)
    return response.data.blockedFlagIds
  }

  public func blockedFlagIDs() async throws(FestivalFlagBlockError) -> [String] {
    return try await refreshBlockedFlagIDs(sessionID: nil)
  }

  public func blockedList() async throws(FestivalFlagBlockError) -> FestivalBlockedList {
    let sessionID = try await authenticatedSessionID()
    let response: BaseResponseDTO<FestivalBlockedListDataDTO>
    do {
      response = try await client.send(
        FlagUserRequest.blockedList(sessionID: sessionID),
        as: BaseResponseDTO<FestivalBlockedListDataDTO>.self
      )
    } catch {
      throw Self.mapBlock(error)
    }
    guard response.code == "SUCCESS",
          response.data.flags.allSatisfy({ Self.isValidID($0.flagId) }),
          response.data.crewMembers.allSatisfy({ Self.isValidID($0.userId) }) else {
      throw .invalidResponse
    }
    guard await authService.authenticatedSessionID == sessionID else { throw .loginRequired }
    return response.data.toDomain()
  }

  public func unblockFlag(flagID: String) async throws(FestivalFlagBlockError) {
    guard Self.isValidID(flagID) else { throw .invalidRequest }
    let sessionID = try await authenticatedSessionID()
    do {
      _ = try await client.send(
        FlagUserRequest.unblock(
          flagID: flagID,
          sessionID: sessionID
        ),
        as: FestiCoreEmptyResponse.self
      )
    } catch {
      throw Self.mapBlock(error)
    }
    guard await authService.authenticatedSessionID == sessionID else { throw .loginRequired }
    // DELETE은 해당 깃발만 해제한다. 조회 실패 시에도 다른 차단은 보존한다.
    blockedFlagStore.remove(flagID)
    _ = try? await refreshBlockedFlagIDs(sessionID: sessionID)
    guard await authService.authenticatedSessionID == sessionID else { throw .loginRequired }
  }

  public func unblockCrewMember(userID: String) async throws(FestivalFlagBlockError) {
    guard Self.isValidID(userID) else { throw .invalidRequest }
    let sessionID = try await authenticatedSessionID()
    do {
      _ = try await client.send(
        CrewRequest.unblockMember(
          userID: userID,
          sessionID: sessionID
        ),
        as: FestiCoreEmptyResponse.self
      )
    } catch {
      throw Self.mapBlock(error)
    }
    guard await authService.authenticatedSessionID == sessionID else { throw .loginRequired }
  }

  public func clearBlockedFlags() {
    blockedFlagStore.clear()
  }

  // MARK: - 잠금화면 대표 깃발

  public func setPinnedFlag(_ flagID: String?) async throws(FestivalFlagPinError) -> String? {
    if let flagID, !Self.isValidID(flagID) { throw .invalidRequest }
    let response: FestivalPinnedFlagResponseDTO
    do {
      response = try await client.send(
        FlagUserRequest.pinnedFlag(body: FestivalFlagActionBodyMapper.pinnedFlagBody(flagID)),
        as: FestivalPinnedFlagResponseDTO.self
      )
    } catch {
      throw Self.mapPin(error)
    }
    // 지정을 요청했는데 다른 깃발이 돌아오면 서버 계약과 다르다.
    guard response.code == "SUCCESS", response.data.pinnedFlagId == flagID else { throw .invalidResponse }
    return response.data.pinnedFlagId
  }
}

private extension FestivalFlagDetailRepositoryImpl {
  func refreshBlockedFlagIDs(sessionID: UUID?) async throws(FestivalFlagBlockError) -> [String] {
    let request = sessionID.map { FlagUserRequest.blockedForSession(sessionID: $0) } ?? .blocked
    let response: FestivalBlockedFlagsResponseDTO
    do {
      response = try await client.send(
        request,
        as: FestivalBlockedFlagsResponseDTO.self
      )
    } catch {
      throw Self.mapBlock(error)
    }
    guard response.code == "SUCCESS" else { throw .invalidResponse }
    if let sessionID, await authService.authenticatedSessionID != sessionID { throw .loginRequired }
    blockedFlagStore.replace(response.data.flagIds)
    return response.data.flagIds
  }

  func authenticatedSessionID() async throws(FestivalFlagBlockError) -> UUID {
    guard let sessionID = await authService.authenticatedSessionID else { throw .loginRequired }
    return sessionID
  }

  static func isValidID(_ id: String) -> Bool {
    return !id.isEmpty && id.utf8.allSatisfy { byte in
      return (48 ... 57).contains(byte) || (65 ... 90).contains(byte) || (97 ... 122).contains(byte)
        || byte == 45 || byte == 95
    }
  }

  static func map(_ error: FestiCoreNetworkError) -> FestivalFlagDetailError {
    switch error {
    case let .response(response):
      guard response.httpStatus == 404 else { return .unavailable }
      return response.code == "FLAG_BLOCKED" ? .blocked : .notFound
    case .decoding:
      return .invalidResponse
    case .request, .transport:
      return .unavailable
    }
  }

  static func mapReport(_ error: FestiCoreNetworkError) -> FestivalFlagReportError {
    switch error {
    case let .response(response):
      if response.isUnauthorized { return .loginRequired }
      switch response.httpStatus {
      case 403 where response.code == "TERMS_REQUIRED": return .termsRequired
      case 404: return .notFound
      case 409 where response.code == "ALREADY_REPORTED": return .alreadyReported
      default: return .unavailable
      }
    case .decoding:
      return .invalidResponse
    case .request:
      return .invalidRequest
    case .transport:
      return .unavailable
    }
  }

  static func mapBlock(_ error: FestiCoreNetworkError) -> FestivalFlagBlockError {
    switch error {
    case let .response(response):
      if response.isUnauthorized { return .loginRequired }
      switch response.httpStatus {
      case 400 where response.code == "CANNOT_BLOCK_SELF": return .cannotBlockSelf
      case 403 where response.code == "TERMS_REQUIRED": return .termsRequired
      case 404: return .notFound
      default: return .unavailable
      }
    case .decoding:
      return .invalidResponse
    case .request:
      return .invalidRequest
    case .transport:
      return .unavailable
    }
  }

  static func mapPin(_ error: FestiCoreNetworkError) -> FestivalFlagPinError {
    switch error {
    case let .response(response):
      if response.isUnauthorized { return .loginRequired }
      switch response.httpStatus {
      case 403 where response.code == "TERMS_REQUIRED": return .termsRequired
      case 409 where response.code == "PIN_NOT_FOLLOWING": return .notFollowing
      default: return .unavailable
      }
    case .decoding:
      return .invalidResponse
    case .request:
      return .invalidRequest
    case .transport:
      return .unavailable
    }
  }
}
