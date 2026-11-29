import ComposableArchitecture
import FestivalDomainInterface
import Foundation
import SwiftUI
import UIKit
import XCTest
@testable import Profile

/// Figma S15-③ 준비 안내 · 준비물(Design 393 라이트·다크)을 고정 상태로 렌더한다. 시각 자료 생성용이다.
extension FestivalS01VisualCaptureTests {
  func testPrepChecklistCaptureMatchesOfflineReference() {
    let state = prepChecklistCaptureState
    let rows = state.detail.checklistRows
    XCTAssertEqual(
      rows.map(\.label),
      [
        "티켓", "신분증", "보조배터리", "우비", "양산", "모자", "선글라스", "현금 및 카드",
        "선크림", "물", "물티슈", "휴지", "돗자리", "등받이 의자", "슬로건", "슬링백 또는 가방",
      ]
    )
    XCTAssertEqual(
      rows.count,
      16
    )
    XCTAssertEqual(
      state.detail.checkedCount,
      3
    )
    XCTAssertEqual(
      rows.filter(\.isChecked).map(\.id),
      ["ticket", "id", "battery"]
    )
    XCTAssertEqual(
      rows.filter(\.isRequired).map(\.id),
      ["ticket", "id"]
    )
    XCTAssertEqual(
      state.detail.detail?.rules,
      ["유리병", "캔 음료", "셀카봉", "접이식 의자", "렌즈 교환식 카메라"]
    )
    XCTAssertEqual(
      state.detail.title,
      "원더리벳 2026"
    )
    XCTAssertEqual(
      prepChecklistCaptureSize,
      CGSize(
        width: 393,
        height: 1280
      )
    )
  }

  func testPrepChecklistLineBoxesMatchOfflineReference() async throws {
    for scheme in [ColorScheme.light, .dark] {
      let state = prepChecklistCaptureState
      let store = Store(initialState: state) {
        EmptyReducer<PrepChecklistFeature.State, PrepChecklistFeature.Action>()
      }
      let name = "S15-3-linebox-regression-\(scheme == .light ? "light" : "dark")"
      let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("FestiCore-S01-Visual/\(name).png")
      if FileManager.default.fileExists(atPath: url.path) {
        try FileManager.default.removeItem(at: url)
      }
      try await capture(
        PrepChecklistView(store: store),
        name: name,
        size: prepChecklistCaptureSize,
        colorScheme: scheme
      )
      let image = try XCTUnwrap(UIImage(contentsOfFile: url.path)?.cgImage)
      XCTAssertEqual(
        image.width,
        393
      )
      XCTAssertEqual(
        image.height,
        1280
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
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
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
      // x28 avoids the rules icon/text. Threshold locates fill, with one-pixel raster tolerance.
      let orangeRows = (240..<330).filter { y in
        let offset = (y * image.width + 28) * 4
        let red = Int(pixels[offset])
        return red > Int(pixels[offset + 2]) + 8 && red > Int(pixels[offset + 1]) + 4
      }
      let firstOrange = try XCTUnwrap(orangeRows.first)
      let lastOrange = try XCTUnwrap(orangeRows.last)
      XCTAssertEqual(
        Double(firstOrange),
        249,
        accuracy: 1,
        "Rules top: \(name)"
      )
      XCTAssertEqual(
        Double(lastOrange - firstOrange + 1),
        66,
        accuracy: 1,
        "Rules height: \(name)"
      )
      let backgroundOffset = (235 * image.width + 196) * 4
      let borderRows = (lastOrange + 4...lastOrange + 16).map { y in
        let offset = (y * image.width + 196) * 4
        let difference = (0..<3).reduce(0) { total, channel in
          return total + abs(Int(pixels[offset + channel]) - Int(pixels[backgroundOffset + channel]))
        }
        return (
          y: y,
          difference: difference
        )
      }
      let border = try XCTUnwrap(borderRows.max { $0.difference < $1.difference })
      XCTAssertGreaterThan(
        border.difference,
        12,
        "Checklist border must be measurable: \(name)"
      )
      XCTAssertEqual(
        Double(border.y),
        323,
        accuracy: 1,
        "Checklist top: \(name)"
      )
      print("S15_LINEBOX_GEOMETRY \(name) rulesTop=\(firstOrange) rulesHeight=\(lastOrange - firstOrange + 1) checklistTop=\(border.y)")
    }
  }

  func testCapturePrepChecklist() async throws {
    for scheme in [ColorScheme.light, .dark] {
      let state = prepChecklistCaptureState
      let store = Store(initialState: state) {
        EmptyReducer<PrepChecklistFeature.State, PrepChecklistFeature.Action>()
      }
      try await capture(
        PrepChecklistView(store: store),
        name: "S15-3-prep-checklist-\(scheme == .light ? "light" : "dark")",
        size: prepChecklistCaptureSize,
        colorScheme: scheme
      )
    }
  }
}

private extension FestivalS01VisualCaptureTests {
  var prepChecklistCaptureState: PrepChecklistFeature.State {
    var state = PrepChecklistFeature.State(
      festivalID: "festival",
      title: "원더리벳 2026"
    )
    state.detail.load = .loaded
    state.detail.detail = prepChecklistDetailFixture
    state.detail.checklist = FestivalChecklist(checkedIDs: [
      "ticket",
      "id",
      "battery",
    ])
    return state
  }

  /// Local .fig frames 123:6586 / 156:1704; isolated from shared pack capture data.
  var prepChecklistDetailFixture: FestivalPackDetail {
    return FestivalPackDetail(
      pack: FestivalReceivedPack(
        id: "festival",
        name: "원더리벳 2026",
        packVersion: 3
      ),
      checklist: [
        .init(
          id: "ticket",
          label: "티켓",
          required: true
        ),
        .init(
          id: "id",
          label: "신분증",
          required: true
        ),
        .init(
          id: "battery",
          label: "보조배터리"
        ),
        .init(
          id: "raincoat",
          label: "우비"
        ),
        .init(
          id: "parasol",
          label: "양산"
        ),
        .init(
          id: "hat",
          label: "모자"
        ),
        .init(
          id: "sunglasses",
          label: "선글라스"
        ),
        .init(
          id: "cash-card",
          label: "현금 및 카드"
        ),
        .init(
          id: "sunscreen",
          label: "선크림"
        ),
        .init(
          id: "water",
          label: "물"
        ),
        .init(
          id: "wet-wipes",
          label: "물티슈"
        ),
        .init(
          id: "tissue",
          label: "휴지"
        ),
        .init(
          id: "mat",
          label: "돗자리"
        ),
        .init(
          id: "chair",
          label: "등받이 의자"
        ),
        .init(
          id: "slogan",
          label: "슬로건"
        ),
        .init(
          id: "bag",
          label: "슬링백 또는 가방"
        ),
      ],
      rules: ["유리병", "캔 음료", "셀카봉", "접이식 의자", "렌즈 교환식 카메라"]
    )
  }

  var prepChecklistCaptureSize: CGSize {
    return CGSize(
      width: 393,
      height: 1280
    )
  }
}
