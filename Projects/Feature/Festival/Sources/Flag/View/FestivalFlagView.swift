//
//  FestivalFlagView.swift
//  Festival
//
//  Created by FestiCore on 10/31/26.
//

import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreDesignKit
import FestiCoreSharedUI
import FestivalDomainInterface
import SwiftUI

@ViewAction(for: FestivalFlagFeature.self)
public struct FestivalFlagView: View {
  @Environment(\.fcNativeAds) private var nativeAds
  @Bindable public var store: StoreOf<FestivalFlagFeature>

  public init(store: StoreOf<FestivalFlagFeature>) {
    self.store = store
  }

  public var body: some View {
    VStack(spacing: .zero) {
      FCTopBar(.large, title: "깃발")
      if store.viewState == .failed, let snapshot = store.snapshot {
        // 경과 시간 문구가 분 단위로 바뀌도록 1분마다 다시 그린다.
        TimelineView(.periodic(from: .now, by: Metric.offlineRefresh)) { context in
          FCOfflineBadge(FestivalFlagDirectory.offlineText(receivedAt: snapshot.receivedAt, now: context.date))
        }
      }
      // 목록을 내려도 내 깃발 바는 위에 남는다.
      if let flag = store.myFlag {
        myFlagBar(flag)
          .padding(
            [.horizontal, .top],
            FestiCoreSpacing.paddingP16
          )
      }
      ScrollView {
        VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP16) {
          head
          if store.festivalID == nil {
            FCEmptyCard(title: "축제를 선택해 주세요", message: "축제를 선택하면 해당 축제의 깃발을 볼 수 있습니다.")
          } else {
            filterChips
            content
          }
        }
        .padding(
          [.horizontal, .top],
          FestiCoreSpacing.paddingP16
        )
      }
      .scrollIndicators(.hidden)
      .fcScrollBottomInset()
      .refreshable { AnalyticsScreen.festivalFlag.trackAction(.refresh) { send(.refresh) } }
      .simultaneousGesture(
        TapGesture().onEnded { send(.sortMenuDismissed) },
        isEnabled: store.directory.isSortMenuPresented
      )
    }
    .background(FestiCoreSemanticColor.backgroundNormal.color)
    .overlay(alignment: .bottom) { toast }
    .onAppear { send(.appeared) }
    .onDisappear { send(.disappeared) }
  }
}

private extension FestivalFlagView {
  /// Figma S04 A2 My Flag Bar: 어디를 눌러도 기수 보드를 연다.
  func myFlagBar(_ flag: FestivalLiveBoardSnapshot.Flag) -> some View {
    return Button { AnalyticsScreen.festivalFlag.trackAction(.openBearer) { send(.myFlagTapped) } } label: {
      HStack(spacing: FestiCoreSpacing.paddingP12) {
        Group {
          if let url = flag.thumbnailURL {
            FCRemoteImage(url: url)
              .content(.fill)
          } else {
            FestiCoreSemanticColor.lineNormal.color
          }
        }
        .frame(
          width: Metric.myFlagThumbnail,
          height: Metric.myFlagThumbnail
        )
        .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r12))
        .accessibilityHidden(true)
        VStack(
          alignment: .leading,
          spacing: FestiCoreSpacing.paddingP4
        ) {
          HStack(spacing: FestiCoreSpacing.marginM6) {
            FCTag("내 깃발")
              .tone(.lime)
            Text(flag.name)
              .festiCoreFont(.baseCalloutBold)
              .festiCoreLineBox(.baseCalloutBold)
              .foregroundStyle(FestiCoreSemanticColor.labelStrong.color)
              .lineLimit(1)
          }
          // 경과 시간 문구가 분 단위로 바뀌도록 1분마다 다시 그린다.
          TimelineView(.periodic(
            from: .now,
            by: Metric.offlineRefresh
          )) { context in
            Text(store.state.myFlagSummary(now: context.date))
              .festiCoreFont(.baseFootnoteRegular)
              .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
              .lineLimit(1)
          }
        }
        .frame(
          maxWidth: .infinity,
          alignment: .leading
        )
        Text("기수 보드")
          .festiCoreFont(.baseSubheadlineBold)
          .foregroundStyle(FestiCoreSemanticColor.staticInk.color)
          .padding(
            .horizontal,
            FestiCoreSpacing.paddingP16
          )
          .frame(height: Metric.myFlagButtonHeight)
          .background(
            FestiCoreSemanticColor.accentPointLime.color,
            in: RoundedRectangle(cornerRadius: FestiCoreRadius.r8)
          )
      }
      .padding(FestiCoreSpacing.paddingP12)
      .background(
        FestiCoreSemanticColor.backgroundElevated.color,
        in: RoundedRectangle(cornerRadius: Metric.myFlagRadius)
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  /// Figma S04 Head: 제목 Title 3/Bold·부제 Footnote/Regular, 간격 4
  var head: some View {
    VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.paddingP4
    ) {
      Text("만나보고 싶은 깃발이 있나요?")
        .festiCoreFont(.baseTitle3Bold)
        .festiCoreLineBox(.baseTitle3Bold)
        .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
      Text("팔로우하지 않아도 괜찮아요. 깃발이 움직이면 조용히 알려 드려요.")
        .festiCoreFont(.baseFootnoteRegular)
        .festiCoreLineBox(.baseFootnoteRegular)
        .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
    }
  }

  /// 목록을 받지 못해 이전 스냅샷을 보이는 오프라인 상태(Figma S04-E)
  var isOffline: Bool {
    return store.viewState == .failed && store.snapshot != nil
  }

  /// 칩 줄은 화면 오른쪽 끝까지 스크롤된다(Figma Filter Chips).
  var filterChips: some View {
    ScrollView(.horizontal) {
      HStack(spacing: FestiCoreSpacing.paddingP8) {
        FCChip("전체") { AnalyticsScreen.festivalFlag.trackAction(.selectTag) { send(.tagSelected(nil)) } }
          .isSelected(store.directory.tag == nil)
        ForEach(FestivalFlagDirectory.Tag.allCases, id: \.self) { tag in
          FCChip(tag.title) { AnalyticsScreen.festivalFlag.trackAction(.selectTag) { send(.tagSelected(tag)) } }
            .isSelected(store.directory.tag == tag)
        }
      }
      .padding(.horizontal, FestiCoreSpacing.paddingP16)
    }
    .scrollIndicators(.hidden)
    .padding(.horizontal, -FestiCoreSpacing.paddingP16)
  }

  @ViewBuilder
  var content: some View {
    if let snapshot = store.snapshot {
      switch store.viewState {
      case .deviceNotRegistered:
        FCEmptyCard(title: "기기 등록이 필요합니다", message: "앱을 다시 실행해 기기를 등록한 뒤 새로고침해 주세요. 이전 깃발을 표시합니다.")
      case .invalidFestivalID:
        FCEmptyCard(title: "축제 정보가 올바르지 않습니다", message: "앱을 업데이트한 뒤 다시 확인해 주세요. 이전 깃발을 표시합니다.")
      case .invalidResponse:
        FCEmptyCard(title: "깃발 정보 형식이 올바르지 않습니다", message: "문제가 계속되면 문의해 주세요. 이전 깃발을 표시합니다.")
      case .idle, .loading, .loaded, .failed:
        EmptyView()
      }
      flagList(snapshot)
    } else {
      switch store.viewState {
      case .idle, .loading:
        loadingContent
      case .failed:
        FCEmptyCard(title: "깃발을 불러오지 못했습니다", message: "네트워크 연결을 확인하고 아래로 당겨 다시 시도해 주세요.")
      case .deviceNotRegistered:
        FCEmptyCard(title: "기기 등록이 필요합니다", message: "앱을 다시 실행해 기기를 등록한 뒤 새로고침해 주세요.")
      case .invalidFestivalID:
        FCEmptyCard(title: "축제 정보가 올바르지 않습니다", message: "앱을 업데이트한 뒤 다시 확인해 주세요.")
      case .invalidResponse:
        FCEmptyCard(title: "깃발 정보 형식이 올바르지 않습니다", message: "문제가 계속되면 문의해 주세요.")
      case .loaded:
        FCEmptyCard(title: "깃발이 없습니다", message: "이 축제에 등록된 깃발이 없습니다.")
      }
    }
  }

  /// 이전 목록을 보이는 중에 새로고침이 실패했으면 팔로우를 막는다.
  var isRefreshFailed: Bool {
    switch store.viewState {
    case .failed, .deviceNotRegistered, .invalidFestivalID, .invalidResponse: true
    case .idle, .loading, .loaded: false
    }
  }

  func flagList(_ snapshot: FestivalLiveBoardSnapshot) -> some View {
    let rows = store.directory.rows(in: snapshot, isFailed: isRefreshFailed)
    return VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP16) {
      HStack {
        Spacer(minLength: 0)
        FCSortButton(store.directory.sort.title) { send(.sortTapped) }
      }
      .overlay(alignment: .topTrailing) { sortMenu }
      .zIndex(1)

      if rows.isEmpty {
        if snapshot.directoryFlags.isEmpty {
          FCEmptyCard(title: "깃발이 없습니다", message: "이 축제에 등록된 깃발이 없습니다.")
        } else {
          FCEmptyCard(title: "이 성향의 깃발이 아직 없어요", message: "다른 성향을 골라 보세요.")
        }
      } else {
        LazyVStack(spacing: FestiCoreSpacing.paddingP12) {
          ForEach(rows.prefix(3)) { row in
            card(row)
          }
          if store.viewState == .loaded, let ad = nativeAds[.flagDirectory] {
            ad
          }
          ForEach(rows.dropFirst(3)) { row in
            card(row)
          }
        }
      }
    }
  }

  /// Figma A-1: 정렬 버튼 아래 8pt에 오른쪽 끝을 맞춰 연다.
  @ViewBuilder
  var sortMenu: some View {
    if store.directory.isSortMenuPresented {
      FCSortMenu(
        selection: Binding(
          get: { FestivalFlagDirectory.Sort.allCases.firstIndex(of: store.directory.sort) ?? 0 },
          set: { sortIndex in
            AnalyticsScreen.festivalFlag.trackAction(.selectSort) { send(.sortSelected(FestivalFlagDirectory.Sort.allCases[sortIndex])) }
          }
        ),
        items: FestivalFlagDirectory.Sort.allCases.map(\.title)
      )
      .alignmentGuide(.top) { $0[.top] - Metric.sortButtonHeight - FestiCoreSpacing.paddingP8 }
      .transition(.opacity)
    }
  }

  func card(_ row: FestivalFlagDirectory.Row) -> some View {
    FCFlagCard(
      name: row.name,
      // Figma S04-E 오프라인은 지난 상태·위치를 보이지 않는다.
      status: isOffline ? nil : row.status.map(chipStatus),
      zone: row.zone,
      context: .directory(followers: row.followersText, tags: row.tags, isFollowing: row.isFollowing) {
        send(.followTapped(
          id: row.id,
          follow: !row.isFollowing,
          baseCount: row.serverFollowerCount
        ))
      }
    ) {
      if let url = row.thumbnailURL {
        FCRemoteImage(url: url)
          .placeholderIcon(
            .flag20,
            size: 20
          )
      } else {
        FCThumbnail(nil)
      }
    }
    .followEnabled(row.isFollowEnabled)
    .showsZone(!isOffline)
    .onTap { AnalyticsScreen.festivalFlag.trackAction(.openFlag) { send(.cardTapped(row.id)) } }
  }

  func chipStatus(_ status: FestivalFlagDirectory.Status) -> FCStatusChip.Status {
    switch status {
    case .active: .active
    case .resting: .resting
    case .scheduled: .scheduled
    case .endedToday: .endedToday
    }
  }

  var loadingContent: some View {
    VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP12) {
      ForEach(0 ..< 3, id: \.self) { _ in
        HStack(alignment: .top, spacing: FestiCoreSpacing.paddingP16) {
          FCSkeletonView(.round(cornerRadius: FestiCoreRadius.r12))
            .frame(width: Metric.thumbnailSize, height: Metric.thumbnailSize)
          VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP8) {
            FCSkeletonView(.round()).frame(width: 140, height: 20)
            FCSkeletonView(.round()).frame(width: 100, height: 16)
          }
          Spacer(minLength: 0)
        }
        .padding(FestiCoreSpacing.paddingP16)
      }
    }
    .accessibilityLabel("깃발을 불러오는 중입니다")
  }

  var toast: some View {
    ZStack {
      if let toast = store.directory.toast {
        FCToast(toastItem(toast))
          .padding(.bottom, FestiCoreSpacing.paddingP16)
          .transition(.move(edge: .bottom).combined(with: .opacity))
      }
    }
    .animation(.easeOut(duration: Metric.toastDuration), value: store.directory.toast)
  }

  func toastItem(_ toast: FestivalFlagDirectory.Toast) -> FCToast.Item {
    switch toast {
    case let .info(message): return .init(
      icon: .circleInfo16,
      message: message
    )
    case let .blocked(flagName):
      return .init(
        icon: nil,
        message: flagName.map { "\($0.withEulReul) 차단했어요" } ?? "차단했어요"
      )
    }
  }
}

private extension FestivalFlagView {
  enum Metric {
    static let myFlagRadius: CGFloat = 14
    static let myFlagThumbnail: CGFloat = 40
    static let myFlagButtonHeight: CGFloat = 40
    static let offlineRefresh: TimeInterval = 60
    static let thumbnailSize: CGFloat = 56
    /// Figma Sort Button 높이
    static let sortButtonHeight: CGFloat = 26
    static let toastDuration = 0.25
  }
}
