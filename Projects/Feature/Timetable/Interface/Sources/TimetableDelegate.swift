//
//  TimetableDelegate.swift
//  TimetableInterface
//
//  Created by FestiCore on 10/31/26.
//

import ComposableArchitecture

@CasePathable
public enum TimetableDelegate: Equatable, Sendable {
  case showChanges
  case retry
  case search
  case requestNotification
  /// 잠금화면 안내의 "잠금화면 설정 보기". 부모가 마이의 잠금화면 설정(S13 C)을 연다.
  case lockScreenSettingsRequested
  case scheduleSaved(festivalID: String, setIDs: Set<String>)
}
