//
//  S17BlockedListVisualCaptureTests.swift
//  FestiCoreTests
//
//  Created by FestiCore on 12/1/26.
//

import ComposableArchitecture
import FestiCoreSharedUI
import FestivalDomainInterface
import SwiftUI
import TCAFlow
import XCTest
@testable import Festival
@testable import FestiCore
@testable import Profile

extension FestivalS01VisualCaptureTests {
  /// Figma S17 E–I에서 열리는 실제 탭·스택과 차단 화면을 고정 입력으로 렌더한다.
  func testCaptureBlockedListAndFlagLink() async throws {
    let states: [(String, MainTabCoordinator.State)] = [
      ("S17-E-settings", blockedListTab(.settings)),
      ("S17-F-list", blockedListTab(.list)),
      ("S17-G-confirmation", blockedListTab(.confirmation)),
      ("S17-H-empty", blockedListTab(.empty)),
      ("S17-I-blocked-link", blockedFlagTab()),
    ]
    for colorScheme in [ColorScheme.light, .dark] {
      let theme = colorScheme == .light ? "light" : "dark"
      for (
        name,
        state
      ) in states {
        let store = Store(initialState: state) {
          EmptyReducer<MainTabCoordinator.State, MainTabCoordinator.Action>()
        }
        try await capture(
          MainTabView(store: store),
          name: "\(name)-\(theme)",
          size: CGSize(
            width: 393,
            height: 852
          ),
          colorScheme: colorScheme
        )
      }
    }
  }
}

private extension FestivalS01VisualCaptureTests {
  enum BlockedListCaptureState: Equatable {
    case settings
    case list
    case confirmation
    case empty
  }

  func blockedListTab(_ page: BlockedListCaptureState) -> MainTabCoordinator.State {
    var main = MainTabCoordinator.State(selectedTab: .my)
    var settings = SettingsHomeFeature.State(
      profile: settingsProfile,
      hasSession: true
    )
    if page != .settings {
      var blocked = BlockedListFeature.State()
      let flag = FestivalBlockedFlag(
        flagID: "flag-visual",
        name: "호락호락"
      )
      let members = [
        FestivalBlockedCrewMember(
          userID: "crew-1",
          nickname: "민지"
        ),
        FestivalBlockedCrewMember(
          userID: "crew-2",
          nickname: "준호"
        ),
      ]
      blocked.load = .loaded(.init(
        flags: page == .empty ? [] : [flag],
        crewMembers: page == .empty ? [] : members
      ))
      if page == .confirmation {
        blocked.confirmationTarget = .flag(flag)
        blocked.confirmation = .alert(
          title: "호락호락 차단을 풀까요?",
          message: "깃발 목록과 라이브 보드에서 다시 보여요. 팔로우는 다시 눌러야 해요.",
          confirmTitle: "차단 해제"
        )
      }
      settings.destination = .blockedList(blocked)
    }
    main.profileCoordinatorState.root.destination = .settings(settings)
    return main
  }

  func blockedFlagTab() -> MainTabCoordinator.State {
    var main = MainTabCoordinator.State(selectedTab: .flag)
    var detail = FestivalFlagDetailFeature.State(
      flagID: "flag-visual",
      context: .init(hasSession: true)
    )
    detail.content = .failed(.blocked)
    main.flagCoordinatorState.routes.push(.detail(detail))
    return main
  }
}
