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

  public init() {}

  @ObservableState
  public struct State: Equatable {
    public let zones: [BearerZone]
    public let selectedZoneID: String?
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
    }

    var trimmedLabel: String {
      return label.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var canSubmitLabel: Bool {
      return (1...BearerZonePickerFeature.labelLimit).contains(trimmedLabel.count)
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
    case zoneTapped(String)
    case labelChanged(String)
    case labelSubmitted
  }

  // MARK: - DelegateAction

  @CasePathable
  public enum DelegateAction: Equatable {
    case picked(BearerZoneSpot)
  }

  public var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case .view(.zoneTapped(let zoneID)):
        return .send(.delegate(.picked(.zone(zoneID))))

      case .view(.labelChanged(let text)):
        state.label = String(text.prefix(Self.labelLimit))
        return .none

      case .view(.labelSubmitted):
        guard state.canSubmitLabel else { return .none }
        return .send(.delegate(.picked(.label(state.trimmedLabel))))

      case .delegate:
        return .none
      }
    }
  }
}
