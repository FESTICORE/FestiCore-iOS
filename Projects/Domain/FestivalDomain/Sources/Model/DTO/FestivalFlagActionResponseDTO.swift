//
//  FestivalFlagActionResponseDTO.swift
//  FestivalDomain
//
//  Created by FestiCore on 11/8/26.
//

import FestiCoreNetworkInterface
import Foundation

typealias FestivalFlagReportResponseDTO = BaseResponseDTO<FestivalFlagReportDataDTO>

/// `POST flags/:flagId/report` 응답 data
struct FestivalFlagReportDataDTO: Decodable, Sendable {
  let reportId: String
}

typealias FestivalPinnedFlagResponseDTO = BaseResponseDTO<FestivalPinnedFlagDataDTO>

/// `PUT me/pinned-flag` 응답 data. 해제했으면 pinnedFlagId가 null이다.
struct FestivalPinnedFlagDataDTO: Decodable, Sendable {
  let pinnedFlagId: String?

  private enum CodingKeys: String, CodingKey {
    case pinnedFlagId
  }

  /// 키가 빠진 응답은 해제와 구분할 수 없어 형식 오류로 막는다.
  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    guard container.contains(.pinnedFlagId) else {
      throw DecodingError.keyNotFound(
        CodingKeys.pinnedFlagId,
        .init(
          codingPath: container.codingPath,
          debugDescription: "pinnedFlagId가 없습니다."
        )
      )
    }
    pinnedFlagId = try container.decodeIfPresent(
      String.self,
      forKey: .pinnedFlagId
    )
  }
}

typealias FestivalFlagBlockResponseDTO = BaseResponseDTO<FestivalFlagBlockDataDTO>

/// `POST flags/:flagId/block` 응답 data
struct FestivalFlagBlockDataDTO: Decodable, Sendable {
  let flagId: String
  let blockedFlagIds: [String]
}

typealias FestivalBlockedFlagsResponseDTO = BaseResponseDTO<FestivalBlockedFlagsDataDTO>

/// `GET flags/blocked` 응답 data
struct FestivalBlockedFlagsDataDTO: Decodable, Sendable {
  let flagIds: [String]
}

/// `GET flags/blocked/list` 응답 data
struct FestivalBlockedListDataDTO: Decodable, Sendable {
  struct Flag: Decodable, Sendable {
    let flagId: String
    let name: String
  }

  struct CrewMember: Decodable, Sendable {
    let userId: String
    let nickname: String
  }

  let flags: [Flag]
  let crewMembers: [CrewMember]
}
