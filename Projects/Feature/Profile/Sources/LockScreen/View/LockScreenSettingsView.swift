//
//  LockScreenSettingsView.swift
//  Profile
//

import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreDesignKit
import FestiCoreSharedUI
import SwiftUI

@ViewAction(for: LockScreenSettingsFeature.self)
public struct LockScreenSettingsView: View {
  @Environment(\.scenePhase) private var scenePhase
  @Bindable public var store: StoreOf<LockScreenSettingsFeature>

  public init(store: StoreOf<LockScreenSettingsFeature>) {
    self.store = store
  }

  public var body: some View {
    VStack(spacing: .zero) {
      FCTopBar(.back, title: "잠금화면")
        .onBack { AnalyticsScreen.lockScreenSettings.trackAction(.back) { send(.backTapped) } }

      ScrollView {
        VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP24) {
          autoStartGroup
          nowGroup
          if store.hasSession {
            pinnedFlagGroup
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(
          .horizontal,
          FestiCoreSpacing.paddingP20
        )
        .padding(
          .top,
          FestiCoreSpacing.paddingP20
        )
      }
      .fcScrollBottomInset()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(FestiCoreSemanticColor.backgroundNormal.color)
    .onAppear { send(.onAppear) }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { send(.onAppear) }
    }
    .fcModal(
      $store.scope(
        state: \.destination?.flagPicker,
        action: \.destination.flagPicker
      ),
      height: .fraction(0.6)
    ) { pickerStore in
      PinnedFlagPickerView(store: pickerStore)
    }
    .overlay {
      Color.clear
        .fcAlert(
          $store.scope(
            state: \.destination?.alert,
            action: \.destination.alert
          ),
          dismissesOnDimTap: true,
          textAlignment: .center
        )
    }
    .festiAnalyticsScreen(.lockScreenSettings)
  }
}

private extension LockScreenSettingsView {
  /// Figma S13-C Live Activity 그룹: 제목 Footnote/Bold, 카드 r16, 각주 Footnote/Regular
  var autoStartGroup: some View {
    return VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.paddingP8
    ) {
      Text("Live Activity")
        .festiCoreFont(.baseFootnoteBold)
        .festiCoreLineBox(.baseFootnoteBold)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        .padding(
          .horizontal,
          FestiCoreSpacing.paddingP4
        )
      FCListRow(
        "당일 자동 시작",
        isOn: autoStartBinding
      )
      .background(
        FestiCoreSemanticColor.backgroundElevated.color,
        in: RoundedRectangle(cornerRadius: FestiCoreRadius.r16)
      )
      Text("페스티벌 당일, 팩을 받은 페스티벌에 내 일정이 있으면 잠금화면에 지금 무대와 다음 일정까지 남은 시간이 자동으로 떠요.")
        .festiCoreFont(.baseFootnoteRegular)
        .festiCoreLineBox(.baseFootnoteRegular)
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
  }

  /// Figma S13-C 깃발 그룹: Live Activity 그룹과 같은 제목·카드·각주 스타일
  var pinnedFlagGroup: some View {
    return VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.paddingP8
    ) {
      Text("깃발")
        .festiCoreFont(.baseFootnoteBold)
        .festiCoreLineBox(.baseFootnoteBold)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        .padding(
          .horizontal,
          FestiCoreSpacing.paddingP4
        )
      FCListRow("잠금화면에 보일 깃발") { AnalyticsScreen.lockScreenSettings.trackAction(.openPinnedFlag) { send(.pinnedFlagTapped) } }
        .value(pinnedFlagValue)
        .background(
          FestiCoreSemanticColor.backgroundElevated.color,
          in: RoundedRectangle(cornerRadius: FestiCoreRadius.r16)
        )
        .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r16))
        .disabled(store.isSavingPinnedFlag)
      Text("팔로우한 깃발 중 1개만 보여요. 고르지 않으면 가장 최근에 팔로우한 깃발이 보여요.")
        .festiCoreFont(.baseFootnoteRegular)
        .festiCoreLineBox(.baseFootnoteRegular)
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
  }

  /// 줄 오른쪽 현재 값. 읽는 중이면 비워 둔다.
  var pinnedFlagValue: String? {
    if store.isSavingPinnedFlag { return "저장하는 중" }
    switch store.pinnedFlag {
    case .loading: return nil
    case .failed: return "불러오지 못했어요"
    case .loaded(nil): return "고르지 않음"
    case let .loaded(flag?): return flag.name
    }
  }

  var autoStartBinding: Binding<Bool> {
    return Binding(
      get: { store.isAutoStartOn },
      set: { enabled in
        AnalyticsScreen.lockScreenSettings.trackAction(.changePreference) { send(.autoStartToggled(enabled)) }
      }
    )
  }

  /// Figma S13 C 시안 1·2: 지금 실제로 떠 있는 라이브 활동
  var nowGroup: some View {
    return VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.paddingP8
    ) {
      Text("지금 잠금화면")
        .festiCoreFont(.baseFootnoteBold)
        .festiCoreLineBox(.baseFootnoteBold)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        .padding(
          .horizontal,
          FestiCoreSpacing.paddingP4
        )
      VStack(spacing: .zero) {
        if store.isLoading {
          FCSkeletonView(.round())
            .frame(height: 56)
            .accessibilityLabel("라이브 활동을 불러오는 중")
        } else if store.activities.isEmpty {
          statusRow(
            "표시 중인 페스티벌",
            value: "없음"
          )
        } else {
          ForEach(
            store.activities,
            id: \.id
          ) { activity in
            statusRow(
              activity.festivalName.isEmpty ? "페스티벌" : activity.festivalName,
              value: "표시 중"
            )
          }
          Button { AnalyticsScreen.lockScreenSettings.trackAction(.stop) { send(.stopAllTapped) } } label: {
            Text("잠금화면에서 끄기")
              .festiCoreFont(.baseBodyRegular)
              .foregroundStyle(FestiCoreSemanticColor.statusNegative.color)
              .frame(
                maxWidth: .infinity,
                minHeight: 56,
                alignment: .leading
              )
              .padding(
                .horizontal,
                FestiCoreSpacing.paddingP16
              )
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .disabled(store.isStopping)
        }
        FCListRow("iOS 설정 열기") { AnalyticsScreen.lockScreenSettings.trackAction(.openSystemSettings) { send(.openSystemSettingsTapped) } }
      }
      .background(FestiCoreSemanticColor.backgroundElevated.color)
      .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r16))
      Text(store.activities.isEmpty
        ? "당일인데도 뜨지 않으면 iOS 설정 > FESTICORE에서 실시간 현황이 켜져 있는지 확인해 주세요."
        : "끄면 오늘은 앱이 다시 띄우지 않아요. 원격 알림으로는 다시 뜰 수 있어요.")
        .festiCoreFont(.baseFootnoteRegular)
        .festiCoreLineBox(.baseFootnoteRegular)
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
  }

  func statusRow(
    _ title: String,
    value: String
  ) -> some View {
    return HStack {
      Text(title)
        .festiCoreFont(.baseBodyRegular)
        .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
        .lineLimit(1)
      Spacer()
      Text(value)
        .festiCoreFont(.baseBodyRegular)
        .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
    }
    .padding(
      .horizontal,
      FestiCoreSpacing.paddingP16
    )
    .frame(minHeight: 56)
    .accessibilityElement(children: .combine)
  }
}
