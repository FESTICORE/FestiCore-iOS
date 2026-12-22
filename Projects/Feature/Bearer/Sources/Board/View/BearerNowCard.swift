//
//  BearerNowCard.swift
//  Bearer
//
//  Created by FestiCore on 12/22/26.
//

import FestiCoreDesignKit
import SwiftUI

/// Figma S09 "Bearer Now Card". 위치 올리기(circle) · 시작 전(ready) · 오늘 종료(ended)
struct BearerNowCard: View {
  enum Style {
    case circle
    case ready
    case ended
  }

  let style: Style
  let label: String
  let title: String
  let detail: String
  let hint: String
  var isActionEnabled = true
  private var isAnimated = false
  let action: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  init(
    style: Style,
    label: String,
    title: String,
    detail: String,
    hint: String,
    action: @escaping () -> Void
  ) {
    self.style = style
    self.label = label
    self.title = title
    self.detail = detail
    self.hint = hint
    self.action = action
  }

  var body: some View {
    VStack(spacing: FestiCoreSpacing.marginM12) {
      head
      switch style {
      case .circle:
        postButton
      case .ready:
        emblem
        FCButton(
          "깃발 올리기",
          action: action
        )
        .style(.accent)
        .size(.medium)
      case .ended:
        emblem
        FCButton(
          "다시 시작하기",
          action: action
        )
        .style(.inverse)
        .size(.medium)
        .isEnabled(isActionEnabled)
      }
      Text(hint)
        .festiCoreFont(.baseFootnoteRegular)
        .festiCoreLineBox(.baseFootnoteRegular)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
    }
    .multilineTextAlignment(.center)
    .padding(FestiCoreSpacing.paddingP20)
    .frame(maxWidth: .infinity)
    .background(
      FestiCoreSemanticColor.backgroundElevated.color,
      in: RoundedRectangle(cornerRadius: FestiCoreRadius.r20)
    )
  }

  func isActionEnabled(_ isEnabled: Bool) -> Self {
    var copy = self
    copy.isActionEnabled = isEnabled
    return copy
  }

  /// 파장은 활동 중에만 움직인다. 쉬는 중에는 같은 그림이 멈춰 있다.
  func isAnimated(_ isAnimated: Bool) -> Self {
    var copy = self
    copy.isAnimated = isAnimated
    return copy
  }
}

private extension BearerNowCard {
  var head: some View {
    return VStack(spacing: FestiCoreSpacing.marginM4) {
      Text(label)
        .festiCoreFont(.baseFootnoteMedium)
        .festiCoreLineBox(.baseFootnoteMedium)
        .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
      Text(title)
        .festiCoreFont(.baseTitle2Bold)
        .festiCoreLineBox(.baseTitle2Bold)
        .foregroundStyle(FestiCoreSemanticColor.labelStrong.color)
      Text(detail)
        .festiCoreFont(.baseFootnoteRegular)
        .festiCoreLineBox(.baseFootnoteRegular)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
    }
    .accessibilityElement(children: .combine)
  }

  var postButton: some View {
    return Button(action: action) {
      VStack(spacing: FestiCoreSpacing.marginM12) {
        ZStack {
          // 파장. '동작 줄이기'가 켜져 있으면 움직이지 않는다.
          if isAnimated, !reduceMotion {
            BearerRipple(
              color: lime.opacity(0.12),
              startScale: Metric.core / Metric.outer
            )
          } else {
            Circle().fill(lime.opacity(0.12))
          }
          ring(
            Metric.outer,
            opacity: 0.08
          )
          ring(
            Metric.middle,
            opacity: 0.14
          )
          ring(
            Metric.inner,
            opacity: 0.24
          )
          core(
            icon: lime,
            background: FestiCoreSemanticColor.backgroundElevated.color
          )
          .overlay {
            Circle().stroke(
              lime.opacity(0.6),
              lineWidth: Metric.border
            )
          }
        }
        .frame(
          width: Metric.outer,
          height: Metric.outer
        )
        .accessibilityHidden(true)
        Text("위치 올리기")
          .festiCoreFont(.baseSubheadlineBold)
          .festiCoreLineBox(.baseSubheadlineBold)
          .foregroundStyle(FestiCoreSemanticColor.labelStrong.color)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  // Figma ready: 라임 점선 링 1개. ended: 회색 실선 링 1개
  var emblem: some View {
    let isReady = style == .ready
    return ZStack {
      Circle()
        .stroke(
          isReady ? lime : FestiCoreSemanticColor.lineNormal.color,
          style: StrokeStyle(
            lineWidth: Metric.border,
            dash: isReady ? Metric.dash : []
          )
        )
        .frame(
          width: Metric.emblemRing,
          height: Metric.emblemRing
        )
      core(
        icon: isReady ? lime : FestiCoreSemanticColor.labelAssistive.color,
        background: isReady ? .clear : FestiCoreSemanticColor.fillNormal.color
      )
    }
    .frame(
      width: Metric.outer,
      height: Metric.outer
    )
    .accessibilityHidden(true)
  }

  func ring(
    _ side: CGFloat,
    opacity: Double
  ) -> some View {
    return Circle()
      .fill(lime.opacity(opacity))
      .frame(
        width: side,
        height: side
      )
  }

  func core(
    icon: Color,
    background: Color
  ) -> some View {
    return Image(asset: .flag)
      .resizable()
      .frame(
        width: Metric.icon,
        height: Metric.icon
      )
      .foregroundStyle(icon)
      .frame(
        width: Metric.core,
        height: Metric.core
      )
      .background(
        background,
        in: Circle()
      )
  }

  var lime: Color {
    return FestiCoreSemanticColor.accentPointLime.color
  }

  enum Metric {
    static let outer: CGFloat = 232
    static let middle: CGFloat = 192
    static let emblemRing: CGFloat = 168
    static let inner: CGFloat = 152
    static let core: CGFloat = 112
    static let icon: CGFloat = 36
    static let border: CGFloat = 1.5
    static let dash: [CGFloat] = [6, 6]
  }
}

/// 안에서 밖으로 퍼지는 파장. 화면에 나타날 때마다 처음부터 움직인다.
private struct BearerRipple: View {
  let color: Color
  let startScale: CGFloat

  @State private var isExpanded = false

  var body: some View {
    Circle()
      .fill(color)
      .scaleEffect(isExpanded ? 1 : startScale)
      .opacity(isExpanded ? 0 : 1)
      .onAppear {
        withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) { isExpanded = true }
      }
      .onDisappear { isExpanded = false }
  }
}
