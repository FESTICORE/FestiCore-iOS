//
//  FestivalListAdPlacementTests.swift
//  FestivalTests
//
//  Created by FestiCore on 12/15/26.
//

import Testing
@testable import Festival

struct FestivalListAdPlacementTests {
  /// S00 목록은 축제 카드 3개마다 광고를 하나씩, 순서대로 넣는다.
  @Test func adFollowsEveryThirdFestival() {
    let indexes = (0..<9).map(FestivalListView.adIndex(after:))
    #expect(indexes == [nil, nil, 0, nil, nil, 1, nil, nil, 2])
  }
}
