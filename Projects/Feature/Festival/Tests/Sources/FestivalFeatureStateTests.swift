import FestiCorePackInterface
import FestiCoreUtility
import FestivalDomainInterface
import Foundation
import Testing
@testable import Festival

struct FestivalFeatureStateTests {
  @Test func onlineDetailDisplaysWithoutSavingAnOfflinePack() throws {
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.catalog = [.init(
      id: "festival",
      name: "축제",
      packVersion: 1
    )]
    state.onlineDetailLoading = true
    #expect(state.isPackLoading)
    state.onlineDetail = try JSONDecoder().decode(
      FestivalPackDocument.self,
      from: Data(#"{"id":"festival","name":"온라인 축제","stages":[{"id":"main","name":"메인"}],"timetable":[{"id":"set_1","artist":"가수","stageId":"main","startsAt":"2026-11-05T10:00:00Z"}]}"#.utf8)
    )
    state.onlineDetailLoading = false

    #expect(state.selectedPack == nil)
    #expect(state.cachedPacks.isEmpty)
    #expect(state.displayDocument?.performances.first?.id == "set_1")
    #expect(!state.isPackLoading)

    state.selectedPack = try JSONDecoder().decode(
      FestivalPackDocument.self,
      from: Data(#"{"id":"festival","name":"오프라인 축제"}"#.utf8)
    )
    #expect(state.displayDocument?.name == "온라인 축제")

    state.onlineDetail = nil
    state.onlineDetailFailed = true
    #expect(state.displayDocument?.name == "오프라인 축제")
    #expect(!state.isPackLoading)
  }

  @Test func savedFestivalWinsOverCachedFallbackAndMissingSelectionDoesNot() {
    var state = FestivalFeature.State(selectedFestivalID: "missing")
    state.catalog = [
      .init(
        id: "cached",
        name: "cached",
        packVersion: 1
      ),
      .init(
        id: "saved",
        name: "saved",
        packVersion: 1
      )
    ]
    state.cachedPacks = [
      "cached": CachedFestivalPack(
        festivalID: "cached",
        packVersion: 1,
        etag: "e",
        pack: Data()
      )
    ]

    #expect(state.initialSelectedFestivalID(savedID: "saved") == "saved")
    state.selectedFestivalID = nil
    #expect(state.initialSelectedFestivalID(savedID: "missing") == "cached")
  }

  @Test func imageSourcesDeduplicateAcrossFestivalCards() {
    let image = URL(string: "https://example.com/poster.jpg")!
    var state = FestivalFeature.State()
    state.catalog = [
      .init(
        id: "one",
        name: "하나",
        thumbnailURL: image,
        packVersion: 1
      ),
      .init(
        id: "two",
        name: "둘",
        thumbnailURL: image,
        packVersion: 1
      )
    ]
    state.imageURLs = [image.absoluteString: image]

    #expect(state.imageSourceValues == [image.absoluteString])
    #expect(state.prefetchImageURLs == [image])
  }

  @Test func selectedPackImagesIncludeArtistsAndPerformances() throws {
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.selectedPack = try JSONDecoder().decode(
      FestivalPackDocument.self,
      from: Data(#"""
      {"id":"festival","thumbUrl":"https://example.com/poster.webp",
      "artists":[{"name":"가수","imageUrl":"https://example.com/artist.webp"}],
      "timetable":[{"id":"set_1","imageUrl":"https://example.com/set.webp"}]}
      """#.utf8)
    )
    let urls = ["poster", "artist", "set"].map { URL(string: "https://example.com/\($0).webp")! }
    state.imageURLs = Dictionary(uniqueKeysWithValues: urls.map { ($0.absoluteString, $0) })

    #expect(state.imageSourceValues == urls.map(\.absoluteString))
    #expect(state.prefetchImageURLs == urls)
  }

  @Test func packWithoutTimetablePrefetchesSetImages() throws {
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.selectedPack = try JSONDecoder().decode(
      FestivalPackDocument.self,
      from: Data(#"""
      {"id":"festival","sets":[{"id":"set_1","imageUrl":"https://example.com/set.webp"}]}
      """#.utf8)
    )
    let url = URL(string: "https://example.com/set.webp")!
    state.imageURLs = [url.absoluteString: url]

    #expect(state.imageSourceValues == [url.absoluteString])
    #expect(state.prefetchImageURLs == [url])
  }

  /// Figma Widget Medium Info·Large 하단 바: 고정 깃발 `{깃발} · {존} · {활동}`, 크루 위치 `크루 N명 {존} · M명 {상태}`.
  @Test func widgetSummariesUsePinnedFlagAndCrewPlaces() throws {
    let document = try JSONDecoder().decode(
      FestivalPackDocument.self,
      from: Data(#"{"id":"festival","zones":[{"id":"z_slam","name":"슬램존"},{"id":"z_gate","name":"정문"}]}"#.utf8)
    )
    let pinned = FestivalLiveBoardSnapshot.Flag(
      id: "flg_a",
      name: "호락호락",
      status: "active",
      zoneID: "z_slam",
      activity: "slam",
      thumbnailURL: nil
    )
    let crew = FestivalLiveBoardSnapshot.Crew(
      id: "crew",
      name: "락린이들",
      members: [
        .init(
          id: "a",
          nickname: "a",
          state: "here",
          zoneID: "z_gate"
        ),
        .init(
          id: "b",
          nickname: "b",
          state: "here",
          zoneID: "z_slam"
        ),
        .init(
          id: "c",
          nickname: "c",
          state: "eating",
          zoneID: "z_slam"
        ),
        .init(
          id: "d",
          nickname: "d",
          state: "here",
          zoneID: "z_slam"
        ),
        .init(
          id: "e",
          nickname: "e",
          state: nil,
          zoneID: "z_slam"
        ),
        .init(
          id: "f",
          nickname: "f",
          state: "here",
          zoneID: nil
        ),
      ]
    )
    let board = FestivalLiveBoardSnapshot(
      festivalID: "festival",
      activeFlags: [],
      followedFlags: [pinned],
      crew: crew,
      pinnedFlagID: "flg_a"
    )

    #expect(FestivalFeature.State.widgetPinnedFlagSummary(
      board,
      document: document
    ) == "호락호락 · 슬램존 · 슬램")
    #expect(FestivalFeature.State.widgetCrewLocationSummary(
      crew,
      document: document
    ) == "크루 3명 슬램존 · 1명 정문")
    let unpinned = FestivalLiveBoardSnapshot(
      festivalID: "festival",
      activeFlags: [],
      followedFlags: [pinned],
      crew: nil
    )
    #expect(FestivalFeature.State.widgetPinnedFlagSummary(
      unpinned,
      document: document
    ) == nil)
  }

  /// Figma Widget 종료 1시간 전: 귀가 카드가 받은 가는 길의 마지막 셔틀·막차를 위젯 스냅샷에 함께 저장한다.
  @Test func widgetSnapshotCarriesLoadedShuttleAndTrain() throws {
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.catalog = [.init(
      id: "festival",
      name: "축제",
      packVersion: 1
    )]
    #expect(state.widgetSnapshotContent?.lastShuttleAt == nil)

    state.homeDetails = .loaded(
      "festival",
      FestivalPackDetail.Directions(
        lastShuttleAt: "2026-11-22T22:20:00+09:00",
        lastTrainAt: "2026-11-22T22:32:00+09:00",
        shuttle: .init(
          body: nil,
          stopName: "정문 셔틀 정류장"
        ),
        transit: .init(
          body: nil,
          stationName: "킨텍스역"
        )
      )
    )

    let snapshot = try #require(state.widgetSnapshotContent)
    #expect(snapshot.lastShuttleAt == "2026-11-22T22:20:00+09:00".isoDate)
    #expect(snapshot.shuttleStopName == "정문 셔틀 정류장")
    #expect(snapshot.lastTrainAt == "2026-11-22T22:32:00+09:00".isoDate)
    #expect(snapshot.trainStationName == "킨텍스역")

    // 다른 축제의 가는 길은 쓰지 않는다.
    state.homeDetails = .loaded(
      "other",
      FestivalPackDetail.Directions(lastShuttleAt: "2026-11-22T22:20:00+09:00")
    )
    #expect(state.widgetSnapshotContent?.lastShuttleAt == nil)
  }

  @Test func widgetSnapshotPreservesClockChangesWithoutComparisonChurn() throws {
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.catalog = [.init(
      id: "festival",
      name: "축제",
      packVersion: 1
    )]
    state.homeDetails = .loaded(
      "festival",
      FestivalPackDetail.Directions(
        lastShuttleAt: "23:40",
        lastTrainAt: "00:20"
      )
    )
    let original = try #require(state.widgetSnapshotContent)
    #expect(original == state.widgetSnapshotContent)
    #expect(original.updatedAt == .distantPast)
    #expect(original.lastShuttleClock == "23:40")
    #expect(original.lastTrainClock == "00:20")
    #expect(original.lastShuttleAt == nil)
    #expect(original.lastTrainAt == nil)
    state.homeDetails = .loaded(
      "festival",
      FestivalPackDetail.Directions(
        lastShuttleAt: "23:50",
        lastTrainAt: "00:20"
      )
    )
    #expect(original != state.widgetSnapshotContent)
  }

  @Test func widgetContentUsesRealScheduleAndClearsSavedStateOnLogout() throws {
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.catalog = [.init(
      id: "festival",
      name: "축제",
      firstDate: "2026-11-05",
      lastDate: "2026-11-06",
      packVersion: 1
    )]
    state.onlineDetail = try JSONDecoder().decode(
      FestivalPackDocument.self,
      from: Data(#"{"id":"festival","days":[{"date":"2026-11-06","startsAt":"2026-11-06T14:00:00+09:00"},{"date":"2026-11-05","startsAt":"2026-11-05T09:00:00+09:00"},{"startsAt":"2026-11-07T09:00:00+09:00"}],"stages":[{"id":"main","name":"메인"}],"sets":[{"id":"set_1","artist":"가수","stageId":"main","startsAt":"2026-11-05T10:00:00+09:00","endsAt":"2026-11-05T11:00:00+09:00"}]}"#.utf8)
    )
    state.hasSession = true
    state.mySchedule = .init(
      festivalID: "festival",
      setIDs: ["set_1"]
    )

    let signedIn = try #require(state.widgetContent)
    #expect(signedIn.festivalID == "festival")
    #expect(signedIn.hasPack == false)
    #expect(signedIn.performances.map(\.id) == ["set_1"])
    #expect(signedIn.performances[0].artist == "가수")
    #expect(signedIn.performances[0].stageName == "메인")
    #expect(signedIn.performances[0].isSaved)
    #expect(signedIn.performances[0].endsAt > signedIn.performances[0].startsAt)
    // Figma Widget 공연 전·종료 후: 날짜순 일자와 개장 시각. 날짜 없는 일자는 뺀다.
    #expect(signedIn.days == [
      .init(
        date: try #require("2026-11-05".date(as: .day)),
        opensAt: "2026-11-05T09:00:00+09:00".isoDate
      ),
      .init(
        date: try #require("2026-11-06".date(as: .day)),
        opensAt: "2026-11-06T14:00:00+09:00".isoDate
      ),
    ])
    let comparison = try #require(state.widgetSnapshotContent)
    #expect(comparison.updatedAt == .distantPast)
    #expect(comparison == state.widgetSnapshotContent)
    let saved = comparison.withUpdatedAt(Date(timeIntervalSince1970: 1_000))
    #expect(saved.updatedAt == Date(timeIntervalSince1970: 1_000))
    #expect(saved.performances == comparison.performances)

    state.hasSession = false
    state.clearAccountData()
    #expect(state.widgetContent?.performances[0].isSaved == false)
    #expect(state.widgetContent?.crewName == nil)

    state.selectedFestivalID = nil
    #expect(state.widgetContent == nil)
  }

  @Test func widgetContentTracksPackDeletionWithoutDroppingOnlineDetail() throws {
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.catalog = [.init(
      id: "festival",
      name: "축제",
      packVersion: 1
    )]
    let document = try JSONDecoder().decode(
      FestivalPackDocument.self,
      from: Data(#"{"id":"festival","name":"축제"}"#.utf8)
    )
    state.selectedPack = document
    state.cachedPacks["festival"] = CachedFestivalPack(
      festivalID: "festival",
      packVersion: 1,
      etag: "e",
      pack: Data()
    )
    #expect(state.widgetContent?.hasPack == true)

    state.cachedPacks["festival"] = nil
    state.selectedPack = nil
    state.onlineDetail = document
    #expect(state.widgetContent?.hasPack == false)
    #expect(state.widgetContent?.festivalName == "축제")
  }

  @Test func widgetContentDoesNotExposeRawStageID() throws {
    var state = FestivalFeature.State(selectedFestivalID: "festival")
    state.catalog = [.init(
      id: "festival",
      name: "축제",
      packVersion: 1
    )]
    state.onlineDetail = try JSONDecoder().decode(
      FestivalPackDocument.self,
      from: Data(#"{"id":"festival","timetable":[{"id":"set_1","artist":"가수","stageId":"stage_internal_42","startsAt":"2026-11-05T10:00:00+09:00","endsAt":"2026-11-05T11:00:00+09:00"}]}"#.utf8)
    )

    #expect(state.widgetContent?.performances.first?.stageName == "무대 정보 없음")
  }
}
