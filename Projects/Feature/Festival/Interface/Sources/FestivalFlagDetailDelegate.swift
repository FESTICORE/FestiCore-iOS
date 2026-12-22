//
//  FestivalFlagDetailDelegate.swift
//  FestivalInterface
//
//  Created by FestiCore on 11/7/26.
//

import ComposableArchitecture

/// 깃발 상세 화면이 부모에게 알리는 결과.
@CasePathable
public enum FestivalFlagDetailDelegate: Equatable, Sendable {
  /// 상단 뒤로 가기. 부모가 상세 경로를 닫는다.
  case backRequested
  case blockedListRequested
  /// 비로그인 팔로우. 부모가 로그인 시트를 띄운다.
  case loginRequested
  /// 약관 동의가 필요한 팔로우·신고·대표 깃발 지정. 부모가 약관 화면을 띄운다.
  case termsAcceptanceRequested
  /// 비로그인 신고·대표 깃발 지정. 부모가 일반 로그인 시트를 띄운다.
  case reportLoginRequested
  /// 상세의 기수를 차단했다. 부모가 상세를 닫고 차단 결과를 목록에 반영한다.
  case blocked(flagIDs: Set<String>, flagName: String?)
  /// 원래 기수가 깃발을 지웠다. 부모가 상세를 닫고 깃발 목록·내 깃발을 다시 불러온다.
  case deleted(flagID: String)
  /// '다른 페스티벌로 옮기기'. 부모가 기수의 페스티벌 고르기 화면을 띄운다.
  case festivalTransferRequested(
    flagID: String,
    festivalID: String
  )
  /// 내 깃발의 '기수 보드'. 부모가 기수 보드를 띄운다.
  case bearerBoardRequested(
    festivalID: String,
    flagID: String,
    opensZonePicker: Bool = false
  )
  /// 내 깃발 "참여 페스티벌" 줄. 부모가 그 페스티벌의 깃발 상세를 연다.
  case festivalFlagRequested(
    flagID: String,
    festivalID: String
  )
  /// 내 깃발 ⋯ 메뉴의 "깃발 프로필 수정". 부모가 마이의 깃발 프로필 수정을 연다.
  case profileEditRequested(
    festivalID: String,
    flagID: String,
    isOwner: Bool
  )
  /// 상세에서 팔로우를 바꿨다. 부모가 깃발 목록 카드에 같은 값을 반영한다.
  case followChanged(
    flagID: String,
    isFollowing: Bool,
    followerCount: Int
  )
}
