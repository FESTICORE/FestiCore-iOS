//
//  TimetableLockScreenGuideView.swift
//  Timetable
//
//  Created by FestiCore on 12/22/26.
//

import FestiCoreDesignKit
import SwiftUI

/// Figma S03 B-1 "공연 당일, 잠금화면에 떠요" 시트
public struct TimetableLockScreenGuideView: View {
  private let onConfirm: () -> Void
  private let onSettings: () -> Void

  public init(
    onConfirm: @escaping () -> Void,
    onSettings: @escaping () -> Void
  ) {
    self.onConfirm = onConfirm
    self.onSettings = onSettings
  }

  public var body: some View {
    VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.paddingP16
    ) {
      VStack(
        alignment: .leading,
        spacing: FestiCoreSpacing.paddingP8
      ) {
        Text("공연 당일, 잠금화면에 떠요")
          .festiCoreFont(.baseTitle3Bold)
          .festiCoreLineBox(.baseTitle3Bold)
          .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
          .accessibilityAddTraits(.isHeader)
        Text("내 일정에 넣은 공연은 페스티벌 당일 잠금화면에 지금 무대와 남은 시간으로 보여요. 앱을 열지 않아도 확인할 수 있어요.")
          .festiCoreFont(.baseBodyRegular)
          .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
      }
      preview
      HStack(
        alignment: .top,
        spacing: FestiCoreSpacing.marginM6
      ) {
        Image(asset: .circleInfo16)
          .resizable()
          .frame(
            width: 16,
            height: 16
          )
          .accessibilityHidden(true)
        Text("처음 뜰 때 iOS가 \"실시간 현황을 허용하시겠습니까?\"라고 물어요. 허용을 누르면 공연이 끝날 때까지 계속 볼 수 있어요.")
          .festiCoreFont(.baseFootnoteRegular)
      }
      .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
      VStack(spacing: FestiCoreSpacing.paddingP8) {
        FCButton(
          "알겠어요",
          action: onConfirm
        )
        .style(.primary)
        .isFullWidth(true)
        FCButton(
          "잠금화면 설정 보기",
          action: onSettings
        )
        .style(.ghost)
        .isFullWidth(true)
      }
    }
    .padding(
      .horizontal,
      FestiCoreSpacing.paddingP16
    )
    .padding(
      .bottom,
      FestiCoreSpacing.paddingP16
    )
  }
}

private extension TimetableLockScreenGuideView {
  /// 잠금화면 라이브 활동 예시 그림(Figma Widget `Live Activity`). 실제 값이 아니라 안내용이다.
  var preview: some View {
    return VStack(spacing: .zero) {
      VStack(
        alignment: .leading,
        spacing: FestiCoreSpacing.paddingP4
      ) {
        Text("NOW PLAYING · 리벳 스테이지")
          .font(.pretendardFontFamily(
            family: .Bold,
            size: 9
          ))
        Text("새벽세시밴드")
          .font(FestiCoreDesignKitFontFamily.BagelFatOne.regular.swiftUIFont(size: 34))
        HStack(spacing: Metric.infoSpacing) {
          infoItem(
            .flag16,
            "호락호락 · 슬램"
          )
          infoItem(
            .users24,
            "크루 3명 슬램존 · 1명 밥"
          )
        }
      }
      .foregroundStyle(FestiCoreSemanticColor.staticInk.color)
      .frame(
        maxWidth: .infinity,
        alignment: .leading
      )
      .padding(
        .horizontal,
        FestiCoreSpacing.paddingP16
      )
      .padding(
        .top,
        Metric.bodyTopPadding
      )
      .frame(
        height: Metric.bodyHeight,
        alignment: .top
      )
      .overlay(alignment: .topTrailing) {
        sparkles
      }
      HStack {
        VStack(
          alignment: .leading,
          spacing: FestiCoreSpacing.marginM2
        ) {
          Text("다음 내 일정")
            .font(.pretendardFontFamily(
              family: .Medium,
              size: 10
            ))
            .foregroundStyle(FestiCoreSemanticColor.staticalphaWhite80.color)
          Text("NIGHT CORE · 리벳 21:22")
            .festiCoreFont(.baseFootnoteBold)
            .foregroundStyle(FestiCoreSemanticColor.staticWhite.color)
        }
        Spacer()
        Text("12분 후")
          .font(FestiCoreDesignKitFontFamily.BagelFatOne.regular.swiftUIFont(size: 24))
          .foregroundStyle(FestiCoreSemanticColor.accentPointLime.color)
      }
      .padding(
        .horizontal,
        FestiCoreSpacing.paddingP16
      )
      .frame(height: Metric.barHeight)
      .background(FestiCoreSemanticColor.staticInk.color)
    }
    .background(FestiCoreSemanticColor.accentPointLime.color)
    .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r24))
    .accessibilityHidden(true)
  }

  func infoItem(
    _ icon: ImageAsset,
    _ text: String
  ) -> some View {
    return HStack(spacing: FestiCoreSpacing.paddingP4) {
      Image(asset: icon)
        .resizable()
        .scaledToFit()
        .frame(
          width: Metric.infoIconSize,
          height: Metric.infoIconSize
        )
      Text(text)
        .font(.pretendardFontFamily(
          family: .Medium,
          size: 11
        ))
        .opacity(0.6)
    }
  }

  /// 위젯의 장식 별(24·10)
  var sparkles: some View {
    return ZStack(alignment: .topLeading) {
      GuideSparkle()
        .frame(
          width: 24,
          height: 24
        )
        .offset(x: 16)
      GuideSparkle()
        .frame(
          width: 10,
          height: 10
        )
        .offset(y: 28)
    }
    .foregroundStyle(FestiCoreSemanticColor.staticInk.color)
    .frame(
      width: 40,
      alignment: .leading
    )
    .padding(
      .top,
      FestiCoreSpacing.paddingP12
    )
    .padding(
      .trailing,
      FestiCoreSpacing.paddingP16
    )
  }

  enum Metric {
    static let bodyHeight: CGFloat = 108
    static let bodyTopPadding: CGFloat = 14
    static let barHeight: CGFloat = 48
    static let infoSpacing: CGFloat = 14
    static let infoIconSize: CGFloat = 13
  }
}

/// 위젯의 `WidgetSparkle`과 같은 4꼭짓점 별. 위젯 타깃 코드는 앱 모듈에서 쓸 수 없다.
private struct GuideSparkle: Shape {
  func path(in rect: CGRect) -> Path {
    let center = CGPoint(
      x: rect.midX,
      y: rect.midY
    )
    let outer = min(
      rect.width,
      rect.height
    ) / 2
    var path = Path()
    for index in 0..<8 {
      let radius = index.isMultiple(of: 2) ? outer : outer * 0.28
      let angle = -CGFloat.pi / 2 + CGFloat(index) * .pi / 4
      let point = CGPoint(
        x: center.x + cos(angle) * radius,
        y: center.y + sin(angle) * radius
      )
      if index == 0 {
        path.move(to: point)
      } else {
        path.addLine(to: point)
      }
    }
    path.closeSubpath()
    return path
  }
}

#Preview {
  TimetableLockScreenGuideView(
    onConfirm: {},
    onSettings: {}
  )
}
