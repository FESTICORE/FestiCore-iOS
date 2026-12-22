//
//  BearerBoardSnapshot.swift
//  Bearer
//
//  Created by FestiCore on 12/22/26.
//

import BearerDomainInterface
import ComposableArchitecture
import FestiCoreStorageInterface
import Foundation

/// 오프라인에서 처음 열 때 보여 줄, 마지막으로 읽은 기수 보드. 깃발 ID별로 둔다.
public struct BearerBoardSnapshot: Codable, Equatable, Sendable {
  public var ownerUserID: String
  public var board: BearerBoard
  public var festival: BearerFestival?
  public var savedAt: Date
  /// 마지막으로 서버와 맞춘 시각. 오프라인에서 올린 변경은 이 값을 바꾸지 않는다.
  public var syncedAt: Date?

  public init(
    ownerUserID: String,
    board: BearerBoard,
    festival: BearerFestival?,
    savedAt: Date,
    syncedAt: Date? = nil
  ) {
    self.ownerUserID = ownerUserID
    self.board = board
    self.festival = festival
    self.savedAt = savedAt
    self.syncedAt = syncedAt
  }

  /// 지울 때마다 늘어난다. 지우기 전에 시작한 읽기·전송 결과가 저장본을 되살리지 않게 비교한다.
  static var generation: Int {
    @Shared(.inMemory("FestiCore.bearer.boardSnapshotGeneration")) var generation = 0
    return generation
  }

  private static func invalidate() {
    @Shared(.inMemory("FestiCore.bearer.boardSnapshotGeneration")) var generation = 0
    $generation.withLock { $0 += 1 }
  }

  /// 로그아웃·계정 전환 때 모두 지운다.
  public static func removeAll() {
    invalidate()
    @Shared(.bearerBoardSnapshots) var snapshots
    $snapshots.withLock { $0 = [:] }
  }

  /// 깃발을 지웠을 때 그 깃발의 저장본을 지운다.
  public static func remove(flagID: String) {
    invalidate()
    @Shared(.bearerBoardSnapshots) var snapshots
    $snapshots.withLock { $0[flagID] = nil }
  }
}

public extension SharedReaderKey where Self == PersistentSharedKey<[String: BearerBoardSnapshot]>.Default {
  static var bearerBoardSnapshots: Self {
    return Self[
      .persistent(
        "FestiCore.bearer.boardSnapshots",
        encode: { try JSONEncoder().encode($0) },
        decode: { data in
          return try JSONDecoder().decode(
            [String: BearerBoardSnapshot].self,
            from: data
          )
        }
      ),
      default: [:]
    ]
  }
}
