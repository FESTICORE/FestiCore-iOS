//
//  BearerFlag.swift
//  BearerDomain
//
//  Created by FestiCore on 11/3/26.
//

import Foundation

/// 현장 활동. 서버 `slam·sing·train·calm`과 같다.
public enum BearerActivity: String, Sendable, Codable, Equatable, CaseIterable {
  case slam
  case sing
  case train
  case calm
}

/// 깃발 성향 태그. 서버 `slam·sing·train·calm·newbie`와 같다.
public enum BearerFlagTag: String, Sendable, Codable, Equatable, CaseIterable {
  case slam
  case sing
  case train
  case calm
  case newbie
}

/// 깃발의 하루 상태
public enum BearerFlagLifecycle: String, Sendable, Codable, Equatable {
  case scheduled
  case active
  case resting
  case ended
}

public struct BearerFlagStatus: Sendable, Codable, Equatable {
  public let flagID: String
  public let lifecycle: BearerFlagLifecycle
  public let zoneID: String?
  /// 존 목록 대신 직접 쓴 위치. 있으면 존 이름 대신 보여 준다.
  public let zoneLabel: String?
  /// 쉬는 중이면 서버가 `resting`을 보내므로 nil이다.
  public let activity: BearerActivity?
  public let updatedAt: Date
  /// 마지막으로 바꾼 기수(공동 기수 포함). 관리자 변경·변경 전이면 nil이다.
  public let updatedBy: BearerCoBearer?

  public init(
    flagID: String,
    lifecycle: BearerFlagLifecycle,
    zoneID: String?,
    zoneLabel: String? = nil,
    activity: BearerActivity?,
    updatedAt: Date,
    updatedBy: BearerCoBearer? = nil
  ) {
    self.flagID = flagID
    self.lifecycle = lifecycle
    self.zoneID = zoneID
    self.zoneLabel = zoneLabel
    self.activity = activity
    self.updatedAt = updatedAt
    self.updatedBy = updatedBy
  }
}

public struct BearerFlagProfile: Sendable, Codable, Equatable {
  public let id: String
  public let name: String
  public let photoURL: URL?
  public let thumbnailURL: URL?
  public let tags: [BearerFlagTag]
  public let bio: String?
  public let followerCount: Int
  public let planVisible: Bool
  public let plan: [String]
  public let homeZoneID: String?

  public init(
    id: String,
    name: String,
    photoURL: URL? = nil,
    thumbnailURL: URL? = nil,
    tags: [BearerFlagTag] = [],
    bio: String? = nil,
    followerCount: Int = 0,
    planVisible: Bool = true,
    plan: [String] = [],
    homeZoneID: String? = nil
  ) {
    self.id = id
    self.name = name
    self.photoURL = photoURL
    self.thumbnailURL = thumbnailURL
    self.tags = tags
    self.bio = bio
    self.followerCount = followerCount
    self.planVisible = planVisible
    self.plan = plan
    self.homeZoneID = homeZoneID
  }
}

public struct BearerCoBearer: Sendable, Codable, Equatable, Identifiable {
  public let userID: String
  public let nickname: String

  public var id: String { userID }

  public init(userID: String, nickname: String) {
    self.userID = userID
    self.nickname = nickname
  }
}

/// `GET flags/:flagId/bearer` 응답. 기수 보드가 그리는 값이다.
public struct BearerBoard: Sendable, Codable, Equatable {
  public let profile: BearerFlagProfile
  public var status: BearerFlagStatus
  public let followerCount: Int
  public let coBearers: [BearerCoBearer]
  public let hidden: Bool
  public var restartUsedToday: Bool
  /// 이 깃발이 참여하는 페스티벌. 비면 지금 페스티벌 하나다.
  public let festivals: [BearerFlagFestival]
  public let groupFollowerCount: Int
  /// 종료한 깃발의 마지막 위치. 서버가 종료 상태일 때만 보낸다.
  public var lastPlace: BearerZoneSpot?

  public init(
    profile: BearerFlagProfile,
    status: BearerFlagStatus,
    followerCount: Int,
    coBearers: [BearerCoBearer] = [],
    hidden: Bool = false,
    restartUsedToday: Bool = false,
    festivals: [BearerFlagFestival] = [],
    groupFollowerCount: Int? = nil,
    lastPlace: BearerZoneSpot? = nil
  ) {
    self.profile = profile
    self.status = status
    self.followerCount = followerCount
    self.coBearers = coBearers
    self.hidden = hidden
    self.restartUsedToday = restartUsedToday
    self.festivals = festivals
    self.groupFollowerCount = groupFollowerCount ?? followerCount
    self.lastPlace = lastPlace
  }
}
