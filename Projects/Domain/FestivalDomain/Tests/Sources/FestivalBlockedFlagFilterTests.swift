//
//  FestivalBlockedFlagFilterTests.swift
//  FestivalDomainTests
//
//  Created by FestiCore on 12/1/26.
//

import Dependencies
import FestivalDomainInterface
import Foundation
import Testing
@testable import FestivalDomain

@Suite("차단한 깃발 거르기")
struct FestivalBlockedFlagFilterTests {
  @Test("라이브 보드 서비스는 차단한 사용자의 깃발을 활성·팔로우·디렉토리 목록에서 빼고 대표 깃발이면 비운다")
  func serviceExcludesBlockedFlags() async throws {
    let store = FestivalBlockedFlagStore()
    store.replace(["blocked"])
    let service = BlockedFlagFilteringLiveBoardService(
      base: BoardService(),
      blockedFlagStore: store
    )

    let board = try await service.refresh(for: "fst")

    #expect(board.activeFlags.map(\.id) == ["ok"])
    #expect(board.followedFlags.map(\.id) == ["ok"])
    #expect(board.directoryFlags.map(\.id) == ["ok"])
    #expect(board.pinnedFlagID == nil)
  }

  @Test("차단 목록이 비면 목록과 대표 깃발을 그대로 둔다")
  func emptyStoreKeepsBoard() async throws {
    let service = BlockedFlagFilteringLiveBoardService(
      base: BoardService(),
      blockedFlagStore: FestivalBlockedFlagStore()
    )

    let board = try await service.refresh(for: "fst")

    #expect(board.directoryFlags.map(\.id) == ["blocked", "ok"])
    #expect(board.pinnedFlagID == "blocked")
  }

  @Test("차단 목록이 바뀌면 같은 서비스의 다음 조회부터 바뀐 목록으로 거른다")
  func serviceFollowsStoreChanges() async throws {
    let store = FestivalBlockedFlagStore()
    let service = BlockedFlagFilteringLiveBoardService(
      base: BoardService(),
      blockedFlagStore: store
    )

    #expect(try await service.refresh(for: "fst").directoryFlags.count == 2)
    store.replace(["ok"])
    #expect(try await service.refresh(for: "fst").directoryFlags.map(\.id) == ["blocked"])
    store.clear()
    #expect(try await service.refresh(for: "fst").directoryFlags.count == 2)
  }

  @Test("스냅샷의 excludingFlags는 대표 깃발이 차단 대상이면 nil로 만든다")
  func excludingFlagsClearsPinnedFlag() async throws {
    let board = try await BoardService().refresh(for: "fst")

    #expect(board.excludingFlags(["blocked"]).pinnedFlagID == nil)
    #expect(board.excludingFlags(["ok"]).pinnedFlagID == "blocked")
    #expect(board.excludingFlags([]) == board)
  }

  @Test("유스케이스를 거친 차단은 서버가 돌려준 전체 목록으로 저장소를 바꾸고 비우면 지운다")
  func useCaseBlockReplacesAndClearsStore() async throws {
    let store = FestivalBlockedFlagStore()
    let useCase = withDependencies {
      $0.festivalFlagDetailRepository = BlockRepository(store: store)
    } operation: {
      FestivalFlagDetailUseCaseImpl()
    }

    let flagIDs = try await useCase.block(flagID: "flg_1")

    #expect(flagIDs == ["flg_1", "flg_2"])
    #expect(store.flagIDs == ["flg_1", "flg_2"])
    useCase.clearBlockedFlags()
    #expect(store.flagIDs.isEmpty)
  }
}

private struct BoardService: FestivalLiveBoardService {
  func refresh(for festivalID: String) async throws -> FestivalLiveBoardSnapshot {
    let blocked = FestivalLiveBoardSnapshot.Flag(
      id: "blocked",
      name: "차단",
      status: "active",
      zoneID: nil,
      activity: nil,
      thumbnailURL: nil
    )
    let ok = FestivalLiveBoardSnapshot.Flag(
      id: "ok",
      name: "정상",
      status: "active",
      zoneID: nil,
      activity: nil,
      thumbnailURL: nil
    )
    return FestivalLiveBoardSnapshot(
      festivalID: festivalID,
      activeFlags: [blocked, ok],
      followedFlags: [blocked, ok],
      crew: nil,
      pinnedFlagID: "blocked",
      directoryFlags: [blocked, ok]
    )
  }
}

private struct BlockRepository: FestivalFlagDetailRepositoryInterface {
  let store: FestivalBlockedFlagStore

  func detail(flagID _: String) async throws(FestivalFlagDetailError) -> FestivalFlagDetail {
    throw .unavailable
  }

  func report(
    flagID _: String,
    reason _: FestivalFlagReportReason
  ) async throws(FestivalFlagReportError) {
    throw .unavailable
  }

  func setPinnedFlag(_: String?) async throws(FestivalFlagPinError) -> String? {
    throw .unavailable
  }

  func block(flagID _: String) async throws(FestivalFlagBlockError) -> [String] {
    store.replace(["flg_1", "flg_2"])
    return ["flg_1", "flg_2"]
  }

  func blockedFlagIDs() async throws(FestivalFlagBlockError) -> [String] {
    return ["flg_1"]
  }

  func clearBlockedFlags() {
    store.clear()
  }
}
