//
//  BearerFestivalAddView.swift
//  Bearer
//
//  Created by FestiCore on 12/22/26.
//

import BearerDomainInterface
import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreDesignKit
import SwiftUI

/// Figma S10 F-2 "참여할 페스티벌 추가" 시트
@ViewAction(for: BearerFestivalAddFeature.self)
public struct BearerFestivalAddView: View {
  public let store: StoreOf<BearerFestivalAddFeature>

  public init(store: StoreOf<BearerFestivalAddFeature>) {
    self.store = store
  }

  public var body: some View {
    VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.paddingP8
    ) {
      Text("참여할 페스티벌 추가")
        .festiCoreFont(.baseHeadlineBold)
        .festiCoreLineBox(.baseHeadlineBold)
        .foregroundStyle(FestiCoreSemanticColor.labelStrong.color)
        .accessibilityAddTraits(.isHeader)
      if store.isLoading {
        FCSkeletonView(.round()).frame(height: 56)
      } else if store.options.isEmpty {
        Text("추가할 페스티벌이 없어요.")
          .festiCoreFont(.baseBodyRegular)
          .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
          .frame(minHeight: 56)
      } else {
        VStack(spacing: .zero) {
          ForEach(store.options) { option in
            row(option)
          }
        }
      }
      Text("예매함에 담은 페스티벌만 보여요. 추가하면 그 페스티벌 깃발 목록에 이 깃발이 떠요.")
        .festiCoreFont(.baseCaption1Regular)
        .festiCoreLineBox(.baseCaption1Regular)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
      if let message = store.errorMessage {
        Text(message)
          .festiCoreFont(.baseFootnoteRegular)
          .foregroundStyle(FestiCoreSemanticColor.statusNegative.color)
      }
      FCPrimaryButton(
        store.selectedIDs.isEmpty ? "추가하기" : "추가하기 (\(store.selectedIDs.count))",
        isEnabled: store.canAdd
      ) {
        AnalyticsScreen.bearerProfile.trackAction(.add) { send(.addTapped) }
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
    // 저장 중에 닫으면 결과를 잃는다.
    .fcSheetDismissDisabled(store.isSaving)
    .onAppear { send(.onAppear) }
  }
}

private extension BearerFestivalAddView {
  func row(_ option: BearerFestivalOption) -> some View {
    let isSelected = store.selectedIDs.contains(option.id)
    return Button { AnalyticsScreen.bearerProfile.trackAction(.selectFestival) { send(.festivalTapped(option.id)) } } label: {
      HStack {
        Text(option.title)
          .festiCoreFont(.baseBodyRegular)
          .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
          .lineLimit(1)
        Spacer()
        if isSelected {
          Image(asset: .check)
            .resizable()
            .frame(
              width: 20,
              height: 20
            )
            .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
            .accessibilityHidden(true)
        }
      }
      .frame(minHeight: 56)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}
