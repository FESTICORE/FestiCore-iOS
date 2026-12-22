//
//  FestivalFlagDetailView.swift
//  Festival
//
//  Created by FestiCore on 11/7/26.
//

import BearerDomainInterface
import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreDesignKit
import FestiCoreSharedUI
import FestivalDomainInterface
import SwiftUI

/// Figma S05 깃발 상세. 공유·잠금화면 표시·신고하기를 포함한다.
@ViewAction(for: FestivalFlagDetailFeature.self)
public struct FestivalFlagDetailView: View {
  @Environment(\.fcNativeAds) private var nativeAds
  @Bindable public var store: StoreOf<FestivalFlagDetailFeature>
  /// 사진이 Top Bar 뒤를 채우는 동안 Top Bar를 사진 위 스타일로 바꾼다(Figma S05 A-스크롤).
  @State private var isTopBarOnImage = false
  @State private var topBarHeight: CGFloat = .zero
  @State private var heroHeight: CGFloat = .zero

  public init(store: StoreOf<FestivalFlagDetailFeature>) {
    self.store = store
  }

  public var body: some View {
    // Figma S05: 사진이 Top Bar 아래까지 스크롤되도록 Top Bar를 위쪽 안전 영역으로 띄운다.
    content()
      .frame(
        maxWidth: .infinity,
        maxHeight: .infinity
      )
      .safeAreaInset(
        edge: .top,
        spacing: .zero
      ) {
        VStack(spacing: .zero) {
          topBar
            .onGeometryChange(for: CGFloat.self) { proxy in
              return proxy.size.height
            } action: { height in
              topBarHeight = height
            }

          if let offlineText = store.offlineText {
            FCOfflineBadge(offlineText)
          }
        }
      }
      .background(FestiCoreSemanticColor.backgroundNormal.color)
      .overlay(alignment: .topTrailing) {
        overflowMenu
      }
      .overlay(alignment: .bottom) {
        toast()
      }
      .fcModal($store.scope(
        state: \.destination?.report,
        action: \.destination.report
      )) { reportStore in
        FestivalFlagReportView(store: reportStore)
      }
      .fcAlert(
        $store.scope(
          state: \.blockAlert,
          action: \.blockAlert
        ),
        textAlignment: .center
      )
      .fcAlert(
        $store.scope(
          state: \.inviteAlert,
          action: \.inviteAlert
        ),
        textAlignment: .center
      )
      .fcAlert(
        $store.scope(
          state: \.deleteAlert,
          action: \.deleteAlert
        ),
        textAlignment: .center
      )
      .fcAlert(
        $store.scope(
          state: \.reportCompletion,
          action: \.reportCompletion
        ),
        textAlignment: .center
      )
      .onAppear { send(.onAppear) }
      .onDisappear { send(.onDisappear) }
  }
}

private extension FestivalFlagDetailView {
  enum Metric {
    static let planListVerticalPadding = FestiCoreSpacing.paddingP4
    /// 지금 카드와 잠금화면 표시 카드 사이(시안 B 실측)
    static let nowSectionSpacing = FestiCoreSpacing.paddingP20
    static let overflowWidth: CGFloat = 220
    static let overflowRadius: CGFloat = 14
    static let overflowPadding: CGFloat = 6
    static let overflowRowHeight: CGFloat = 46
    static let overflowIcon: CGFloat = 20
    static let overflowBorder: CGFloat = 1
  }

  /// 뒤로 가기·깃발 이름·공유. 상세를 받기 전에는 공유를 감춘다.
  @ViewBuilder
  var topBar: some View {
    // 오프라인 안내가 Top Bar 아래를 가리면 사진 위 스타일을 쓰지 않는다.
    let bar = FCTopBar(
      isTopBarOnImage && store.detail != nil && store.offlineText == nil ? .backOnImage : .back,
      title: store.content == .failed(.blocked) ? "깃발" : store.detail?.name ?? ""
    )
    .onBack { AnalyticsScreen.flagDetail.trackAction(.back) { send(.backTapped) } }

    if store.isMine {
      // Figma S05 J: 공유는 ⋯ 메뉴 안으로 옮긴다.
      bar.trailingAction(
        icon: .ellipsis,
        accessibilityLabel: "내 깃발 메뉴"
      ) { send(.overflowTapped) }
      .trailingPressed(store.isOverflowPresented)
    } else if let detail = store.detail {
      bar.shareLink(
        store.shareURL,
        title: detail.name
      )
    } else {
      bar
    }
  }

  /// 불러오는 중·없는 깃발·일시 오류·상세 본문
  @ViewBuilder
  func content() -> some View {
    switch store.content {
    case .loading:
      FestivalFlagDetailSkeletonView()

    case .failed(.notFound):
      notFoundContent

    case .failed(.blocked):
      blockedContent

    case .failed(.unavailable):
      retryContent

    case let .loaded(detail):
      loadedContent(detail)
    }
  }

  /// 사진 히어로 아래에 지금 카드와 오늘 계획을 쌓는다.
  func loadedContent(_ detail: FestivalFlagDetail) -> some View {
    // 내 깃발에는 광고를 노출하지 않는다.
    let ad = store.isOffline || store.isMine ? nil : nativeAds[.flagDetail]
    return ScrollView {
      VStack(
        alignment: .leading,
        spacing: .zero
      ) {
        hero(detail)
          .onGeometryChange(for: CGFloat.self) { proxy in
            return proxy.size.height
          } action: { height in
            heroHeight = height
          }

        // Figma S05 Contents: 간격 20
        VStack(
          alignment: .leading,
          spacing: FestiCoreSpacing.paddingP20
        ) {
          if store.isMine, let card = store.mineCard {
            mineNowCard(card)
          } else {
            VStack(spacing: Metric.nowSectionSpacing) {
              nowCard()

              if !store.isMine {
                lockScreenRow()
              }
            }
          }

          planSection(detail)

          if store.isMine, !store.festivals.isEmpty {
            festivalSection
          }

          if let ad {
            ad
          }

          // Figma 신고 줄은 위 패딩 8을 갖는다. 이동 전용 시안이 없어 옮기기 줄도 신고 줄 스타일을 쓴다.
          VStack(spacing: FestiCoreSpacing.paddingP12) {
            if store.showsTransferMenu {
              transferButton
            }
            if store.showsInviteMenu {
              inviteButton
            }
            if !store.isMine {
              HStack(spacing: FestiCoreSpacing.paddingP16) {
                reportButton
                if store.showsBlockMenu {
                  blockButton
                }
              }
              .frame(maxWidth: .infinity)
            }
          }
          .padding(
            .top,
            ad == nil ? FestiCoreSpacing.paddingP8 : .zero
          )
        }
        .padding(
          .top,
          FestiCoreSpacing.paddingP20
        )
        // Figma 아래 여백 24 = 스크롤 공통 아래 여백 20 + 4
        .padding(
          .bottom,
          FestiCoreSpacing.paddingP4
        )
        .padding(
          .horizontal,
          FestiCoreSpacing.paddingP16
        )
      }
    }
    .fcScrollBottomInset()
    .onScrollGeometryChange(for: Bool.self) { geometry in
      // 쉬는 위치에서 내린 거리. 사진이 Top Bar 전체를 덮는 동안만 사진 위 스타일이다.
      let offset = geometry.contentOffset.y + geometry.contentInsets.top
      return topBarHeight > .zero && offset >= topBarHeight && offset <= heroHeight
    } action: { _, isOnImage in
      isTopBarOnImage = isOnImage
    }
  }

  /// 숨겨졌거나 공개하지 않는 깃발
  var notFoundContent: some View {
    return FCEmptyCard(
      title: "깃발을 찾을 수 없어요",
      message: "숨겨졌거나 더 이상 공개하지 않는 깃발이에요."
    )
    .padding(FestiCoreSpacing.paddingP16)
    .frame(
      maxHeight: .infinity,
      alignment: .top
    )
  }

  /// Figma S17 I: 차단한 깃발의 상세·공유는 가리고 설정으로 안내한다.
  var blockedContent: some View {
    return VStack(spacing: FestiCoreSpacing.paddingP8) {
      Text("차단한 기수의 깃발이에요")
        .festiCoreFont(.baseHeadlineBold)
        .festiCoreLineBox(.baseHeadlineBold)
        .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
      Text("차단 목록에서 차단을 풀면 볼 수 있어요")
        .festiCoreFont(.baseFootnoteRegular)
        .festiCoreLineBox(.baseFootnoteRegular)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
      FCButton("차단 목록 보기") { AnalyticsScreen.flagDetail.trackAction(.openBlockedList) { send(.blockedListTapped) } }
        .style(.secondary)
        .size(.medium)
        .padding(
          .top,
          FestiCoreSpacing.paddingP8
        )
    }
    .multilineTextAlignment(.center)
    .padding(
      .horizontal,
      FestiCoreSpacing.paddingP16
    )
    .frame(
      maxWidth: .infinity,
      maxHeight: .infinity
    )
  }

  /// 첫 조회가 실패했을 때 다시 시도
  var retryContent: some View {
    return VStack(spacing: FestiCoreSpacing.paddingP12) {
      Text("깃발 정보를 불러오지 못했어요")
        .festiCoreFont(.baseBodyMedium)
        .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)

      FCButton("다시 시도") { AnalyticsScreen.flagDetail.trackAction(.retry) { send(.retryTapped) } }
        .style(.secondary)
        .size(.medium)
    }
    .frame(
      maxWidth: .infinity,
      maxHeight: .infinity
    )
  }

  /// 사진 위 이름·팔로워·태그·팔로우 버튼·소개와 상태 칩
  func hero(_ detail: FestivalFlagDetail) -> some View {
    return FCFlagHero(
      name: detail.name,
      followers: "팔로워 \(store.followerCount.formatted())",
      tags: store.tagTitles,
      status: chipStatus(detail.status),
      intro: detail.bio.map { "“\($0)”" } ?? "",
      isFollowing: store.isFollowing,
      onFollow: {
        if store.isMine {
          AnalyticsScreen.flagDetail.trackAction(.openBearer) { send(.bearerBoardTapped) }
        } else {
          send(.followTapped)
        }
      }
    ) {
      heroBackground(detail)
    }
    .mine(store.isMine)
    // 오프라인이거나 요청 중이면 버튼만 끈다.
    .followEnabled(!store.isOffline && !store.isFollowPending)
  }

  /// 팔로우 중인 깃발만 잠금화면 대표 깃발로 켜고 끈다.
  @ViewBuilder
  func lockScreenRow() -> some View {
    if store.showsLockScreenToggle {
      FCListRow(
        "잠금화면에 표시",
        isOn: Binding(
          get: { store.isPinned },
          set: { enabled in
            AnalyticsScreen.flagDetail.trackAction(.changePreference) { send(.lockScreenToggled(enabled)) }
          }
        )
      )
      .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r16))
    }
  }

  /// Figma S05 J 지금 카드: 여기에서 바로 위치를 올린다.
  func mineNowCard(_ card: FestivalFlagDetailFeature.State.MineCard) -> some View {
    return VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.paddingP12
    ) {
      VStack(
        alignment: .leading,
        spacing: FestiCoreSpacing.paddingP4
      ) {
        Text(card.label)
          .festiCoreFont(.baseFootnoteMedium)
          .festiCoreLineBox(.baseFootnoteMedium)
          .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
        Text(card.title)
          .festiCoreFont(.baseTitle2Bold)
          .festiCoreLineBox(.baseTitle2Bold)
          .foregroundStyle(FestiCoreSemanticColor.labelStrong.color)
        Text(card.detail)
          .festiCoreFont(.baseFootnoteRegular)
          .festiCoreLineBox(.baseFootnoteRegular)
          .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
      }
      if store.showsBearerBoardButton {
        FCButton(card.buttonTitle) { AnalyticsScreen.flagDetail.trackAction(.openBearer) { send(.postPositionTapped) } }
          .style(.primary)
          .size(.large)
          .isFullWidth(true)
      }
    }
    .padding(FestiCoreSpacing.paddingP20)
    .frame(
      maxWidth: .infinity,
      alignment: .leading
    )
    .background(
      FestiCoreSemanticColor.backgroundElevated.color,
      in: RoundedRectangle(cornerRadius: FestiCoreRadius.r20)
    )
  }

  /// Figma S05 J "참여 페스티벌"
  var festivalSection: some View {
    return VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.paddingP12
    ) {
      FCSectionHeader("참여 페스티벌")
      VStack(spacing: .zero) {
        ForEach(store.festivals) { festival in
          let isCurrent = festival.flagID == store.flagID
          let row = FCListRow(festivalRowTitle(festival)) {
            AnalyticsScreen.flagDetail.trackAction(.selectFestival) { send(.festivalRowTapped(festival.festivalID)) }
          }
          // 지금 보는 페스티벌도 시안대로 화살표를 두고 누를 수 없게만 한다.
          if isCurrent {
            row
              .accessibilityAddTraits(.isSelected)
              .allowsHitTesting(false)
          } else {
            row
          }
        }
      }
      .background(FestiCoreSemanticColor.backgroundElevated.color)
      .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r16))
    }
  }

  func festivalRowTitle(_ festival: BearerFlagFestival) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
    formatter.dateFormat = "yyyy-MM-dd"
    let today = formatter.string(from: store.now)
    let suffix: String
    if let endDate = festival.endDate, endDate < today {
      suffix = " · 지난 페스티벌"
    } else if let startDate = festival.startDate, startDate <= today {
      suffix = " · 오늘"
    } else {
      suffix = ""
    }
    return festival.title + suffix
  }

  /// Figma S05 J-1 ⋯ 메뉴. 바깥을 누르면 닫힌다. 수정·삭제는 원래 기수에게만 보인다.
  @ViewBuilder
  var overflowMenu: some View {
    // 공유 시트가 ShareLink에 붙어 뜨므로 닫아도 화면에서 걷지 않고 감춘다.
    if store.isMine, let detail = store.detail {
      ZStack(alignment: .topTrailing) {
        Color.clear
          .contentShape(Rectangle())
          .onTapGesture { send(.overflowDismissed) }
          .accessibilityLabel("메뉴 닫기")
          .accessibilityAddTraits(.isButton)
        VStack(spacing: .zero) {
          ShareLink(
            item: store.shareURL,
            subject: Text(detail.name)
          ) {
            overflowRow(
              "공유하기",
              icon: .shareNodes
            )
          }
          .simultaneousGesture(TapGesture().onEnded { send(.overflowDismissed) })
          if store.showsBearerBoardButton {
            Button { send(.editProfileTapped) } label: {
              overflowRow(
                "깃발 프로필 수정",
                icon: .gear24
              )
            }
          }
          if store.showsDeleteMenu {
            FestiCoreSemanticColor.lineNormal.color
              .frame(height: Metric.overflowBorder)
            Button { AnalyticsScreen.flagDetail.trackAction(.delete) { send(.deleteTapped) } } label: {
              overflowRow(
                "깃발 삭제",
                icon: .trashCan20
              )
              .foregroundStyle(FestiCoreSemanticColor.statusNegative.color)
            }
            .disabled(store.isDeletePending)
            .accessibilityIdentifier(FestivalAccessibilityID.flagDetailDelete)
          }
        }
        .buttonStyle(.plain)
        .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
        .padding(
          .vertical,
          Metric.overflowPadding
        )
        .frame(width: Metric.overflowWidth)
        .background(
          FestiCoreSemanticColor.backgroundElevated.color,
          in: RoundedRectangle(cornerRadius: Metric.overflowRadius)
        )
        .overlay {
          RoundedRectangle(cornerRadius: Metric.overflowRadius)
            .stroke(
              FestiCoreSemanticColor.lineNormal.color,
              lineWidth: Metric.overflowBorder
            )
        }
        .padding(
          .top,
          topBarHeight
        )
        .padding(
          .trailing,
          FestiCoreSpacing.paddingP12
        )
      }
      .opacity(store.isOverflowPresented ? 1 : 0)
      .allowsHitTesting(store.isOverflowPresented)
      .accessibilityHidden(!store.isOverflowPresented)
    }
  }

  func overflowRow(
    _ title: String,
    icon: ImageAsset
  ) -> some View {
    return HStack(spacing: FestiCoreSpacing.paddingP12) {
      Image(asset: icon)
        .resizable()
        .frame(
          width: Metric.overflowIcon,
          height: Metric.overflowIcon
        )
        .accessibilityHidden(true)
      Text(title)
        .festiCoreFont(.baseSubheadlineMedium)
      Spacer(minLength: .zero)
    }
    .padding(
      .horizontal,
      FestiCoreSpacing.paddingP16
    )
    .frame(height: Metric.overflowRowHeight)
    .contentShape(Rectangle())
  }

  /// 내 깃발(원래 기수·공동 기수 없음)에만 보이는 '다른 페스티벌로 옮기기'. 신고 줄과 같은 스타일이다.
  var transferButton: some View {
    return Button { AnalyticsScreen.flagDetail.trackAction(.openTransfer) { send(.transferTapped) } } label: {
      Text("다른 페스티벌로 옮기기")
        .festiCoreFont(.baseFootnoteMedium)
        .festiCoreLineBox(.baseFootnoteMedium)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier(FestivalAccessibilityID.flagDetailTransfer)
  }

  /// 원래 기수에게만 보이는 '공동 기수 초대하기'. 누르면 초대 코드 안내 팝업을 띄운다.
  var inviteButton: some View {
    return Button { AnalyticsScreen.flagDetail.trackAction(.invite) { send(.inviteTapped) } } label: {
      Text("공동 기수 초대하기")
        .festiCoreFont(.baseFootnoteMedium)
        .festiCoreLineBox(.baseFootnoteMedium)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(store.isInvitePending)
    .accessibilityIdentifier(FestivalAccessibilityID.flagDetailInvite)
  }

  /// 계획 아래 가운데 신고 버튼. 누르면 사유 선택 시트를 띄운다.
  var reportButton: some View {
    return Button { AnalyticsScreen.flagDetail.trackAction(.openReport) { send(.reportTapped) } } label: {
      Text("신고하기")
        .festiCoreFont(.baseFootnoteMedium)
        .festiCoreLineBox(.baseFootnoteMedium)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  /// 내 깃발이 아닌 상세에만 보이는 '차단하기'. 누르면 확인 팝업을 띄운다.
  var blockButton: some View {
    return Button { AnalyticsScreen.flagDetail.trackAction(.block) { send(.blockTapped) } } label: {
      Text("차단하기")
        .festiCoreFont(.baseFootnoteMedium)
        .festiCoreLineBox(.baseFootnoteMedium)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  /// 깃발 사진. 없으면 카드 배경색으로 채운다.
  @ViewBuilder
  func heroBackground(_ detail: FestivalFlagDetail) -> some View {
    if let url = detail.photoURL ?? detail.thumbnailURL {
      FCRemoteImage(url: url)
        .content(.fill)
        .placeholderIcon(
          .flag,
          size: 36
        )
    } else {
      FestiCoreSemanticColor.backgroundElevated.color
    }
  }

  /// 지금 위치·활동 또는 오늘 활동 종료
  @ViewBuilder
  func nowCard() -> some View {
    switch store.nowCard {
    case let .located(
      zone,
      activity,
      source,
      isMuted
    ):
      if isMuted {
        FCFlagNowCard(.muted(
          zone: zone,
          activity: activity,
          source: source
        ))
      } else {
        FCFlagNowCard(.active(
          zone: zone,
          activity: activity,
          source: source
        ))
      }

    case .ended:
      FCFlagNowCard(.ended())

    case nil:
      EmptyView()
    }
  }

  /// "오늘 계획" 머리글과 계획 목록 또는 비공개 안내
  @ViewBuilder
  func planSection(_ detail: FestivalFlagDetail) -> some View {
    // Figma S05 오늘 계획: Section Header 다음 간격 8
    VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.paddingP8
    ) {
      FCSectionHeader("오늘 계획")
        .action(detail.isPlanVisible ? "기수가 정한 순서예요" : nil)

      if !detail.isPlanVisible {
        FCPlanPrivate()
      } else if detail.planSetIDs.isEmpty {
        FCPlanPrivate(
          title: "오늘 계획이 아직 없어요",
          message: "기수가 계획을 올리면 여기에서 볼 수 있어요"
        )
      } else if store.planRows.isEmpty {
        // 공개한 계획이 있지만 받은 팩에서 공연을 찾지 못했다.
        FCPlanPrivate(
          title: "공연 정보를 아직 받지 못했어요",
          message: "축제 팩을 받으면 계획을 볼 수 있어요"
        )
      } else {
        planList
      }
    }
  }

  /// 기수가 정한 순서대로 공연을 보인다.
  var planList: some View {
    return VStack(spacing: .zero) {
      ForEach(store.planRows) { row in
        FCPlanRow(
          time: row.time,
          artist: row.artist,
          stage: row.stage,
          state: planState(row.timing)
        )
        .isMine(row.isMine)
      }
    }
    .padding(
      .vertical,
      Metric.planListVerticalPadding
    )
    .background(
      FestiCoreSemanticColor.backgroundElevated.color,
      in: RoundedRectangle(cornerRadius: FestiCoreRadius.r16)
    )
  }

  /// 팔로우·신고·잠금화면 표시 결과 안내
  @ViewBuilder
  func toast() -> some View {
    if let toast = store.toast {
      FCToast(toastItem(toast))
        .iconColor(toastIconColor(toast))
        .padding(FestiCoreSpacing.paddingP16)
        .transition(.opacity)
    }
  }

  func toastItem(_ toast: FestivalFlagDetailFeature.State.Toast) -> FCToast.Item {
    switch toast {
    case let .followed(name): return .followed(name)
    case .followLimit: return info("팔로우는 100개까지 할 수 있어요")
    case .followFailed: return info("팔로우를 바꾸지 못했어요. 잠시 후 다시 시도해 주세요")
    case .reported: return FCToast.Item(
      icon: .check,
      message: "신고를 접수했어요"
    )
    case .alreadyReported: return .init(
      icon: nil,
      message: "이미 신고한 깃발이에요"
    )
    case .reportFailed: return info("신고하지 못했어요. 잠시 후 다시 시도해 주세요")
    case .pinFailed: return info("잠금화면 표시를 바꾸지 못했어요")
    case .blockFailed: return info("차단하지 못했어요. 잠시 후 다시 시도해 주세요")
    case .deleteNotOwner: return info("처음 깃발을 만든 기수만 지울 수 있어요")
    case .deleteFailed: return info("깃발을 지우지 못했어요. 잠시 후 다시 시도해 주세요")
    case .transferred: return FCToast.Item(
      icon: .check,
      message: "다른 페스티벌로 옮겼어요"
    )
    }
  }

  /// 팔로우 완료만 깃발 아이콘을 라임으로 강조한다(시안 A→B).
  func toastIconColor(_ toast: FestivalFlagDetailFeature.State.Toast) -> Color {
    guard case .followed = toast else { return FestiCoreSemanticColor.staticWhite.color }
    return FestiCoreSemanticColor.staticLime.color
  }

  func info(_ message: String) -> FCToast.Item {
    return FCToast.Item(
      icon: .circleInfo16,
      message: message
    )
  }

  func chipStatus(_ status: FestivalFlagDetail.Status) -> FCStatusChip.Status {
    switch status {
    case .active: return .active
    case .resting: return .resting
    case .scheduled: return .scheduled
    case .ended: return .endedToday
    }
  }

  func planState(_ timing: FestivalFlagDetailPlanRow.Timing) -> FCPlanRow.State {
    switch timing {
    case .upcoming: return .upcoming
    case .now: return .now
    case .past: return .past
    }
  }
}

#Preview {
  FestivalFlagDetailView(store: Store(initialState: FestivalFlagDetailFeature.State(
    flagID: "flg_preview",
    context: FestivalFlagDetailContext()
  )) {
    FestivalFlagDetailFeature()
  })
  .preferredColorScheme(.dark)
}
