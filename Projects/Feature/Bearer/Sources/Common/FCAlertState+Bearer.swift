//
//  FCAlertState+Bearer.swift
//  Bearer
//
//  Created by FestiCore on 11/3/26.
//

import FestiCoreSharedUI

/// 기수 화면에서만 쓰는 확인 팝업 문구
extension FCAlertState where Action == FCAlertAction {
  /// 공동 기수 초대 코드 안내
  static func coBearerInvite(code: String) -> FCAlertState<FCAlertAction> {
    return .alert(
      title: "공동 기수 초대 코드",
      message: "\(code)\n24시간 안에 함께할 기수가 기수 인증 코드에 입력하면 돼요.",
      confirmTitle: "확인",
      cancelTitle: "닫기"
    )
  }

  /// 공동 기수 초대 실패
  static func coBearerInviteFailed(message: String) -> FCAlertState<FCAlertAction> {
    .alert(title: "초대하지 못했어요", message: message, confirmTitle: "확인", cancelTitle: "닫기")
  }

  /// 원래 기수의 깃발 삭제 확인. 깃발 상세와 같은 문구다.
  static func bearerDeleteFlag(
    name: String,
    followerCount: Int
  ) -> FCAlertState<FCAlertAction> {
    return .alert(
      title: "\(name) 깃발을 삭제할까요?",
      message: "팔로워 \(followerCount.formatted())명과 오늘 계획이 함께 사라지고\n되돌릴 수 없어요.",
      confirmTitle: "삭제",
      style: .destructiveConfirmation
    )
  }

  /// 깃발 삭제 실패
  /// 참여 페스티벌 하나 빼기 확인
  static func bearerRemoveFestival(name: String) -> FCAlertState<FCAlertAction> {
    return .alert(
      title: "'\(name)' 페스티벌에서 뺄까요?",
      message: "그 페스티벌의 팔로워와 계획이 함께 사라지고 되돌릴 수 없어요.",
      confirmTitle: "빼기",
      style: .destructiveConfirmation
    )
  }

  static func bearerFestivalFailed(message: String) -> FCAlertState<FCAlertAction> {
    return .alert(
      title: "바꾸지 못했어요",
      message: message,
      confirmTitle: "확인",
      cancelTitle: "닫기"
    )
  }

  static func bearerDeleteFlagFailed(message: String) -> FCAlertState<FCAlertAction> {
    return .alert(
      title: "깃발을 지우지 못했어요",
      message: message,
      confirmTitle: "확인",
      cancelTitle: "닫기"
    )
  }

  /// 코드 없는 등록에서 같은 페스티벌에 같은 깃발 이름이 있을 때(409 FLAG_NAME_TAKEN)
  static func bearerNameTaken() -> FCAlertState<FCAlertAction> {
    return .alert(
      title: "이미 있는 깃발 이름이에요",
      message: "이 페스티벌에서 하나뿐인 이름이어야 해요. 다른 이름을 지어 주세요.",
      confirmTitle: "확인",
      cancelTitle: "닫기"
    )
  }

  /// 이 페스티벌에 이미 내 깃발이 있을 때(409 BEARER_LIMIT)
  static func bearerLimit(festivalName: String?) -> FCAlertState<FCAlertAction> {
    return .alert(
      title: "이미 이 페스티벌의 기수예요",
      message: "\(festivalName ?? "이 페스티벌")에는 깃발을 하나만 만들 수 있어요. 마이의 내 깃발에서 확인해 주세요.",
      confirmTitle: "확인",
      cancelTitle: "닫기"
    )
  }

  /// 깃발 상세 메뉴의 다른 페스티벌로 옮기기 확인. 이전 페스티벌에 묶인 값은 서버가 비운다.
  static func bearerFestivalTransfer(festivalName: String) -> FCAlertState<FCAlertAction> {
    return .alert(
      title: "다른 페스티벌로 옮길까요?",
      message: "\(festivalName)\n계획·주로 있는 존·현장 상태가 초기화돼요. 이름·사진·팔로워는 그대로예요.",
      confirmTitle: "옮기기",
      cancelTitle: "취소"
    )
  }

  /// 기수 보드 오늘 종료 확인
  static func bearerEndToday() -> FCAlertState<FCAlertAction> {
    return .alert(
      title: "오늘 깃발을 내릴까요?",
      message: "팔로워 화면에 '오늘 종료'로 보여요. 오늘 한 번 더 시작할 수 있어요.",
      confirmTitle: "깃발 내리기",
      cancelTitle: "닫기",
      style: .inverseConfirmation
    )
  }

  /// 보내지 못한 변경이 남은 채로 기수 보드를 닫을 때
  static func bearerClosePending(count: Int) -> FCAlertState<FCAlertAction> {
    return .alert(
      title: "아직 보내지 못한 변경이 \(count)건 있어요",
      message: "닫아도 이 기기에 남겨 두고 연결되면 자동으로 보내요.",
      confirmTitle: "닫기",
      cancelTitle: "계속 보기"
    )
  }
}
