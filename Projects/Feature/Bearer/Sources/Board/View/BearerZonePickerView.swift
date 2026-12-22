//
//  BearerZonePickerView.swift
//  Bearer
//
//  Created by FestiCore on 11/3/26.
//

import BearerDomainInterface
import FestiCoreAnalyticsInterface
import ComposableArchitecture
import FestiCoreDesignKit
import SwiftUI

/// Figma S09 B 존 고르기 시트
@ViewAction(for: BearerZonePickerFeature.self)
public struct BearerZonePickerView: View {
  public let store: StoreOf<BearerZonePickerFeature>

  public init(store: StoreOf<BearerZonePickerFeature>) {
    self.store = store
  }

  public var body: some View {
    VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.paddingP16
    ) {
      header
      if !store.zones.isEmpty {
        FCSegmented(
          selection: tabBinding,
          items: ["존 고르기", "직접 입력"]
        )
      }
      switch store.tab {
      case .zone:
        zoneGrid
      case .input:
        labelField
      }
      FCPrimaryButton(
        "이 위치로 올리기",
        isEnabled: store.spot != nil
      ) {
        AnalyticsScreen.bearerZonePicker.trackAction(.submit) { send(.submitTapped) }
      }
    }
    // 시트가 손잡이 아래 16pt를 두므로 위 여백은 넣지 않는다.
    .padding(
      .horizontal,
      FestiCoreSpacing.paddingP16
    )
    .padding(
      .bottom,
      FestiCoreSpacing.paddingP16
    )
    .festiAnalyticsScreen(.bearerZonePicker)
  }
}

private extension BearerZonePickerView {
  var header: some View {
    return VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.marginM4
    ) {
      Text("지금 어느 존에 있나요?")
        .festiCoreFont(.baseTitle2Bold)
        .festiCoreLineBox(.baseTitle2Bold)
        .foregroundStyle(FestiCoreSemanticColor.labelStrong.color)
      Text("고른 뒤 '이 위치로 올리기'를 누르면 팔로워에게 알림이 가요")
        .festiCoreFont(.baseFootnoteRegular)
        .festiCoreLineBox(.baseFootnoteRegular)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
    }
  }

  var tabBinding: Binding<Int> {
    return Binding(
      get: { store.tab.rawValue },
      set: { send(.tabSelected(BearerZonePickerFeature.Tab(rawValue: $0) ?? .zone)) }
    )
  }

  var labelField: some View {
    return FCTextField(
      text: Binding(
        get: { store.label },
        set: { send(.labelChanged($0)) }
      ),
      placeholder: "예) 2층 매점 앞"
    )
    .label("직접 입력")
    .maxLength(BearerZonePickerFeature.labelLimit)
    .helper("팔로워에게 이 문구 그대로 보여요")
  }

  // 시트는 내용 높이를 따르고, 존이 많으면 최대 높이 안에서 스크롤한다.
  var zoneGrid: some View {
    return ScrollView {
      LazyVGrid(
        columns: Array(
          repeating: GridItem(
            .flexible(),
            spacing: FestiCoreSpacing.marginM12
          ),
          count: 2
        ),
        spacing: FestiCoreSpacing.marginM12
      ) {
        ForEach(store.zones) { zone in
          FCChoiceTile(
            zone.name,
            icon: .locationDot16
          ) {
            AnalyticsScreen.bearerZonePicker.trackAction(.select) { send(.zoneTapped(zone.id)) }
          }
          .isSelected(zone.id == store.selectedZoneID)
        }
      }
    }
    .scrollBounceBehavior(.basedOnSize)
    .frame(height: gridHeight)
  }

  var gridHeight: CGFloat {
    let rows = CGFloat((store.zones.count + 1) / 2)
    let gaps = max(
      0,
      rows - 1
    )
    let content = rows * Metric.tileHeight + gaps * FestiCoreSpacing.marginM12
    return min(
      content,
      Metric.maxGridHeight
    )
  }

  enum Metric {
    static let tileHeight: CGFloat = 44
    static let maxGridHeight: CGFloat = 420
  }
}

#Preview {
  BearerZonePickerView(store: .init(initialState: BearerZonePickerFeature.State(
    zones: [],
    selectedZoneID: nil
  )) {
    BearerZonePickerFeature()
  })
}
