//
//  BearerUseCaseInterface.swift
//  BearerDomain
//
//  Created by FestiCore on 11/3/26.
//

import Dependencies
import Foundation

/// 기수 화면(코드 등록·깃발 프로필·기수 보드)이 하는 일
public protocol BearerUseCaseInterface: Sendable {
  func claim(festivalID: String, code: String) async throws -> BearerClaim
  /// 새 멱등키로 등록 한 건을 만든다. 같은 내용을 다시 보낼 때는 만든 값을 그대로 쓴다.
  func makeRegisterRequest(
    festivalID: String,
    change: BearerProfileChange
  ) -> BearerRegisterRequest
  func register(_ request: BearerRegisterRequest) async throws -> BearerClaim
  func fetchBearerFlags(festivalID: String?) async throws -> [BearerOwnedFlag]
  func fetchPinnedFlag() async throws -> BearerPinnedFlag?
  /// 잠금화면 대표 깃발로 고를 수 있는 팔로우한 깃발(최근 팔로우순)
  func fetchFollowedFlags(festivalID: String?) async throws -> [BearerFollowedFlag]
  /// 기기에 받아 둔 팩에서 축제 이름과 존을 읽는다. 팩이 없으면 빈 존 목록이다.
  func fetchFestival(festivalID: String) async throws -> BearerFestival
  func fetchBoard(flagID: String) async throws -> BearerBoard
  /// 새 멱등키(`transfer-<uuid>`)로 축제 이동 한 건을 만든다. 응답을 받지 못해 다시 보낼 때는 만든 값을 그대로 쓴다.
  func makeFestivalTransferRequest(
    flagID: String,
    fromFestivalID: String,
    toFestivalID: String
  ) -> BearerFestivalTransferRequest
  func transferFestival(_ request: BearerFestivalTransferRequest) async throws -> BearerFestivalTransfer
  func updateProfile(flagID: String, change: BearerProfileChange) async throws -> BearerFlagProfile
  /// 고른 사진을 JPEG 5MB 이하로 맞춘 뒤 올린다. 256×256보다 작으면 올리지 않는다.
  /// 스트림을 끝까지 읽지 않고 취소하면 전송도 취소한다.
  func uploadPhoto(flagID: String, imageData: Data) -> AsyncThrowingStream<BearerPhotoUploadEvent, Error>
  /// 누른 시각과 새 멱등키로 전송 한 건을 만든다.
  func makeStatusRequest(_ change: BearerStatusChange) -> BearerStatusRequest
  func sendStatus(flagID: String, request: BearerStatusRequest) async throws -> BearerFlagStatus
  /// 대기열에 넣는다. 보드를 닫아도 이어서 보낸다.
  func enqueueStatus(flagID: String, ownerUserID: String, request: BearerStatusRequest) async
  func pendingStatus(flagID: String) async -> [BearerStatusRequest]
  func statusEvents(flagID: String) async -> AsyncStream<BearerOutboxEvent>
  func retryPendingStatus() async
  func inviteCoBearer(flagID: String) async throws -> BearerInvite
  func removeCoBearer(flagID: String, userID: String) async throws
  /// 원래 기수만 지울 수 있다. 공동 기수는 `BearerError.notOwner`다.
  func deleteFlag(flagID: String) async throws
}

public enum BearerUseCaseDependency: TestDependencyKey {
  public static var testValue: any BearerUseCaseInterface { MockBearerUseCase() }
  public static var previewValue: any BearerUseCaseInterface { testValue }
}

public extension DependencyValues {
  var bearerUseCase: any BearerUseCaseInterface {
    get { self[BearerUseCaseDependency.self] }
    set { self[BearerUseCaseDependency.self] = newValue }
  }
}
