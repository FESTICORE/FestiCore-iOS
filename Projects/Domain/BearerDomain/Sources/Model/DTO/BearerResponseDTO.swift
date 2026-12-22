//
//  BearerResponseDTO.swift
//  BearerDomain
//
//  Created by FestiCore on 11/3/26.
//

import FestiCoreNetworkInterface
import Foundation

typealias BearerBoardResponseDTO = BaseResponseDTO<BearerBoardDataDTO>
typealias BearerClaimResponseDTO = BaseResponseDTO<BearerClaimDataDTO>
typealias BearerProfileResponseDTO = BaseResponseDTO<BearerFlagProfileDTO>
typealias BearerFestivalsResponseDTO = BaseResponseDTO<BearerFestivalsDataDTO>
typealias BearerStatusResponseDTO = BaseResponseDTO<BearerFlagStatusDTO>
typealias BearerPhotoResponseDTO = BaseResponseDTO<BearerPhotoDataDTO>
typealias BearerInviteResponseDTO = BaseResponseDTO<BearerInviteDataDTO>
typealias BearerFlagsResponseDTO = BaseResponseDTO<BearerFlagsDataDTO>
typealias BearerPinnedFlagResponseDTO = BaseResponseDTO<BearerPinnedFlagDataDTO>
typealias BearerFollowsResponseDTO = BaseResponseDTO<BearerFollowsDataDTO>
typealias BearerFollowedFlagDetailResponseDTO = BaseResponseDTO<BearerFollowedFlagDetailDTO>
typealias BearerFestivalTransferResponseDTO = BaseResponseDTO<BearerFestivalTransferDataDTO>

/// `GET me/bearer-flags` data
struct BearerFlagsDataDTO: Decodable, Sendable, Equatable {
  struct Item: Decodable, Sendable, Equatable {
    let flagId: String
    let festivalId: String
    let isOwner: Bool?
    let joinedAt: String?
    let flag: BearerFlagProfileDTO
    let status: BearerFlagStatusDTO?
    let hidden: Bool?
  }

  let items: [Item]
}

/// `GET me/pinned-flag` data. 대표 깃발이 없으면 둘 다 null이다.
struct BearerPinnedFlagDataDTO: Decodable, Sendable, Equatable {
  struct Flag: Decodable, Sendable, Equatable {
    let id: String
    let name: String
    let thumbUrl: String?
    let festivalId: String?
  }

  let pinnedFlagId: String?
  let flag: Flag?
}

/// `GET me/follows` data. 최근 팔로우순이다.
struct BearerFollowsDataDTO: Decodable, Sendable, Equatable {
  struct Item: Decodable, Sendable, Equatable {
    let flagId: String
    let festivalId: String
    let followedAt: String?
  }

  let items: [Item]
}

/// 팔로우 목록에 이름을 붙이려고 `GET flags/:flagId`에서 읽는 값
struct BearerFollowedFlagDetailDTO: Decodable, Sendable, Equatable {
  let id: String
  let name: String
  let thumbUrl: String?
}

struct BearerFlagProfileDTO: Decodable, Sendable, Equatable {
  let id: String
  let name: String
  let thumbUrl: String?
  let photoUrl: String?
  let tags: [String]?
  let bio: String?
  let followerCount: Int?
  let planVisible: Bool?
  let plan: [String]?
  let homeZoneId: String?
  var groupId: String? = nil
  var groupFollowerCount: Int? = nil
  var festivals: [BearerFlagFestivalDTO]? = nil
}

struct BearerFlagFestivalDTO: Decodable, Sendable, Equatable {
  let festivalId: String
  let flagId: String
  let name: String
  let startDate: String?
  let endDate: String?
}

/// `POST flags/:flagId/festivals` data
struct BearerFestivalsDataDTO: Decodable, Sendable, Equatable {
  let groupId: String?
  let festivals: [BearerFlagFestivalDTO]
}

struct BearerFlagStatusDTO: Decodable, Sendable, Equatable {
  let flagId: String
  let status: String
  let zoneId: String?
  /// 직접 쓴 위치. 아직 보내지 않는 서버도 있다.
  let zoneLabel: String?
  let activity: String?
  let updatedAt: String
  let updatedBy: BearerCoBearerDTO?
}

struct BearerCoBearerDTO: Decodable, Sendable, Equatable {
  let userId: String
  let nickname: String?
}

struct BearerBoardDataDTO: Decodable, Sendable, Equatable {
  let flag: BearerFlagProfileDTO
  let status: BearerFlagStatusDTO
  let followerCount: Int?
  let coBearers: [BearerCoBearerDTO]?
  let hidden: Bool?
  let restartUsedToday: Bool?
  var groupFollowerCount: Int? = nil
  var festivals: [BearerFlagFestivalDTO]? = nil
  /// 종료한 깃발의 마지막 위치. 옛 서버는 보내지 않는다.
  var lastPlace: BearerLastPlaceDTO? = nil
}

struct BearerLastPlaceDTO: Decodable, Sendable, Equatable {
  let zoneId: String?
  let zoneLabel: String?
}

struct BearerClaimDataDTO: Decodable, Sendable, Equatable {
  let flagId: String
  let flag: BearerFlagProfileDTO
  let isNew: Bool?
  let coBearers: [String]?
}

/// `POST flags/:flagId/festival-transfer` data
struct BearerFestivalTransferDataDTO: Decodable, Sendable, Equatable {
  let flagId: String
  let previousFestivalId: String
  let festivalId: String
  let flag: BearerFlagProfileDTO
}

struct BearerPhotoDataDTO: Decodable, Sendable, Equatable {
  let photoUrl: String?
  let thumbUrl: String?
}

struct BearerInviteDataDTO: Decodable, Sendable, Equatable {
  let code: String
  let expiresAt: String
}

/// 오류 응답 `{code, data, message}`. 잠금은 `data.retryAfter`(초)로 온다.
struct BearerErrorBodyDTO: Decodable, Sendable, Equatable {
  struct Detail: Decodable, Sendable, Equatable {
    let retryAfter: Int?
    let remainingAttempts: Int?
    var festivalId: String? = nil
  }

  let code: String?
  let data: Detail?
}
