//
//  BearerZonePickerFeature.swift
//  Bearer
//
//  Created by FestiCore on 11/3/26.
//

import BearerDomainInterface
import ComposableArchitecture

/// Figma S09 B 존 고르기 시트
@Reducer
public struct BearerZonePickerFeature {
  /// 직접 입력은 서버 규칙과 같이 앞뒤 공백을 지운 뒤 20자까지 받는다.
  public static let labelLimit = 20

  /// 위쪽 전환(Figma S09 B · B-1)
  public enum Tab: Int, CaseIterable, Sendable {
    case zone
    case input
  }

  public init() {}

  @ObservableState
  public struct State: Equatable {
    public let zones: [BearerZone]
    /// 고르기만 한 존. "이 위치로 올리기"를 눌러야 올라간다.
    public var selectedZoneID: String?
    public var tab: Tab
    /// 직접 입력 칸. 직접 쓴 위치로 올린 상태면 그 값으로 채운다.
    public var label: String

    public init(
      zones: [BearerZone],
      selectedZoneID: String?,
      label: String? = nil
    ) {
      self.zones = zones
      self.selectedZoneID = selectedZoneID
      self.label = label ?? ""
      self.tab = label != nil || zones.isEmpty ? .input : .zone
    }

    var trimmedLabel: String {
      return label.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 지금 탭에서 고른 위치. 없으면 올릴 수 없다.
    public var spot: BearerZoneSpot? {
      switch tab {
      case .zone:
        return selectedZoneID.map(BearerZoneSpot.zone)
      case .input:
        guard (1...BearerZonePickerFeature.labelLimit).contains(trimmedLabel.count) else { return nil }
        return .label(trimmedLabel)
      }
    }
  }

  @CasePathable
  public enum Action: ViewAction, Equatable {
    case view(View)
    case delegate(DelegateAction)
  }

  // MARK: - ViewAction

  @CasePathable
  public enum View: Equatable {
    case tabSelected(Tab)
    case zoneTapped(String)
    case labelChanged(String)
    case submitTapped
  }

  // MARK: - DelegateAction

  @CasePathable
  public enum DelegateAction: Equatable {
    case picked(BearerZoneSpot)
  }

  public var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case .view(.tabSelected(let tab)):
        state.tab = tab
        return .none

      case .view(.zoneTapped(let zoneID)):
        state.selectedZoneID = zoneID
        return .none

      case .view(.labelChanged(let text)):
        state.label = String(text.prefix(Self.labelLimit))
        return .none

      case .view(.submitTapped):
        guard let spot = state.spot else { return .none }
        return .send(.delegate(.picked(spot)))

      case .delegate:
        return .none
      }
    }
  }
}
