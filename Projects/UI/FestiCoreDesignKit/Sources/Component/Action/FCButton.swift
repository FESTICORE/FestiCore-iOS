//
//  FCButton.swift
//  FestiCoreDesignKit
//
//  Created by FestiCore on 10/30/26.
//

import SwiftUI

/// 기본 버튼. primary는 화면의 핵심 행동 1개, inverse는 카드 안·반복 버튼, secondary·ghost는 보조, accent는 브랜드 포인트에 쓴다.
public struct FCButton: View {
  public enum Style: Sendable {
    case primary
    case secondary
    case ghost
    case accent
    case inverse
    /// 흰 카드 위의 검정 채움 버튼.
    case ink
    /// 흰 카드 위의 검정 테두리 버튼.
    case inkOutline
    case destructive
  }

  public enum Size: Sendable {
    /// 높이 52
    case large
    /// 높이 40
    case medium
  }

  private var title: String
  private var action: () -> Void
  private(set) var style: Style = .primary
  private(set) var size: Size = .large
  private(set) var isEnabled = true
  private(set) var isFullWidth = false

  public init(
    _ title: String,
    action: @escaping () -> Void
  ) {
    self.title = title
    self.action = action
  }

  public var body: some View {
    Button(action: action) {
      Text(title)
        .festiCoreFont(size == .large ? .baseCalloutBold : .baseSubheadlineBold)
        .foregroundStyle(foregroundColor.color)
        .lineLimit(1)
        .padding(.horizontal, size == .large ? FestiCoreSpacing.paddingP20 : FestiCoreSpacing.paddingP16)
        .frame(maxWidth: isFullWidth ? .infinity : nil)
        .frame(height: size == .large ? Metric.largeHeight : Metric.mediumHeight)
        .background(backgroundColor, in: shape)
        .overlay {
          if style == .secondary || style == .inkOutline {
            // Figma S01 E (Dark) Home Card: 흰 버튼 테두리도 Line/Strong이다.
            shape.stroke(
              FestiCoreSemanticColor.lineStrong.color,
              lineWidth: Metric.borderWidth
            )
          }
        }
        .contentShape(shape)
    }
    // .plain은 비활성 라벨을 한 번 더 흐리게 해서 30%보다 옅어진다(Figma S07 모여! 쿨다운).
    .buttonStyle(PressStyle())
    .disabled(!isEnabled)
    // Foundation state.disabled는 요소 전체에 30% opacity를 적용한다.
    .opacity(isEnabled ? 1 : FestiCoreState.disabledOpacity)
  }

}

private extension FCButton {
  var shape: RoundedRectangle {
    return RoundedRectangle(cornerRadius: size == .large ? FestiCoreRadius.r12 : FestiCoreRadius.r8)
  }

  private var backgroundColor: Color {
    switch style {
    case .primary: return FestiCoreSemanticColor.primaryNormal.color
    case .secondary: return FestiCoreSemanticColor.backgroundElevated.color
    case .ghost: return .clear
    case .accent: return FestiCoreSemanticColor.accentPointLime.color
    case .inverse: return FestiCoreSemanticColor.inverseBackground.color
    case .ink: return FestiCoreSemanticColor.staticInk.color
    case .inkOutline: return FestiCoreSemanticColor.staticWhite.color
    case .destructive: return FestiCoreSemanticColor.statusNegative.color
    }
  }

  private var foregroundColor: FestiCoreSemanticColor {
    switch style {
    case .primary: return .primaryOnPrimary
    case .secondary, .ghost: return .labelNormal
    case .accent: return .staticInk
    case .inverse: return .inverseLabel
    case .ink, .destructive: return .staticWhite
    case .inkOutline: return .staticInk
    }
  }
}

// MARK: - 체이닝 설정

public extension FCButton {
  /// 버튼 스타일을 바꾼 사본을 돌려준다.
  func style(_ style: Style) -> Self {
    var copy = self
    copy.style = style
    return copy
  }

  /// 버튼 크기를 바꾼 사본을 돌려준다.
  func size(_ size: Size) -> Self {
    var copy = self
    copy.size = size
    return copy
  }

  /// 활성 여부를 바꾼 사본을 돌려준다.
  func isEnabled(_ isEnabled: Bool) -> Self {
    var copy = self
    copy.isEnabled = isEnabled
    return copy
  }

  /// 가로를 꽉 채울지 바꾼 사본을 돌려준다.
  func isFullWidth(_ isFullWidth: Bool) -> Self {
    var copy = self
    copy.isFullWidth = isFullWidth
    return copy
  }
}

private extension FCButton {
  enum Metric {
    static let largeHeight: CGFloat = 52
    static let mediumHeight: CGFloat = 40
    static let borderWidth: CGFloat = 1
    static let pressedOpacity: Double = 0.7
  }

  /// 누르는 동안만 옅게 하고, 비활성 표현은 버튼의 30% opacity 하나만 쓴다.
  struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
      return configuration.label
        .opacity(configuration.isPressed ? Metric.pressedOpacity : 1)
    }
  }
}

#Preview {
  VStack(spacing: FestiCoreSpacing.paddingP12) {
    ForEach([FCButton.Style.primary, .secondary, .ghost, .accent, .inverse], id: \.self) { style in
      HStack(spacing: FestiCoreSpacing.paddingP12) {
        FCButton("버튼") {}
          .style(style)
        FCButton("버튼") {}
          .style(style)
          .size(.medium)
        FCButton("버튼") {}
          .style(style)
          .isEnabled(false)
      }
    }
  }
  .padding(FestiCoreSpacing.paddingP20)
  .background(FestiCoreSemanticColor.backgroundNormal.color)
}
