import Dependencies
import FestivalDomainInterface

extension FestivalLiveBoardServiceDependency: DependencyKey {
  public static var liveValue: any FestivalLiveBoardService {
    @Dependency(\.festivalBlockedFlagStore) var blockedFlagStore
    return BlockedFlagFilteringLiveBoardService(
      base: NetworkContainer.festivalLiveBoardService,
      blockedFlagStore: blockedFlagStore
    )
  }
}
