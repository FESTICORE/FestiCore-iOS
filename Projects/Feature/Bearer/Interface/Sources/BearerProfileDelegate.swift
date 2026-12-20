//
//  BearerProfileDelegate.swift
//  BearerInterface
//
//  Created by FestiCore on 11/3/26.
//

import ComposableArchitecture

/// 깃발 프로필 화면이 부모에게 알리는 결과
@CasePathable
public enum BearerProfileDelegate: Equatable, Sendable {
  /// 저장 완료 화면에서 완료를 눌렀다.
  case finished(flagID: String)
  case closeRequested
  /// '오늘 계획'을 눌렀다. 부모가 내 일정(공연 고르기)을 연다.
  case planRequested(festivalID: String)
  /// 원래 기수가 깃발을 지웠다. 부모가 화면을 닫고 내 깃발 목록을 다시 읽는다.
  case deleted(flagID: String)
}
