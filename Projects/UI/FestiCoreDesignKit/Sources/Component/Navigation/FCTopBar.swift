//
//  FCTopBar.swift
//  FestiCoreDesignKit
//
//  Created by FestiCore on 10/29/26.
//

import SwiftUI

/// 화면 맨 위 바. 큰 제목은 화면 배경색, 그 외 스타일은 글래스 배경을 쓴다.
public struct FCTopBar: View {
  public enum Style {
    /// 홈
    case logo
    /// 하위 화면
    case back
    /// 탭 첫 화면
    case large
    /// 검색
    case search(text: Binding<String>)
    /// 기수용 홈
    case logoBearer
    /// 사진 위로 스크롤했을 때(흰 글자)
    case backOnImage
  }

  struct TrailingAction {
    let icon: ImageAsset
    let accessibilityLabel: String
    let action: () -> Void
  }

  /// 오른쪽 공유 버튼이 시스템 공유 시트로 보낼 링크
  struct ShareItem {
    let url: URL
    let title: String
  }

  private var style: Style
  private var title: String
  private var customBackgroundColor: FestiCoreSemanticColor?
  private(set) var backAction: (() -> Void)?
  private(set) var trailing: TrailingAction?
  private(set) var share: ShareItem?
  private(set) var showsBadge = false
  private(set) var isTrailingPressed = false
  private(set) var badgeCount: Int?
  private(set) var bearerTitle = "기수"
  private(set) var bearerAction: (() -> Void)?
  private(set) var cancelAction: (() -> Void)?
  private(set) var searchPlaceholder = ""

  public init(
    _ style: Style,
    title: String = ""
  ) {
    self.style = style
    self.title = title
  }

  public var body: some View {
    content
      .frame(height: height)
      .frame(maxWidth: .infinity)
      .background { background.ignoresSafeArea(edges: .top) }
  }

}

extension FCTopBar {
  @ViewBuilder
  private var content: some View {
    switch style {
    case .logo:
      HStack(spacing: .zero) {
        logo
        Spacer(minLength: .zero)
        trailingButton
      }
      .padding(
        .leading,
        FestiCoreSpacing.paddingP20
      )
      .padding(
        .trailing,
        FestiCoreSpacing.paddingP8
      )

    case .back, .backOnImage:
      HStack(spacing: FestiCoreSpacing.paddingP16) {
        backButton
        Text(title)
          // Figma Top Bar back 제목: Base/Headline/Bold
          .festiCoreFont(.baseHeadlineBold)
          .foregroundStyle(foregroundColor.color)
          .lineLimit(1)
          .frame(maxWidth: .infinity)
          .accessibilityAddTraits(.isHeader)
        trailingButton
      }
      .padding(
        .horizontal,
        FestiCoreSpacing.paddingP8
      )

    case .large:
      HStack(spacing: FestiCoreSpacing.paddingP16) {
        Text(title)
          .festiCoreFont(.baseTitle1Bold)
          .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
          .lineLimit(1)
          .frame(
            maxWidth: .infinity,
            alignment: .leading
          )
          .accessibilityAddTraits(.isHeader)
        trailingButton
      }
      .padding(
        .leading,
        FestiCoreSpacing.paddingP20
      )
      .padding(
        .trailing,
        FestiCoreSpacing.paddingP8
      )

    case let .search(text):
      HStack(spacing: FestiCoreSpacing.paddingP12) {
        SearchField(
          text: text,
          placeholder: searchPlaceholder
        )
        if let cancelAction {
          Button(action: cancelAction) {
            Text("취소")
              .festiCoreFont(.baseCalloutMedium)
              .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
          }
          .buttonStyle(.plain)
        }
      }
      .padding(
        .horizontal,
        FestiCoreSpacing.paddingP16
      )

    case .logoBearer:
      HStack(spacing: .zero) {
        logo
        Spacer(minLength: .zero)
        HStack(spacing: FestiCoreSpacing.paddingP4) {
          bearerButton
          trailingButton
        }
      }
      .padding(
        .leading,
        FestiCoreSpacing.paddingP20
      )
      .padding(
        .trailing,
        FestiCoreSpacing.paddingP8
      )
    }
  }

  private var logo: some View {
    Image(asset: .logo)
      .resizable()
      .scaledToFit()
      .frame(
        width: Metric.logoWidth,
        height: Metric.logoHeight
      )
      .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
      .accessibilityLabel("FESTICORE")
  }

  @ViewBuilder
  private var backButton: some View {
    if let backAction {
      IconButton(
        icon: .chevronLeft,
        iconSize: Metric.backIconSize,
        color: iconColor,
        action: backAction
      )
        .accessibilityLabel("뒤로")
    } else if keepsTitleCentered {
      Color.clear.frame(
        width: Metric.touchSize,
        height: Metric.touchSize
      )
    }
  }

  @ViewBuilder
  private var trailingButton: some View {
    if showsTrailing, let share {
      shareButton(share)
    } else if showsTrailing, let trailing {
      IconButton(
        icon: trailing.icon,
        iconSize: Metric.iconSize,
        color: iconColor,
        action: trailing.action
      )
        .background {
          if isTrailingPressed {
            Circle()
              .fill(FestiCoreSemanticColor.fillNormal.color)
              .frame(
                width: Metric.pressedSize,
                height: Metric.pressedSize
              )
          }
        }
        .overlay(alignment: .topTrailing) {
          if let badgeCount, badgeCount > 0 {
            Text(badgeCount > 99 ? "99+" : "\(badgeCount)")
              .festiCoreFont(.baseCaption2Bold)
              .foregroundStyle(FestiCoreSemanticColor.staticWhite.color)
              .padding(
                .horizontal,
                3
              )
              .frame(
                minWidth: 16,
                minHeight: 16
              )
              .background(
                FestiCoreSemanticColor.statusNegative.color,
                in: Capsule()
              )
              .offset(
                x: -4,
                y: 4
              )
              .accessibilityHidden(true)
          } else if badgeCount == nil, showsBadge {
            Circle()
              .fill(FestiCoreSemanticColor.statusNegative.color)
              .frame(
                width: Metric.badgeSize,
                height: Metric.badgeSize
              )
              .offset(
                x: -Metric.badgeInset,
                y: Metric.badgeInset
              )
              .accessibilityHidden(true)
          }
        }
        .accessibilityLabel(trailing.accessibilityLabel)
        .accessibilityValue(badgeCount.map { $0 > 0 ? "읽지 않은 알림 \($0)개" : "" } ?? (showsBadge ? "새 소식 있음" : ""))
    } else if keepsTitleCentered {
      Color.clear.frame(
        width: Metric.touchSize,
        height: Metric.touchSize
      )
    }
  }

  @ViewBuilder
  private var bearerButton: some View {
    if let bearerAction {
      Button(action: bearerAction) {
        HStack(spacing: FestiCoreSpacing.paddingP4) {
          Image(asset: .flag16)
            .resizable()
            .frame(
              width: Metric.smallIconSize,
              height: Metric.smallIconSize
            )
          Text(bearerTitle)
            .festiCoreFont(.baseFootnoteBold)
        }
        .foregroundStyle(FestiCoreSemanticColor.accentForegroundPurple.color)
        .padding(
          .horizontal,
          FestiCoreSpacing.paddingP12
        )
        .frame(height: Metric.bearerHeight)
        .background(
          FestiCoreSemanticColor.accentBackgroundPurple.color,
          in: Capsule()
        )
      }
      .buttonStyle(.plain)
    }
  }

  @ViewBuilder
  private var background: some View {
    if let customBackgroundColor {
      customBackgroundColor.color
    } else {
      switch style {
      case .backOnImage:
        Rectangle()
          .fill(.ultraThinMaterial)
          .environment(
            \.colorScheme,
            .dark
          )
          .overlay(FestiCoreSemanticColor.staticalphaBlack20.color)
      case .large, .search:
        FestiCoreSemanticColor.backgroundNormal.color
      default:
        Rectangle()
          .fill(.ultraThinMaterial)
          .overlay(FestiCoreSemanticColor.materialGlass.color)
      }
    }
  }

  /// back 계열은 제목을 가운데에 두려고 빈 버튼 자리도 유지한다.
  private var keepsTitleCentered: Bool {
    switch style {
    case .back, .backOnImage: return true
    default: return false
    }
  }

  private var foregroundColor: FestiCoreSemanticColor {
    if case .backOnImage = style { return .staticWhite }
    return .labelNormal
  }

  /// 뒤로·오른쪽 아이콘 색. Figma Top Bar 아이콘은 제목보다 한 단계 옅다(S01·S04·S05 실측 #c9c9cf).
  private var iconColor: FestiCoreSemanticColor {
    if case .backOnImage = style { return .staticWhite }
    return .labelNeutral
  }

  /// 오른쪽 공유 버튼. 누르면 시스템 공유 시트를 연다.
  private func shareButton(_ share: ShareItem) -> some View {
    return ShareLink(
      item: share.url,
      preview: SharePreview(share.title)
    ) {
      Image(asset: .shareNodes)
        .resizable()
        .frame(
          width: Metric.iconSize,
          height: Metric.iconSize
        )
        .foregroundStyle(iconColor.color)
        .frame(
          width: Metric.touchSize,
          height: Metric.touchSize
        )
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("공유")
  }

  var height: CGFloat {
    switch style {
    case .large, .search: return Metric.largeHeight
    default: return Metric.height
    }
  }

  var defaultTrailingIcon: (asset: ImageAsset, label: String) {
    switch style {
    case .logo, .logoBearer: return (
      .bell,
      "알림"
    )
    default: return (
      .magnifyingGlass,
      "검색"
    )
    }
  }

  /// trailing 버튼은 action이나 공유 링크를 지정한 경우에만 보이고, search 스타일에는 없다.
  var showsTrailing: Bool {
    if case .search = style { return false }
    return trailing != nil || share != nil
  }
}

// MARK: - 체이닝 설정
//
// 값 타입 사본을 돌려주므로 호출 순서에 영향받지 않는다.
public extension FCTopBar {
  /// 지정한 화면에서만 상단바 배경을 바꾸며 기본 Material 표현은 유지한다.
  func backgroundColor(_ color: FestiCoreSemanticColor) -> Self {
    var copy = self
    copy.customBackgroundColor = color
    return copy
  }

  /// 뒤로 버튼 action을 지정한 사본을 돌려준다. 지정하지 않으면 뒤로 버튼을 그리지 않는다.
  func onBack(_ action: @escaping () -> Void) -> Self {
    var copy = self
    copy.backAction = action
    return copy
  }

  /// 스타일 기본 아이콘(logo 계열은 알림, back 계열은 검색)으로 trailing 버튼을 지정한 사본을 돌려준다.
  func trailingAction(_ action: @escaping () -> Void) -> Self {
    let icon = defaultTrailingIcon
    return trailingAction(
      icon: icon.asset,
      accessibilityLabel: icon.label,
      action: action
    )
  }

  /// trailing 버튼의 아이콘과 action을 지정한 사본을 돌려준다.
  func trailingAction(
    icon: ImageAsset,
    accessibilityLabel: String,
    action: @escaping () -> Void
  ) -> Self {
    var copy = self
    copy.trailing = TrailingAction(
      icon: icon,
      accessibilityLabel: accessibilityLabel,
      action: action
    )
    return copy
  }

  /// trailing 버튼이 연 메뉴가 떠 있는 동안 아이콘 뒤에 눌림 원을 그린 사본을 돌려준다.
  func trailingPressed(_ isPressed: Bool) -> Self {
    var copy = self
    copy.isTrailingPressed = isPressed
    return copy
  }

  /// trailing 자리에 공유 버튼을 둔 사본을 돌려준다. `trailingAction`보다 우선한다.
  func shareLink(
    _ url: URL,
    title: String
  ) -> Self {
    var copy = self
    copy.share = ShareItem(
      url: url,
      title: title
    )
    return copy
  }

  /// trailing 아이콘 우상단 점(Figma `Show Badge`)을 켠 사본을 돌려준다.
  func showsBadge(_ isShown: Bool) -> Self {
    var copy = self
    copy.showsBadge = isShown
    return copy
  }

  /// 미읽음 개수를 표시한다. 0 이하는 숨기며 nil이면 기존 점 배지를 사용한다.
  func badgeCount(_ count: Int?) -> Self {
    var copy = self
    copy.badgeCount = count.map { max(
      0,
      $0
    ) }
    return copy
  }

  /// logoBearer 스타일의 기수 버튼을 지정한 사본을 돌려준다.
  func onBearer(
    title: String = "기수",
    _ action: @escaping () -> Void
  ) -> Self {
    var copy = self
    copy.bearerTitle = title
    copy.bearerAction = action
    return copy
  }

  /// search 스타일의 취소 버튼을 지정한 사본을 돌려준다.
  func onCancel(_ action: @escaping () -> Void) -> Self {
    var copy = self
    copy.cancelAction = action
    return copy
  }

  /// `searchPlaceholder` 를 바꾼 사본을 돌려준다.
  func searchPlaceholder(_ placeholder: String) -> Self {
    var copy = self
    copy.searchPlaceholder = placeholder
    return copy
  }
}

private extension FCTopBar {
  enum Metric {
    static let height: CGFloat = 52
    static let largeHeight: CGFloat = 60
    static let touchSize: CGFloat = 44
    static let pressedSize: CGFloat = 36
    static let iconSize: CGFloat = 24
    static let backIconSize: CGFloat = 20
    static let smallIconSize: CGFloat = 16
    static let logoWidth: CGFloat = 108
    static let logoHeight: CGFloat = 24
    static let bearerHeight: CGFloat = 32
    static let searchHeight: CGFloat = 40
    static let badgeSize: CGFloat = 6
    static let badgeInset: CGFloat = 10
  }

  struct IconButton: View {
    let icon: ImageAsset
    let iconSize: CGFloat
    let color: FestiCoreSemanticColor
    let action: () -> Void

    var body: some View {
      Button(action: action) {
        Image(asset: icon)
          .resizable()
          .frame(
            width: iconSize,
            height: iconSize
          )
          .foregroundStyle(color.color)
          .frame(
            width: Metric.touchSize,
            height: Metric.touchSize
          )
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
    }
  }

  struct SearchField: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
      HStack(spacing: FestiCoreSpacing.paddingP8) {
        Image(asset: .magnifyingGlass16)
          .resizable()
          .frame(
            width: Metric.smallIconSize,
            height: Metric.smallIconSize
          )
          .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
          .accessibilityHidden(true)
        TextField(
          placeholder,
          text: $text
        )
          .festiCoreFont(.baseCalloutRegular)
          .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
          .submitLabel(.search)
        if !text.isEmpty {
          Button {
            text = ""
          } label: {
            Image(asset: .circleXmark)
              .resizable()
              .frame(
                width: Metric.smallIconSize,
                height: Metric.smallIconSize
              )
              .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
          }
          .buttonStyle(.plain)
          .accessibilityLabel("검색어 지우기")
        }
      }
      .padding(
        .horizontal,
        FestiCoreSpacing.paddingP12
      )
      .frame(height: Metric.searchHeight)
      .background(
        FestiCoreSemanticColor.fillNormal.color,
        in: RoundedRectangle(cornerRadius: FestiCoreRadius.r12)
      )
    }
  }
}

#Preview {
  @Previewable
  @State var searchText = ""

  VStack(spacing: FestiCoreSpacing.paddingP16) {
    FCTopBar(.logo)
      .showsBadge(true)
    FCTopBar(.logoBearer)
      .onBearer {}
    FCTopBar(
      .back,
      title: "라인업"
    )
      .onBack {}
    FCTopBar(
      .large,
      title: "타임테이블"
    )
    FCTopBar(.search(text: $searchText))
      .searchPlaceholder("아티스트 검색")
      .onCancel {}
    FCTopBar(
      .backOnImage,
      title: "아티스트"
    )
      .onBack {}
      .background(FestiCoreSemanticColor.accentPointOrange.color)
  }
  .background(FestiCoreSemanticColor.backgroundNormal.color)
}
