//
//  BearerZonePickerFeatureTests.swift
//  BearerTests
//
//  Created by FestiCore on 12/19/26.
//

import BearerDomainInterface
import ComposableArchitecture
import Testing
@testable import Bearer

@MainActor
struct BearerZonePickerFeatureTests {
  @Test("공백만 쓴 위치는 올리지 않는다")
  func ignoresBlankLabel() async {
    let store = TestStore(initialState: BearerZonePickerFeature.State(
      zones: [],
      selectedZoneID: nil
    )) {
      BearerZonePickerFeature()
    }

    await store.send(.view(.labelChanged("   "))) { $0.label = "   " }
    await store.send(.view(.submitTapped))
  }

  @Test("직접 쓴 위치는 앞뒤 공백을 지워 부모에게 넘긴다")
  func submitsTrimmedLabel() async {
    let store = TestStore(initialState: BearerZonePickerFeature.State(
      zones: [],
      selectedZoneID: nil
    )) {
      BearerZonePickerFeature()
    }

    await store.send(.view(.labelChanged(" 2층 매점 앞 "))) { $0.label = " 2층 매점 앞 " }
    await store.send(.view(.submitTapped))
    await store.receive(.delegate(.picked(.label("2층 매점 앞"))))
  }

  @Test("20자를 넘게 쓰면 20자까지만 받는다")
  func limitsLabelLength() async {
    let store = TestStore(initialState: BearerZonePickerFeature.State(
      zones: [],
      selectedZoneID: nil
    )) {
      BearerZonePickerFeature()
    }

    let long = String(
      repeating: "가",
      count: 25
    )
    await store.send(.view(.labelChanged(long))) {
      $0.label = String(long.prefix(20))
    }
  }

  @Test("존은 고르기만 하고 올리기를 눌러야 넘긴다")
  func picksZone() async {
    let store = TestStore(initialState: BearerZonePickerFeature.State(
      zones: [
        BearerZone(
          id: "zone_a",
          name: "정문"
        )
      ],
      selectedZoneID: nil
    )) {
      BearerZonePickerFeature()
    }

    #expect(store.state.spot == nil)
    await store.send(.view(.zoneTapped("zone_a"))) { $0.selectedZoneID = "zone_a" }
    await store.send(.view(.submitTapped))
    await store.receive(.delegate(.picked(.zone("zone_a"))))
  }
}
