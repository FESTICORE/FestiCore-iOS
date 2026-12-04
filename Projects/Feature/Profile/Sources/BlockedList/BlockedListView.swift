//
//  BlockedListView.swift
//  Profile
//
//  Created by FestiCore on 12/1/26.
//

import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreDesignKit
import FestiCoreSharedUI
import FestivalDomainInterface
import SwiftUI

@ViewAction(for: BlockedListFeature.self)
public struct BlockedListView: View {
  @Bindable public var store: StoreOf<BlockedListFeature>

  public init(store: StoreOf<BlockedListFeature>) {
    self.store = store
  }

  public var body: some View {
    VStack(spacing: .zero) {
      FCTopBar(
        .back,
        title: "차단 목록"
      )
      .onBack { AnalyticsScreen.blockedList.trackAction(.back) { send(.backTapped) } }
      content
    }
    .frame(
      maxWidth: .infinity,
      maxHeight: .infinity,
      alignment: .top
    )
    .background(FestiCoreSemanticColor.backgroundNormal.color)
    .festiAnalyticsScreen(.blockedList)
    .onAppear { send(.onAppear) }
  }
}

private extension BlockedListView {
  @ViewBuilder
  var content: some View {
    switch store.load {
    case .idle, .loading:
      FCSkeletonView(.round(cornerRadius: FestiCoreRadius.r16))
        .frame(height: 64)
        .padding(FestiCoreSpacing.paddingP16)
        .accessibilityLabel("차단 목록을 불러오는 중")
    case .failed:
      VStack(spacing: FestiCoreSpacing.paddingP12) {
        Text("차단 목록을 불러오지 못했어요")
          .festiCoreFont(.baseBodyBold)
          .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
        FCButton("다시 시도") { AnalyticsScreen.blockedList.trackAction(.retry) { send(.retryTapped) } }
          .style(.secondary)
          .size(.medium)
      }
      .frame(
        maxWidth: .infinity,
        maxHeight: .infinity
      )
    case let .loaded(list) where list.flags.isEmpty && list.crewMembers.isEmpty:
      emptyState
    case let .loaded(list):
      populatedList(list)
    }
  }

  var emptyState: some View {
    return VStack(spacing: FestiCoreSpacing.paddingP8) {
      Text("차단한 깃발이나 크루원이 없어요")
        .festiCoreFont(.baseHeadlineBold)
        .festiCoreLineBox(.baseHeadlineBold)
        .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
      Text("차단하면 여기에서 다시 풀 수 있어요")
        .festiCoreFont(.baseFootnoteRegular)
        .festiCoreLineBox(.baseFootnoteRegular)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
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

  func populatedList(_ list: FestivalBlockedList) -> some View {
    return ScrollView {
      VStack(
        alignment: .leading,
        spacing: FestiCoreSpacing.paddingP24
      ) {
        if !list.flags.isEmpty {
          section(
            "깃발",
            targets: list.flags.map(BlockedListFeature.Target.flag)
          )
        }
        if !list.crewMembers.isEmpty {
          section(
            "크루원",
            targets: list.crewMembers.map(BlockedListFeature.Target.crewMember)
          )
        }
        Text("차단을 풀면 다시 보여요. 끊긴 팔로우는 직접 다시 눌러야 해요.")
          .festiCoreFont(.baseFootnoteRegular)
          .festiCoreLineBox(.baseFootnoteRegular)
          .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)

        if store.showsUnblockFailure {
          Text("차단을 풀지 못했어요. 다시 시도해 주세요.")
            .festiCoreFont(.baseFootnoteRegular)
            .foregroundStyle(FestiCoreSemanticColor.statusNegative.color)
        }
      }
      .padding(FestiCoreSpacing.paddingP16)
    }
    .scrollIndicators(.hidden)
    .fcScrollBottomInset()
  }

  func section(
    _ title: String,
    targets: [BlockedListFeature.Target]
  ) -> some View {
    return VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.paddingP8
    ) {
      Text(title)
        .festiCoreFont(.baseFootnoteBold)
        .festiCoreLineBox(.baseFootnoteBold)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        .padding(
          .horizontal,
          FestiCoreSpacing.paddingP4
        )

      VStack(spacing: .zero) {
        ForEach(
          targets.indices,
          id: \.self
        ) { index in
          if index > targets.startIndex {
            FestiCoreSemanticColor.lineNormal.color.frame(height: 1)
          }
          row(targets[index])
        }
      }
      .background(
        FestiCoreSemanticColor.backgroundElevated.color,
        in: RoundedRectangle(cornerRadius: FestiCoreRadius.r16)
      )
    }
  }

  func row(_ target: BlockedListFeature.Target) -> some View {
    return HStack(spacing: FestiCoreSpacing.paddingP12) {
      Text(target.name)
        .festiCoreFont(.baseCalloutBold)
        .festiCoreLineBox(.baseCalloutBold)
        .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
      Spacer()
      FCButton("차단 해제") { AnalyticsScreen.blockedList.trackAction(.unblock) { send(.unblockTapped(target)) } }
        .style(.secondary)
        .size(.medium)
        .isEnabled(store.pendingUnblock == nil)
        .accessibilityLabel("\(target.name) 차단 해제")
    }
    .padding(
      .horizontal,
      FestiCoreSpacing.paddingP16
    )
    .padding(
      .vertical,
      FestiCoreSpacing.paddingP12
    )
  }
}
