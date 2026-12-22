//
//  BearerError+FestivalMessage.swift
//  Bearer
//
//  Created by FestiCore on 12/22/26.
//

import BearerDomainInterface

extension BearerError {
  /// 어느 페스티벌 때문인지 알려 준 오류면 그 페스티벌 ID
  var festivalID: String? {
    switch self {
    case let .atFestival(_, festivalID):
      return festivalID
    default:
      return nil
    }
  }

  /// 페스티벌 안내를 벗긴 원래 오류
  var cause: BearerError {
    switch self {
    case let .atFestival(error, _):
      return error
    default:
      return self
    }
  }

  /// 페스티벌 등록·추가·제거 실패 안내. 이름을 알면 어느 페스티벌인지 함께 알린다.
  func festivalMessage(name: String?) -> String {
    let festival = name.map { "'\($0)' 페스티벌" } ?? "선택한 페스티벌"
    switch cause {
    case .festivalEnded: return "\(festival)은 이미 끝나서 참여할 수 없어요."
    case .notFound: return "\(festival)은 지금 깃발을 만들 수 없어요."
    case .bearerLimit: return "\(festival)에는 이미 내 깃발이 있어요."
    case .nameTaken: return "\(festival)에 같은 이름의 깃발이 있어요."
    case .bearerModeOff: return "마이에서 기수 모드를 켠 뒤 다시 시도해 주세요."
    case .lastFestival: return "마지막 페스티벌은 뺄 수 없어요. 깃발 삭제를 이용해 주세요."
    case .flagHidden: return "숨김 처리된 페스티벌은 뺄 수 없어요."
    case .notOwner: return "처음 깃발을 만든 기수만 바꿀 수 있어요."
    case .offline: return "인터넷에 연결되지 않았어요. 연결 후 다시 눌러 주세요"
    default: return "처리하지 못했어요. 잠시 후 다시 시도해 주세요."
    }
  }
}
