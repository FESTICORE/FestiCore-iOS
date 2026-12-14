//
//  NativeAdsVisualCaptureTests.swift
//  FestiCoreTests
//
//  Created by FestiCore on 12/1/26.
//

import ComposableArchitecture
import FestiCoreDesignKit
import FestivalDomain
import FestivalDomainInterface
import Foundation
import SwiftUI
import Vision
import XCTest
@testable import Festival
@testable import Profile

extension FestivalS01VisualCaptureTests {
  func testCaptureNativeAdPlacementStates() async throws {
    let boardState = try fixture(.basic)
    let board = try XCTUnwrap(boardState.liveBoard)
    let catalogAd = try XCTUnwrap(URL(string: "https://example.com/"))
    let payload = try XCTUnwrap(FCNativeAdCard.Ad(
      advertiser: "광고주 이름",
      media: Image(systemName: "photo"),
      title: "광고 제목",
      message: "광고 본문은 두 줄까지 보여줘요",
      destination: catalogAd,
      disclosureURL: catalogAd
    ))
    let time = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-07T09:50:00Z"))
    var listState = boardState
    listState.viewState = .loaded
    listState.hasFinishedFirstCatalogRefresh = true
    for index in 1...3 {
      listState.catalog.append(.init(
        id: "ad-fixture-\(index)",
        name: "페스티벌 \(index)",
        venue: "공연장",
        firstDate: "2026-11-08",
        lastDate: "2026-11-08",
        packVersion: 1,
        status: "upcoming"
      ))
    }
    var flagState = FestivalFlagFeature.State(festivalID: board.festivalID)
    flagState.viewState = .loaded
    flagState.snapshot = FestivalLiveBoardSnapshot(
      festivalID: board.festivalID,
      activeFlags: board.activeFlags,
      followedFlags: board.followedFlags,
      crew: board.crew,
      directoryFlags: board.followedFlags + board.activeFlags.filter { flag in
        !board.followedFlags.contains { $0.id == flag.id }
      }
    )
    var pack = PackDetailFeature.State(
      festivalID: "festival",
      title: "원더리벳 2026"
    )
    pack.load = .loaded
    pack.tab = .checklist
    pack.detail = packDetailFixture

    try await withDependencies {
      $0.date.now = time
    } operation: {
      let routes: [(name: String, placement: FCNativeAdCard.Placement, height: CGFloat, view: AnyView)] = [
        ("S00", .festivalList, 2040, AnyView(FestivalView(store: Store(initialState: listState) {
          EmptyReducer<FestivalFeature.State, FestivalFeature.Action>()
        }))),
        ("S01", .liveBoard, 2037, AnyView(FestivalLiveBoardRouteView(store: Store(initialState: boardState) {
          EmptyReducer<FestivalFeature.State, FestivalFeature.Action>()
        } withDependencies: {
          $0.festivalLiveBoardUseCase = FestivalLiveBoardUseCaseImpl()
        }))),
        ("S04", .flagDirectory, 2014, AnyView(FestivalFlagView(store: Store(initialState: flagState) {
          EmptyReducer<FestivalFlagFeature.State, FestivalFlagFeature.Action>()
        }))),
        ("S05", .flagDetail, 1304, AnyView(FestivalFlagDetailView(store: Store(
          initialState: flagDetailState(
            .basic,
            now: time
          )
        ) {
          EmptyReducer<FestivalFlagDetailFeature.State, FestivalFlagDetailFeature.Action>()
        }))),
        ("S12", .packChecklist, 1163, AnyView(PackDetailView(store: Store(initialState: pack) {
          EmptyReducer<PackDetailFeature.State, PackDetailFeature.Action>()
        }))),
        ("More", .profile, 852, AnyView(ProfileView(store: Store(
          initialState: moreState(
            signedIn: true,
            packs: moreSamplePacks
          )
        ) {
          EmptyReducer<ProfileFeature.State, ProfileFeature.Action>()
        }))),
      ]

      for scheme in [ColorScheme.light, .dark] {
        let suffix = scheme == .dark ? "dark" : "light"
        for route in routes {
          try await capture(
            route.view
              .environment(
                \.fcNativeAds,
                [route.placement: AnyView(FCNativeAdCard(payload))]
              )
              .environment(
                \.fcFestivalListAds,
                route.placement == .festivalList ? [AnyView(FCNativeAdCard(payload))] : []
              ),
            name: "\(route.name)-ad-\(suffix)",
            size: CGSize(
              width: 393,
              height: route.height
            ),
            colorScheme: scheme
          )
          if route.placement == .packChecklist {
            try assertPackChecklistAd(named: "S12-ad-\(suffix)")
          }
        }
      }
    }
  }

  private func assertPackChecklistAd(named name: String) throws {
    let png = FileManager.default.temporaryDirectory
      .appendingPathComponent("FestiCore-S01-Visual")
      .appendingPathComponent("\(name).png")
    let request = VNRecognizeTextRequest()
    request.recognitionLanguages = ["ko-KR", "en-US"]
    request.minimumTextHeight = 0.006
    try VNImageRequestHandler(url: png).perform([request])
    let rows = try XCTUnwrap(request.results).compactMap { observation in
      return observation.topCandidates(1).first?.string.filter { !$0.isWhitespace }
    }
    XCTAssertTrue(
      rows.contains { $0.contains("챙길것") },
      "준비물 본문을 표시해야 한다: \(name)"
    )
    XCTAssertTrue(
      rows.contains { $0.contains("광고제목") },
      "광고가 준비물 본문에 표시되어야 한다: \(name)"
    )
    XCTAssertFalse(
      rows.contains { $0.contains("마지막셔틀") },
      "가는 길 본문이 비치면 안 된다: \(name)"
    )
  }
}
