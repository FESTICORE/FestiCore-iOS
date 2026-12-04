import ComposableArchitecture
import FestiCoreDesignKit
import FestiCoreSharedUI
import FestivalDomainInterface
import Foundation
import SwiftUI
import XCTest
@testable import Festival

/// Figma S07 크루·S08 크루 참여 확인을 고정 상태로 렌더한다. 시안(Coloring · Light, 375×812)과 같은 라이트 모드로 그린다.
/// S08은 최신 .fig의 393×852와 고정 시각을 사용하고 기하 회귀도 검증한다.
extension FestivalS01VisualCaptureTests {
  func testCaptureCrewModerationInBothThemes() async throws {
    let now = Date()
    let crewID = "figure-crew"
    let target = FestivalCrewFeature.MemberTarget(
      id: "member",
      nickname: "민지",
      isLeader: false
    )
    let leader = FestivalCrewFeature.MemberTarget(
      id: "leader",
      nickname: "한솔",
      isLeader: true
    )
    let members: [FestivalLiveBoardSnapshot.Crew.Member] = [
      .init(
        id: leader.id,
        nickname: leader.nickname,
        state: "here",
        zoneID: nil,
        updatedAt: now
      ),
      .init(
        id: target.id,
        nickname: target.nickname,
        state: "eating",
        zoneID: nil,
        updatedAt: now.addingTimeInterval(-3_700)
      ),
      .init(
        id: "me",
        nickname: "수빈",
        state: "here",
        zoneID: nil,
        updatedAt: now
      ),
      .init(
        id: "another",
        nickname: "로이",
        state: "here",
        zoneID: nil,
        updatedAt: now
      ),
    ]
    let live = FestivalLiveBoardSnapshot.Crew(
      id: crewID,
      name: "락린이들",
      members: members,
      ownerID: leader.id
    )
    let base = FestivalCrewFeature.State(
      crewID: crewID,
      festival: nil,
      sessionUserID: "me",
      live: live
    )
    for scheme in [ColorScheme.light, .dark] {
      let theme = scheme == .light ? "light" : "dark"
      for frame in ["S07-I", "S16-E", "S16-F", "S16-G", "S17-C", "S17-D"] {
        var state = base
        switch frame {
        case "S07-I":
          state.crew = .init(
            id: crewID,
            festivalID: "festival",
            name: live.name,
            ownerID: leader.id,
            members: [],
            inviteCode: nil,
            inviteExpiresAt: nil,
            live: live,
            archivedAt: now
          )
        case "S16-E":
          state.memberSheet = .init(target: target)
        case "S16-F":
          state.memberSheet = .init(
            target: target,
            isReporting: true,
            reason: .nickname
          )
        case "S16-G":
          state.memberSheet = .init(target: leader)
        case "S17-C":
          state.destination = .confirm(.alert(
            title: "민지님을 차단할까요?",
            message: "민지님의 상태와 모여! 알림을 받지 않아요.\n상대에게는 알리지 않으며,\n내 상태는 상대에게 계속 보여요.",
            confirmTitle: "차단하기",
            style: .destructiveConfirmation
          ))
        case "S17-D":
          state.blockedMemberIDs = [target.id]
          state.toast = .memberBlocked(target.nickname)
        default:
          XCTFail("Unknown capture")
        }
        let view = FestivalCrewView(store: Store(initialState: state) {
          EmptyReducer<FestivalCrewFeature.State, FestivalCrewFeature.Action>()
        })
        try await capture(
          view,
          name: "\(frame)-crew-moderation-\(theme)",
          size: CGSize(
          width: 393,
          height: 852
        ),
          colorScheme: scheme
        )
      }
    }
  }

  func testCrewJoinReferenceFixtureMatchesLatestFigma() {
    let invite = crewInviteFixture
    XCTAssertEqual(
      invite.crewName,
      "락린이들"
    )
    XCTAssertEqual(
      invite.festivalName,
      "원더리벳 2026"
    )
    XCTAssertEqual(
      invite.memberCount,
      4
    )
    XCTAssertEqual(
      invite.memberPreview.map(\.nickname),
      ["민지", "로이", "준"]
    )
    XCTAssertEqual(
      invite.expiresAt,
      Date(timeIntervalSince1970: 1_795_253_400)
    )
    var state = FestivalCrewJoinFeature.State(
      code: invite.code,
      hasSession: true
    )
    state.invite = invite
    XCTAssertNil(state.blocker(now: Date(timeIntervalSince1970: 1_795_248_000)))
  }

  func testCrewJoinReferenceGeometryInBothThemes() async throws {
    for scheme in [ColorScheme.light, .dark] {
      let name = "S08-A-reference-\(scheme == .light ? "light" : "dark")"
      try await captureCrewJoinReference(
        name: name,
        now: Date(timeIntervalSince1970: 1_795_248_000),
        scheme: scheme
      )
      let pixels = try crewJoinPixels(name: name)
      let line = crewJoinRGB(
        .lineNormal,
        scheme: scheme
      )
      let card = crewJoinRGB(
        .backgroundElevated,
        scheme: scheme
      )
      // Local .fig 461:22124 / 462:22209: rows54/55/55; compare geometry after 1x resampling.
      for origin in [309, 364] {
        let samples = (origin - 4...origin + 4).map { y in
          let projection = crewJoinProjection(
            pixels,
            x: 150,
            y: y,
            background: card,
            foreground: line
          )
          let positive = max(
            0,
            projection
          )
          let weight = min(
            1,
            positive
          )
          return (
            y: y,
            weight: weight
          )
        }
        let weight = samples.reduce(0.0) { $0 + $1.weight }
        XCTAssertGreaterThanOrEqual(
          weight,
          0.6,
          "Missing divider near \(origin): \(name)"
        )
        guard weight > 0 else { continue }
        let center = samples.reduce(0.0) { $0 + (Double($1.y) + 0.5) * $1.weight } / weight
        XCTAssertLessThanOrEqual(
          weight,
          1.6,
          "Divider width: \(name)"
        )
        XCTAssertEqual(
          center,
          Double(origin) + 0.5,
          accuracy: 0.6,
          "Divider position: \(name)"
        )
        print("S08_DIVIDER \(name) origin=\(origin) weight=\(weight) center=\(center)")
      }
      let background = crewJoinRGB(
        .backgroundNormal,
        scheme: scheme
      )
      let primary = crewJoinRGB(
        .primaryNormal,
        scheme: scheme
      )
      // x110 is inside the join button's leading padding, clear of its centered title.
      let buttonRows = (750...817).filter { y in
        return crewJoinProjection(
          pixels,
          x: 110,
          y: y,
          background: background,
          foreground: primary
        ) > 0.5
      }
      XCTAssertEqual(
        buttonRows.first,
        758,
        "Footer top: \(name)"
      )
      XCTAssertEqual(
        buttonRows.last,
        809,
        "Footer bottom: \(name)"
      )
      XCTAssertEqual(
        buttonRows.count,
        52,
        "Footer height: \(name)"
      )
      for y in [760, 804] {
        assertCrewJoinPixel(
          pixels,
          x: 110,
          y: y,
          rgb: primary,
          name: name
        )
      }
      for y in [752, 814] {
        assertCrewJoinPixel(
          pixels,
          x: 110,
          y: y,
          rgb: background,
          name: name
        )
      }
      // x150 has no notice text above y455; stop the edge scan before the text.
      let noticeFill = crewJoinCompositedRGB(
        .fillStrong,
        over: background,
        scheme: scheme
      )
      let noticeRows = (438...452).filter { y in
        return crewJoinProjection(
          pixels,
          x: 150,
          y: y,
          background: background,
          foreground: noticeFill
        ) > 0.5
      }
      XCTAssertEqual(
        noticeRows.first,
        443,
        "Notice top: \(name)"
      )
      print("S08_EDGES \(name) button=\(buttonRows) notice=\(noticeRows)")
    }
  }

  // Green regression, not red evidence: the current wall clock is already after expiry.
  func testCrewJoinExpiredReferenceUsesInjectedClock() async throws {
    let now = Date(timeIntervalSince1970: 1_795_255_200)
    var state = FestivalCrewJoinFeature.State(
      code: "K7P2QX",
      hasSession: true
    )
    state.invite = crewInviteFixture
    XCTAssertEqual(
      state.blocker(now: now),
      .expired
    )
    let name = "S08-B-expired-reference-light"
    try await captureCrewJoinReference(
      name: name,
      now: now,
      scheme: .light
    )
    let pixels = try crewJoinPixels(name: name)
    // Expired footer is one full-width close button; normal has a ghost cancel here.
    assertCrewJoinPixel(
      pixels,
      x: 30,
      y: 784,
      rgb: crewJoinRGB(
        .primaryNormal,
        scheme: .light
      ),
      name: name
    )
  }

  func testCaptureCrewJoinLongNames() async throws {
    let fixture = crewInviteFixture
    for (
      kind,
      name
    ) in [("korean", String(
      repeating: "뻠",
      count: 12
    )), ("latin", String(
      repeating: "W",
      count: 12
    ))] {
      XCTAssertEqual(
        name.count,
        FestivalCrew.maxNameLength
      )
      let invite = FestivalCrewInvite(
        code: fixture.code,
        crewName: name,
        festivalID: fixture.festivalID,
        festivalName: fixture.festivalName,
        inviterNickname: fixture.inviterNickname,
        memberCount: fixture.memberCount,
        expiresAt: fixture.expiresAt,
        memberPreview: fixture.memberPreview
      )
      for width: CGFloat in [393, 375] {
        for scheme in [ColorScheme.light, .dark] {
          try await captureCrewJoinReference(
            name: "S08-A-long-\(kind)-\(Int(width))-\(scheme == .light ? "light" : "dark")",
            now: Date(timeIntervalSince1970: 1_795_248_000),
            scheme: scheme,
            invite: invite,
            width: width
          )
        }
      }
    }
  }

  private func captureCrewJoinReference(
    name: String,
    now: Date,
    scheme: ColorScheme,
    invite: FestivalCrewInvite? = nil,
    width: CGFloat = 393
  ) async throws {
    try await withDependencies {
      $0.date = .constant(now)
    } operation: {
      var state = FestivalCrewJoinFeature.State(
        code: "K7P2QX",
        hasSession: true
      )
      state.invite = invite ?? crewInviteFixture
      state.load = .loaded
      let view = FestivalCrewJoinView(store: Store(initialState: state) {
        EmptyReducer<FestivalCrewJoinFeature.State, FestivalCrewJoinFeature.Action>()
      })
      try await capture(
        view,
        name: name,
        size: CGSize(
          width: width,
          height: 852
        ),
        topInset: 59,
        colorScheme: scheme
      )
    }
  }

  private func crewJoinPixels(name: String) throws -> [UInt8] {
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("FestiCore-S01-Visual/\(name).png")
    let image = try XCTUnwrap(UIImage(contentsOfFile: url.path)?.cgImage)
    XCTAssertEqual(
      image.width,
      393
    )
    XCTAssertEqual(
      image.height,
      852
    )
    var pixels = [UInt8](
      repeating: 0,
      count: image.width * image.height * 4
    )
    try pixels.withUnsafeMutableBytes { buffer in
      let context = try XCTUnwrap(CGContext(
        data: buffer.baseAddress,
        width: image.width,
        height: image.height,
        bitsPerComponent: 8,
        bytesPerRow: image.width * 4,
        space: try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big
        .rawValue
      ))
      context.draw(
        image,
        in: CGRect(
          x: 0,
          y: 0,
          width: image.width,
          height: image.height
        )
      )
    }
    return pixels
  }

  private func crewJoinRGB(
    _ color: FestiCoreSemanticColor,
    scheme: ColorScheme
  ) -> [Int] {
    let resolved = color.uiColor
      .resolvedColor(with: UITraitCollection(userInterfaceStyle: scheme == .light ? .light : .dark))
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0
    resolved.getRed(
      &red,
      green: &green,
      blue: &blue,
      alpha: &alpha
    )
    return [red, green, blue].map { Int(($0 * 255).rounded()) }
  }

  private func crewJoinProjection(
    _ pixels: [UInt8],
    x: Int,
    y: Int,
    background: [Int],
    foreground: [Int]
  ) -> Double {
    let vector = (0..<3).map { Double(foreground[$0] - background[$0]) }
    let denominator = vector.reduce(0.0) { $0 + $1 * $1 }
    guard denominator > 0 else { return 0 }
    return (0..<3).reduce(0.0) {
      $0 + (Double(pixels[(y * 393 + x) * 4 + $1]) - Double(background[$1])) * vector[$1]
    } / denominator
  }

  private func crewJoinCompositedRGB(
    _ color: FestiCoreSemanticColor,
    over background: [Int],
    scheme: ColorScheme
  ) -> [Int] {
    let resolved = color.uiColor.resolvedColor(with: UITraitCollection(userInterfaceStyle: scheme == .light ? .light : .dark))
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0
    resolved.getRed(
      &red,
      green: &green,
      blue: &blue,
      alpha: &alpha
    )
    return [red, green, blue].enumerated().map { index, channel in
      Int((channel * 255 * alpha + CGFloat(background[index]) * (1 - alpha)).rounded())
    }
  }

  private func assertCrewJoinPixel(
    _ pixels: [UInt8],
    x: Int,
    y: Int,
    rgb: [Int],
    name: String
  ) {
    let actual = (0..<3).map { Int(pixels[(y * 393 + x) * 4 + $0]) }
    print("S08_PIXEL \(name) \(x),\(y) actual=\(actual) expected=\(rgb)")
    for channel in 0..<3 {
      XCTAssertEqual(
        Double(actual[channel]),
        Double(rgb[channel]),
        accuracy: 2,
        "\(name) pixel \(x),\(y)"
      )
    }
  }

  func testCaptureCrewStates() async throws {
    for scenario in CrewScenario.allCases {
      let view: AnyView
      switch scenario {
      case .join:
        for scheme in [ColorScheme.light, .dark] {
          try await captureCrewJoinReference(
            name: scheme == .light ? scenario.rawValue : "\(scenario.rawValue)-dark",
            now: Date(timeIntervalSince1970: 1_795_248_000),
            scheme: scheme
          )
        }
        continue
      case .createName:
        // 크루 만들기는 Figma 시안이 없어 S07·S08과 같은 구성(상단 뒤로·아래 고정 버튼)으로 그린다(확인용).
        var state = FestivalCrewCreateFeature.State(festivalID: "festival")
        state.name = "펜타"
        view = AnyView(FestivalCrewCreateView(store: Store(initialState: state) {
          EmptyReducer<FestivalCrewCreateFeature.State, FestivalCrewCreateFeature.Action>()
        }))
      case .createInvite:
        var state = FestivalCrewCreateFeature.State(festivalID: "festival")
        state.step = .created(FestivalCrew(
          id: "crew",
          festivalID: "festival",
          name: "펜타",
          ownerID: "user-me",
          members: [],
          inviteCode: "K7P2QX",
          inviteExpiresAt: Date(timeIntervalSince1970: 1_786_287_600)
        ))
        view = AnyView(FestivalCrewCreateView(store: Store(initialState: state) {
          EmptyReducer<FestivalCrewCreateFeature.State, FestivalCrewCreateFeature.Action>()
        }))
      case .crew, .cooldown, .menu, .gather:
        let state = try crewState(scenario)
        view = AnyView(FestivalCrewView(store: Store(initialState: state) {
          EmptyReducer<FestivalCrewFeature.State, FestivalCrewFeature.Action>()
        }))
      }
      try await capture(
        view,
        name: scenario.rawValue,
        size: CGSize(
          width: 375,
          height: 812
        ),
        topInset: 44,
        colorScheme: .light
      )
      try await capture(
        view,
        name: "\(scenario.rawValue)-dark",
        size: CGSize(
          width: 375,
          height: 812
        ),
        topInset: 44
      )
    }
  }
}

extension FestivalS01VisualCaptureTests {
  enum CrewScenario: String, CaseIterable {
    case crew = "S07-A-crew"
    case cooldown = "S07-B-cooldown"
    case menu = "S07-C-menu"
    case gather = "S07-F-gather"
    case join = "S08-A-join"
    case createName = "S07-D-create-name"
    case createInvite = "S07-D-create-invite"
  }

  var crewInviteFixture: FestivalCrewInvite {
    return FestivalCrewInvite(
      code: "K7P2QX",
      crewName: "락린이들",
      festivalID: "fst_wonder",
      festivalName: "원더리벳 2026",
      inviterNickname: "민지",
      memberCount: 4,
      // 최신 .fig: 11/21(토) 18:30 KST. API는 먼저 들어온 3명만 공개한다.
      expiresAt: Date(timeIntervalSince1970: 1_795_253_400),
      memberPreview: [
        .init(
          nickname: "민지",
          avatarURL: nil
        ),
        .init(
          nickname: "로이",
          avatarURL: nil
        ),
        .init(
          nickname: "준",
          avatarURL: nil
        ),
      ]
    )
  }

  func crewState(_ scenario: CrewScenario) throws -> FestivalCrewFeature.State {
    let now = Date()
    // 마지막 날 종료 8/8 03:00 KST의 24시간 뒤가 시안의 "8/9(일) 03:00까지"다.
    let festival = try JSONDecoder().decode(
      FestivalPackDocument.self,
      from: Data(
        #"{"id":"fst_penta","name":"펜타포트 락 페스티벌 2026","days":[{"date":"2026-08-07","endsAt":"2026-08-07T18:00:00.000Z"}],"zones":[{"id":"zone_slam","name":"슬램 존"},{"id":"zone_fnb","name":"F&B"},{"id":"zone_toilet","name":"화장실 앞"},{"id":"zone_gate","name":"입구"}]}"#
      .utf8
      )
    )
    let members = [
      FestivalLiveBoardSnapshot.Crew.Member(
        id: "user-minji",
        nickname: "민지",
        state: "here",
        zoneID: "zone_slam",
        updatedAt: now.addingTimeInterval(-2 * 60 - 5)
      ),
      FestivalLiveBoardSnapshot.Crew.Member(
        id: "user-roy",
        nickname: "로이",
        state: "eating",
        zoneID: "zone_fnb",
        updatedAt: now.addingTimeInterval(-5 * 60 - 5)
      ),
      FestivalLiveBoardSnapshot.Crew.Member(
        id: "user-jun",
        nickname: "준",
        state: "toilet",
        zoneID: "zone_toilet",
        updatedAt: now.addingTimeInterval(-8 * 60 - 5)
      ),
      FestivalLiveBoardSnapshot.Crew.Member(
        id: "user-hyunjin",
        nickname: "현진",
        state: "leaving",
        zoneID: "zone_gate",
        updatedAt: now.addingTimeInterval(-60 * 60 - 5)
      )
    ]
    let isCooldown = scenario == .cooldown
    let isGather = scenario == .gather
    let live = FestivalLiveBoardSnapshot.Crew(
      id: "crew_penta",
      name: "펜타 크루",
      members: members,
      ownerID: "user-minji",
      gatherRequest: isCooldown || isGather
        ? .init(
          id: "gth_penta",
          zoneID: "zone_slam",
          byUserID: "user-minji",
          at: now.addingTimeInterval(isGather ? -5 : -2 * 60 - 5)
        )
        : nil,
      gatherAvailableAt: isCooldown ? now.addingTimeInterval(7 * 60 + 40) : nil
    )
    var state = FestivalCrewFeature.State(
      crewID: "crew_penta",
      festival: festival,
      // Figma S07 F는 받은 크루원(로이)의 화면이다.
      sessionUserID: isGather ? "user-roy" : "user-minji",
      live: live
    )
    state.crew = FestivalCrew(
      id: "crew_penta",
      festivalID: "fst_penta",
      name: "펜타 크루",
      ownerID: "user-minji",
      members: [],
      inviteCode: "K7P2QX",
      inviteExpiresAt: now.addingTimeInterval(24 * 60 * 60),
      live: live
    )
    state.load = .loaded
    if scenario == .menu {
      state.destination = .menu(FestivalCrewMenuFeature.State(
        crewName: "펜타 크루",
        members: members.dropFirst().map {
          FestivalCrewMenuFeature.State.Member(
            id: $0.id,
            nickname: $0.nickname
          )
        }
      ))
    }
    return state
  }
}
