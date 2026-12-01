//
//  BlockedFlagFilteringLiveBoardService.swift
//  FestivalDomainInterface
//
//  Created by FestiCore on 12/1/26.
//

/// 라이브 보드 서비스의 결과에서 차단한 사용자의 깃발을 뺀다. 라이브 보드를 받는 모든 화면이 같은 서비스를 거치므로
/// 한 곳에서 거른다. 서비스의 캐시는 거르기 전 값이라 차단 목록이 바뀌어도 다시 받을 필요가 없다.
public struct BlockedFlagFilteringLiveBoardService: FestivalLiveBoardService {
  private let base: any FestivalLiveBoardService
  private let blockedFlagStore: FestivalBlockedFlagStore

  public init(
    base: any FestivalLiveBoardService,
    blockedFlagStore: FestivalBlockedFlagStore
  ) {
    self.base = base
    self.blockedFlagStore = blockedFlagStore
  }

  public func refresh(for festivalID: String) async throws -> FestivalLiveBoardSnapshot {
    return try await base.refresh(for: festivalID).excludingFlags(blockedFlagStore.flagIDs)
  }
}
