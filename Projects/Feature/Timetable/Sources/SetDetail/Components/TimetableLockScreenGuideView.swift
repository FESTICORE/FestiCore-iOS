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
  /// 잠금화면 라이브 활동 예시 그림. 실제 값이 아니라 안내용이다.
  var preview: some View {
    return VStack(spacing: .zero) {
      VStack(
        alignment: .leading,
        spacing: FestiCoreSpacing.paddingP4
      ) {
        Text("NOW PLAYING · 리벳 스테이지")
          .festiCoreFont(.baseCaption2Bold)
        Text("새벽세시밴드")
          .festiCoreFont(.baseTitle1Bold)
        Text("호락호락 · 슬램   크루 3명 슬램존 · 1명 밥")
          .festiCoreFont(.baseCaption2Bold)
          .opacity(0.6)
      }
      .foregroundStyle(FestiCoreSemanticColor.staticInk.color)
      .frame(
        maxWidth: .infinity,
        alignment: .leading
      )
      .padding(FestiCoreSpacing.paddingP16)
      HStack {
        VStack(
          alignment: .leading,
          spacing: FestiCoreSpacing.marginM2
        ) {
          Text("다음 내 일정")
            .festiCoreFont(.baseCaption2Bold)
            .foregroundStyle(FestiCoreSemanticColor.staticalphaWhite80.color)
          Text("NIGHT CORE · 리벳 21:22")
            .festiCoreFont(.baseFootnoteBold)
            .foregroundStyle(FestiCoreSemanticColor.staticWhite.color)
        }
        Spacer()
        Text("12분 후")
          .festiCoreFont(.baseTitle2Bold)
          .foregroundStyle(FestiCoreSemanticColor.accentPointLime.color)
      }
      .padding(
        .horizontal,
        FestiCoreSpacing.paddingP16
      )
      .frame(height: 48)
      .background(FestiCoreSemanticColor.staticInk.color)
    }
    .background(FestiCoreSemanticColor.accentPointLime.color)
    .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r24))
    .accessibilityHidden(true)
  }
}

#Preview {
  TimetableLockScreenGuideView(
    onConfirm: {},
    onSettings: {}
  )
}
