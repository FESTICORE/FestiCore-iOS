//
//  PackDetailView.swift
//  Profile
//
//  Created by FestiCore on 11/3/26.
//

import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreDesignKit
import FestiCoreLocationInterface
import FestiCoreSharedUI
import FestiCoreUtility
import FestivalDomainInterface
import SwiftUI

/// Figma Pack 팩 상세 A~F
@ViewAction(for: PackDetailFeature.self)
public struct PackDetailView: View {
  @Environment(\.fcNativeAds) private var nativeAds
  @State private var scrollPosition: ScrollPosition
  @Bindable public var store: StoreOf<PackDetailFeature>

  public init(store: StoreOf<PackDetailFeature>) {
    self.store = store
    self._scrollPosition = State(initialValue: ScrollPosition(
      id: store.tab.rawValue,
      anchor: .leading
    ))
  }

  public var body: some View {
    VStack(spacing: .zero) {
      FCTopBar(.back, title: store.title)
        .onBack { AnalyticsScreen.packDetail.trackAction(.back) { send(.backTapped) } }
      FCTab(selection: tabSelection, items: ["가는 길", "준비물", "팩 관리"])
      content
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .background(FestiCoreSemanticColor.backgroundNormal.color)
    .toolbar(.hidden, for: .navigationBar)
    .onAppear { send(.onAppear) }
    .fcAlert($store.scope(state: \.destination?.alert, action: \.destination.alert), dismissesOnDimTap: true)
    .festiAnalyticsScreen(.packDetail)
  }
}

extension PackDetailView {
  /// 탭 바 칸 번호와 본문 페이지 번호가 함께 쓰는 선택 값. 탭을 누르든 스와이프하든 같은 액션을 보낸다.
  private var tabSelection: Binding<Int> {
    return Binding(
      get: { store.tab.rawValue },
      set: { tabIndex in
        selectTab(tabIndex)
        scrollPosition.scrollTo(
          id: tabIndex,
          anchor: .leading
        )
      }
    )
  }

  /// 탭 바 칸·본문 페이지 번호를 탭으로 바꾼다. 범위를 벗어나면 가는 길로 둔다.
  static func tab(at index: Int) -> PackDetailFeature.Tab {
    return PackDetailFeature.Tab(rawValue: index) ?? .directions
  }

  @ViewBuilder
  private var content: some View {
    switch store.load {
    case .loading:
      loadingContent
    case .failed:
      messageContent(
        "팩을 불러오지 못했어요",
        actionTitle: "다시 시도"
      ) { AnalyticsScreen.packDetail.trackAction(.retry) { send(.retryTapped) } }
    case .missing:
      messageContent("기기에 받은 팩이 없어요", actionTitle: nil, action: nil)
    case .loaded:
      if let detail = store.detail {
        // 페이지마다 현재 뷰포트 폭을 사용해 좌우 여백과 이웃 페이지 노출을 막는다.
        ScrollView(.horizontal) {
          LazyHStack(spacing: 0) {
            ForEach(
              PackDetailFeature.Tab.allCases,
              id: \.rawValue
            ) { tab in
              page(
                tab,
                detail: detail
              )
              .containerRelativeFrame(.horizontal)
            }
          }
          .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.paging)
        .scrollPosition($scrollPosition)
        .onChange(of: store.tab) { _, tab in
          scrollToTab(tab.rawValue)
        }
        .onScrollPhaseChange { _, phase in
          guard phase == .idle, scrollPosition.isPositionedByUser,
                let index = scrollPosition.viewID(type: Int.self), index != store.tab.rawValue else { return }
          selectTab(index)
        }
      }
    }
  }

  private func selectTab(_ index: Int) {
    AnalyticsScreen.packDetail.trackAction(.selectTab) { send(.tabSelected(Self.tab(at: index))) }
  }

  private func scrollToTab(_ index: Int) {
    guard scrollPosition.viewID(type: Int.self) != index else { return }
    scrollPosition.scrollTo(
      id: index,
      anchor: .leading
    )
  }

  /// 탭 한 장. 탭마다 스크롤 위치를 따로 둔다.
  private func page(
    _ tab: PackDetailFeature.Tab,
    detail: FestivalPackDetail
  ) -> some View {
    return ScrollView {
      VStack(
        alignment: .leading,
        spacing: FestiCoreSpacing.paddingP16
      ) {
        switch tab {
        case .directions: directions(detail)
        case .checklist: checklist(detail)
        case .manage: manage(detail.pack)
        }
      }
      .padding(
        .horizontal,
        FestiCoreSpacing.paddingP16
      )
      .padding(
        .top,
        FestiCoreSpacing.paddingP16
      )
    }
    .scrollIndicators(.hidden)
    // 탭바 없이 열리므로 마지막 카드가 화면 아래(홈 인디케이터)에서 20pt 떨어져 멈춘다.
    .fcScrollBottomInset()
  }

  private var loadingContent: some View {
    VStack(spacing: FestiCoreSpacing.paddingP16) {
      FCSkeletonView(.round(cornerRadius: FestiCoreRadius.r16))
        .frame(height: 96)
      FCSkeletonView(.round(cornerRadius: FestiCoreRadius.r16))
        .frame(height: 160)
      FCSkeletonView(.round(cornerRadius: FestiCoreRadius.r16))
        .frame(height: 120)
    }
    .padding(FestiCoreSpacing.paddingP16)
    .frame(maxHeight: .infinity, alignment: .top)
  }

  private func messageContent(
    _ message: String,
    actionTitle: String?,
    action: (() -> Void)?
  ) -> some View {
    VStack(spacing: FestiCoreSpacing.paddingP12) {
      Text(message)
        .festiCoreFont(.baseBodyRegular)
        .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
      if let actionTitle, let action {
        FCButton(actionTitle, action: action)
          .style(.secondary)
          .size(.medium)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  // MARK: - A. 가는 길

  @ViewBuilder
  private func directions(_ detail: FestivalPackDetail) -> some View {
    let directions = detail.directions
    if directions.isEmpty {
      card {
        Text("가는 길 정보가 아직 없어요")
          .festiCoreFont(.baseBodyRegular)
          .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
          .frame(maxWidth: .infinity, minHeight: 56)
      }
    } else {
      if directions.lastShuttleAt != nil || directions.lastTrainAt != nil {
        FCLastRideCard(
          shuttle: Self.timeText(directions.lastShuttleAt),
          train: Self.timeText(directions.lastTrainAt)
        )
      }
      if let shuttle = directions.shuttle {
        directionSection("셔틀", section: shuttle) {
          ForEach(shuttle.links, id: \.url) { link in
            linkButton(link.label, url: link.url)
          }
        }
      }
      if let transit = directions.transit {
        directionSection("대중교통", section: transit) {
          mapButtons(directions)
        }
      } else if directions.naverMapURL != nil || directions.kakaoMapURL != nil {
        card { mapButtons(directions) }
      }
      if let parking = directions.parking {
        directionSection("주차", section: parking) { EmptyView() }
      }
      if let memo = directions.memo {
        card {
          VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP8) {
            cardTitle("팀 추천 메모")
            cardBody(memo)
          }
        }
      }
      if let source = sourceText(directions.source ?? detail.source) {
        // 시안 Pack A의 출처 줄은 본문 폭(361) 그대로 띠를 깐다.
        FCSourceLine(source)
      }
    }
  }

  private func directionSection(
    _ title: String,
    section: FestivalPackDetail.Section,
    @ViewBuilder actions: () -> some View
  ) -> some View {
    card {
      VStack(
        alignment: .leading,
        spacing: FestiCoreSpacing.paddingP8
      ) {
        VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP8) {
          cardTitle(title)
          if let body = sectionBody(section) {
            cardBody(body)
          }
        }
        actions()
      }
    }
  }

  @ViewBuilder
  private func mapButtons(_ directions: FestivalPackDetail.Directions) -> some View {
    if directions.naverMapURL != nil || directions.kakaoMapURL != nil {
      HStack(spacing: FestiCoreSpacing.paddingP8) {
        if let url = directions.naverMapURL {
          linkButton(
            mapTitle(
              "네이버 지도",
              app: .naver
            ),
            url: url
          )
        }
        if let url = directions.kakaoMapURL {
          linkButton(
            mapTitle(
              "카카오맵",
              app: .kakao
            ),
            url: url
          )
        }
      }
      .task { send(.directionsAppeared) }
    }
  }

  /// Figma S11 G: 지도 앱이 없으면 같은 https 링크를 웹으로 연다고 알린다.
  private func mapTitle(
    _ title: String,
    app: MapApp
  ) -> String {
    guard let installed = store.installedMapApps, !installed.contains(app) else { return title }
    return "\(title) 웹 ↗"
  }

  private func linkButton(_ title: String, url: URL) -> some View {
    FCButton(title) { AnalyticsScreen.packDetail.trackAction(.openLink) { send(.linkTapped(url)) } }
      .style(.secondary)
      .size(.medium)
      .isFullWidth(true)
  }

  // MARK: - B·C. 준비물

  @ViewBuilder
  private func checklist(_ detail: FestivalPackDetail) -> some View {
    let rows = store.state.checklistRows
    card {
      FCChecklistProgress(checked: store.state.checkedCount, total: rows.count)
    }
    VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP8) {
      FCSectionHeader("챙길 것")
        .action(store.isEditingChecklist ? "완료" : "편집") {
          let isEditing = store.isEditingChecklist
          AnalyticsScreen.packDetail.trackAction(isEditing ? .save : .openEditor) {
            send(isEditing ? .editDoneTapped : .editTapped)
          }
        }
      VStack(spacing: .zero) {
        ForEach(rows) { row in
          if store.isEditingChecklist {
            FCChecklistEditRow(row.label)
              .onDelete(row.isRequired ? nil : { AnalyticsScreen.packDetail.trackAction(.delete) { send(.itemRemoved(row.id)) } })
          } else {
            FCChecklistRow(row.label, isChecked: row.isChecked) {
              AnalyticsScreen.packDetail.trackAction(.select) { send(.itemToggled(row.id)) }
            }
            .isRequired(row.isRequired)
          }
          if row.id != rows.last?.id {
            divider
          }
        }
        if store.isEditingChecklist || rows.isEmpty {
          if !rows.isEmpty { divider }
          FCAddItemRow(text: $store.newItemText) { AnalyticsScreen.packDetail.trackAction(.add) { send(.addItemTapped) } }
        } else {
          divider
          addItemPrompt
        }
      }
      .background(
        FestiCoreSemanticColor.backgroundElevated.color,
        in: RoundedRectangle(cornerRadius: FestiCoreRadius.r16)
      )
      if store.isEditingChecklist && rows.contains(where: \.isRequired) {
        footnote("필수 항목은 운영팀이 정한 거라 지울 수 없어요.")
      }
    }
    if !detail.rules.isEmpty {
      VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP8) {
        FCSectionHeader("반입 금지")
        card {
          VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP12) {
            PackRuleTags(tags: detail.rules)
            if let source = sourceText(detail.source) {
              // 카드 안에서는 출처 줄의 띠와 안쪽 여백을 빼고 카드 여백을 쓴다.
              FCSourceLine(source)
                .inset(false)
            }
          }
        }
      }
    }
    if !store.isEditingChecklist, let ad = nativeAds[.packChecklist] {
      ad
    }
  }

  private var addItemPrompt: some View {
    Button { AnalyticsScreen.packDetail.trackAction(.openEditor) { send(.editTapped) } } label: {
      // Figma Add Item Row(default): plus 20, 간격 10, Callout/Medium·Label/Neutral
      HStack(spacing: Metric.addItemSpacing) {
        Image(asset: .plus20)
          .resizable()
          .frame(
            width: Metric.addItemIconSize,
            height: Metric.addItemIconSize
          )
          .accessibilityHidden(true)
        Text("내 항목 추가")
          .festiCoreFont(.baseCalloutMedium)
          .festiCoreLineBox(.baseCalloutMedium)
        Spacer()
      }
      .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
      .padding(.horizontal, FestiCoreSpacing.paddingP16)
      .frame(height: 56)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  // MARK: - D·E. 팩 관리

  @ViewBuilder
  private func manage(_ pack: FestivalReceivedPack) -> some View {
    card {
      HStack(spacing: FestiCoreSpacing.paddingP12) {
        packThumbnail(pack)
        VStack(alignment: .leading, spacing: FestiCoreSpacing.marginM2) {
          Text(pack.name)
            .festiCoreFont(.baseCalloutMedium)
            .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
          Text(packStatus(pack))
            .festiCoreFont(.baseFootnoteRegular)
            .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        if pack.hasUpdate {
          FCTag("업데이트").tone(.warning)
        }
      }
    }
    if pack.hasUpdate {
      VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP8) {
        FCButton(updateTitle(pack)) { AnalyticsScreen.packDetail.trackAction(.update) { send(.updateTapped) } }
          .style(.primary)
          .isFullWidth(true)
          .isEnabled(!store.isUpdating && !store.isDeleting)
        if let summary = changeSummary {
          footnote("바뀐 내용: \(summary)")
        }
      }
    }
    VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP8) {
      FCSectionHeader("팩 정보")
      VStack(spacing: .zero) {
        infoRow("버전", value: versionText(pack))
        divider
        infoRow("마지막 확인", value: pack.checkedAt.map(dateText) ?? "-")
        divider
        infoRow("용량", value: sizeText(pack.sizeBytes))
        divider
        FCListRow("와이파이에서 자동으로 받기", isOn: autoDownloadBinding)
      }
      .background(
        FestiCoreSemanticColor.backgroundElevated.color,
        in: RoundedRectangle(cornerRadius: FestiCoreRadius.r16)
      )
    }
    if !pack.hasUpdate {
      FCButton("지금 업데이트 확인") { AnalyticsScreen.packDetail.trackAction(.checkUpdates) { send(.checkUpdateTapped) } }
        .style(.secondary)
        .isFullWidth(true)
        .isEnabled(!store.isUpdating && !store.isDeleting)
    }
    if let message = store.manageMessage {
      footnote(message)
        .accessibilityAddTraits(.updatesFrequently)
    }
    Button { AnalyticsScreen.packDetail.trackAction(.delete) { send(.deleteTapped) } } label: {
      Text("팩 삭제")
        .festiCoreFont(.baseBodyRegular)
        .foregroundStyle(FestiCoreSemanticColor.statusNegative.color)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .padding(.horizontal, FestiCoreSpacing.paddingP16)
        .background(
          FestiCoreSemanticColor.backgroundElevated.color,
          in: RoundedRectangle(cornerRadius: FestiCoreRadius.r16)
        )
    }
    .buttonStyle(.plain)
    .disabled(store.isDeleting || store.isUpdating)
    // Figma Pack D·E·F(313:16293): 자동 삭제 안내는 Caption1/Regular 12pt
    Text("페스티벌이 끝나고 30일 뒤에 자동으로 삭제돼요. 내 일정과 체크한 준비물은 남아 있어요.")
      .festiCoreFont(.baseCaption1Regular)
      .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
      .fixedSize(
        horizontal: false,
        vertical: true
      )
      .padding(
        .horizontal,
        FestiCoreSpacing.paddingP4
      )
  }

  private var autoDownloadBinding: Binding<Bool> {
    Binding(
      get: { store.autoDownloadOnWiFi },
      set: { enabled in
        AnalyticsScreen.packDetail.trackAction(.changePreference) { send(.autoDownloadToggled(enabled)) }
      }
    )
  }

  @ViewBuilder
  private func packThumbnail(_ pack: FestivalReceivedPack) -> some View {
    if let url = pack.thumbnailURL {
      FCRemoteImage(url: url)
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r8))
        .accessibilityHidden(true)
    } else {
      FCThumbnail(nil).size(44)
    }
  }

  private func infoRow(_ title: String, value: String) -> some View {
    HStack {
      Text(title)
        .festiCoreFont(.baseBodyRegular)
        .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
      Spacer()
      Text(value)
        .festiCoreFont(.baseBodyRegular)
        .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
        .monospacedDigit()
    }
    .padding(.horizontal, FestiCoreSpacing.paddingP16)
    .frame(minHeight: 56)
    .accessibilityElement(children: .combine)
  }

  // MARK: - 공통

  private func card(@ViewBuilder content: () -> some View) -> some View {
    content()
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(FestiCoreSpacing.paddingP16)
      .background(
        FestiCoreSemanticColor.backgroundElevated.color,
        in: RoundedRectangle(cornerRadius: FestiCoreRadius.r16)
      )
  }

  private func cardTitle(_ title: String) -> some View {
    Text(title)
      .festiCoreFont(.baseBodyBold)
      .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
      .accessibilityAddTraits(.isHeader)
  }

  private func cardBody(_ text: String) -> some View {
    Text(text)
      .festiCoreFont(.baseCalloutRegular)
      .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
      .fixedSize(horizontal: false, vertical: true)
  }

  private func footnote(_ text: String) -> some View {
    Text(text)
      .festiCoreFont(.baseFootnoteRegular)
      .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
      .fixedSize(horizontal: false, vertical: true)
      .padding(.horizontal, FestiCoreSpacing.paddingP4)
  }

  private var divider: some View {
    FestiCoreSemanticColor.lineNormal.color
      .frame(height: 1)
      .padding(.leading, FestiCoreSpacing.paddingP16)
  }

  // MARK: - 문구

  private func sectionBody(_ section: FestivalPackDetail.Section) -> String? {
    var lines: [String] = []
    if let station = section.stationName {
      lines.append(section.walkMinutes.map { "가장 가까운 역은 \(station)이에요. 걸어서 \($0)분 정도 걸려요." }
        ?? "가장 가까운 역은 \(station)이에요.")
    }
    if let body = section.body { lines.append(body) }
    return lines.isEmpty ? nil : lines.joined(separator: " ")
  }

  /// ISO 시각이면 축제 시간대(서울)의 24시간 HH:mm으로, 아니면 서버 값 그대로 보인다.
  /// 기기 설정의 12시간제·시간대를 따르면 22:20이 10:20으로 보인다.
  static func timeText(_ value: String?) -> String {
    guard let value else { return "-" }
    return value.isoDate.map { $0.formatted(.time) } ?? value
  }

  private func sourceText(_ source: FestivalPackDetail.Source?) -> String? {
    guard let source else { return nil }
    guard let verifiedAt = source.verifiedAt else { return "출처: \(source.name)" }
    return "출처: \(source.name) · 확인 \(dateText(verifiedAt))"
  }

  /// Figma처럼 "10/16 14:00"으로 쓴다.
  private func dateText(_ date: Date) -> String {
    return date.formatted(.monthDayTime)
  }

  private func packStatus(_ pack: FestivalReceivedPack) -> String {
    if pack.hasUpdate, let latest = pack.latestPackVersion {
      return "새 버전이 있어요 · v\(latest)"
    }
    guard let checkedAt = pack.checkedAt else { return "최신 버전 · v\(pack.packVersion)" }
    return "최신 버전 · \(dateText(checkedAt)) 확인"
  }

  private func versionText(_ pack: FestivalReceivedPack) -> String {
    guard pack.hasUpdate, let latest = pack.latestPackVersion else { return "v\(pack.packVersion)" }
    return "v\(pack.packVersion) (새 버전 v\(latest))"
  }

  private func updateTitle(_ pack: FestivalReceivedPack) -> String {
    if store.isUpdating { return "받는 중…" }
    guard let size = store.changes?.sizeBytes else { return "업데이트 받기" }
    return "업데이트 받기 · \(sizeText(size))"
  }

  private var changeSummary: String? {
    guard let changes = store.changes else { return nil }
    var parts: [String] = []
    if let count = changes.changedSets, count > 0 { parts.append("시간표 \(count)개 변경") }
    if let shuttle = changes.lastShuttleAt {
      parts.append("셔틀 막차 \(Self.timeText(shuttle.before)) → \(Self.timeText(shuttle.after))")
    }
    if let train = changes.lastTrainAt {
      parts.append("막차 \(Self.timeText(train.before)) → \(Self.timeText(train.after))")
    }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  private func sizeText(_ bytes: Int) -> String {
    let megabytes = Double(bytes) / 1_048_576
    return megabytes >= 0.1 ? String(format: "%.1fMB", megabytes) : "\(max(1, bytes / 1024))KB"
  }
}

private extension PackDetailView {
  enum Metric {
    static let addItemSpacing: CGFloat = 10
    static let addItemIconSize: CGFloat = 20
  }
}

#Preview {
  PackDetailView(store: Store(initialState: PackDetailFeature.State(festivalID: "fst_preview", title: "원더리벳 2026")) {
    PackDetailFeature()
  })
}
