//
//  OnboardingFlowUITests.swift
//  FestiCoreUITests
//
//  Created by FestiCore on 11/21/26.
//

import XCTest

/// 첫 실행 온보딩에서 건너뛰기·페이지 점이 고정되고, 마친 뒤 알림 안내 없이 S14 A 첫 진입 화면이 이어지는지 본다.
@MainActor
final class OnboardingFlowUITests: XCTestCase {
  /// 이 실행에서 알림 권한 팝업을 거부했는지. 거부는 앱 설치에 남아 다음 테스트에도 이어진다.
  private static var hasDeniedNotifications = false

  override func setUp() {
    super.setUp()
    continueAfterFailure = false
  }

  func testPagingKeepsTopActionsAndMovesIndicator() throws {
    let app = launchOnboarding()
    let skip = app.buttons["onboarding.skip"]
    let indicator = app.descendants(matching: .any)["onboarding.pageIndicator"]
    XCTAssertTrue(indicator.waitForExistence(timeout: 5))
    let skipFrame = skip.frame
    let indicatorFrame = indicator.frame
    XCTAssertEqual(
      indicator.label,
      "1 / 4 페이지"
    )

    // 그림 영역을 충분히 가로질러 페이지를 넘긴다.
    for _ in 0..<3 {
      guard indicator.label == "1 / 4 페이지" else { break }
      let page = try visiblePage(in: app)
      let start = page.coordinate(withNormalizedOffset: CGVector(
        dx: 0.9,
        dy: 0.5
      ))
      let end = page.coordinate(withNormalizedOffset: CGVector(
        dx: 0.1,
        dy: 0.5
      ))
      start.press(
        forDuration: 0.05,
        thenDragTo: end,
        withVelocity: .fast,
        thenHoldForDuration: 0
      )
      if waitForLabel(
        indicator,
        "2 / 4 페이지"
      ) { break }
    }
    XCTAssertEqual(
      indicator.label,
      "2 / 4 페이지",
      "그림 영역을 스와이프한 뒤 두 번째 페이지 표시가 나타나야 한다."
    )

    // 이동 완료 후 새 페이지의 그림을 눌러도 넘어간다.
    try visiblePage(in: app).tap()
    let movedToThirdPage = waitForLabel(
      indicator,
      "3 / 4 페이지"
    )
    XCTAssertTrue(
      movedToThirdPage,
      "현재 그림을 누른 뒤 세 번째 페이지 표시가 나타나야 한다. 현재: \(indicator.label)"
    )

    // 넘긴 뒤에도 건너뛰기와 점은 같은 자리에 있다.
    XCTAssertEqual(
      skip.frame,
      skipFrame
    )
    XCTAssertEqual(
      indicator.frame,
      indicatorFrame
    )
  }

  func testSkipShowsLaunchLoginWithoutNotificationAlert() {
    let launched = launchOnboardingReportingDenial()
    let app = launched.app
    app.buttons["onboarding.skip"].tap()
    let launchLogin = app.buttons["launchLogin.skip"]
    guard launchLogin.waitForExistence(timeout: 10) else {
      // 로그인된 기기에서는 첫 진입 화면 없이 홈으로 간다.
      XCTAssertTrue(app.buttons["라이브"].waitForExistence(timeout: 10))
      return
    }
    // 첫 진입 화면이 덮는 동안 알림 꺼짐 안내가 그 위에 뜨지 않는다.
    XCTAssertFalse(app.buttons["나중에"].waitForExistence(timeout: 2))
    XCTAssertTrue(launchLogin.isHittable)

    // 첫 진입 화면을 닫으면 미뤄 둔 안내가 홈 위에 뜬다.
    launchLogin.tap()
    guard launched.deniedNotifications else { return }
    XCTAssertTrue(app.buttons["나중에"].waitForExistence(timeout: 10))
  }

  private func launchOnboarding() -> XCUIApplication {
    return launchOnboardingReportingDenial().app
  }

  /// 첫 실행 온보딩을 띄운다. 알림 권한 팝업이 뜨면 거부하고, 이 실행에서 거부한 적이 있는지 함께 돌려준다.
  private func launchOnboardingReportingDenial() -> (app: XCUIApplication, deniedNotifications: Bool) {
    let app = XCUIApplication()
    app.launchEnvironment["FESTICORE_ONBOARDING_UI_TEST"] = "1"
    app.launch()
    let deny = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["허용 안 함"]
    if deny.waitForExistence(timeout: 5) {
      deny.tap()
      Self.hasDeniedNotifications = true
    }
    XCTAssertTrue(app.buttons["onboarding.skip"].waitForExistence(timeout: 10))
    return (
      app: app,
      deniedNotifications: Self.hasDeniedNotifications
    )
  }

  private func visiblePage(in app: XCUIApplication) throws -> XCUIElement {
    let buttons = app.buttons.matching(identifier: "onboarding.next")
    let visiblePage = NSPredicate { _, _ in
      buttons.allElementsBoundByIndex.contains { $0.isHittable && app.frame.contains($0.frame) }
    }
    let ready = XCTNSPredicateExpectation(
      predicate: visiblePage,
      object: nil
    )
    XCTAssertEqual(
      XCTWaiter.wait(
        for: [ready],
        timeout: 5
      ),
      .completed,
      "앱 프레임 \(app.frame) 안에서 터치할 수 있는 온보딩 그림 프레임을 찾지 못했다."
    )
    return try XCTUnwrap(buttons.allElementsBoundByIndex.first {
      $0.isHittable && app.frame.contains($0.frame)
    })
  }

  private func waitForLabel(
    _ element: XCUIElement,
    _ label: String
  ) -> Bool {
    let predicate = NSPredicate(
      format: "label == %@",
      label
    )
    let expectation = XCTNSPredicateExpectation(
      predicate: predicate,
      object: element
    )
    return XCTWaiter.wait(
      for: [expectation],
      timeout: 5
    ) == .completed
  }
}
