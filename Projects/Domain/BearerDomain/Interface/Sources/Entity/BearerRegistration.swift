//
//  BearerRegistration.swift
//  BearerDomain
//
//  Created by FestiCore on 11/12/26.
//

import Foundation

/// 코드 없는 기수 등록 한 건. 다시 보낼 때는 같은 멱등키와 같은 본문을 쓴다.
public struct BearerRegisterRequest: Sendable, Equatable {
  public let festivalID: String
  public let change: BearerProfileChange
  public let idempotencyKey: String
  /// 함께 참여할 페스티벌(0~9개). 비면 지금처럼 하나만 만든다.
  public var additionalFestivalIDs: [String] = []

  public init(
    festivalID: String,
    change: BearerProfileChange,
    idempotencyKey: String
  ) {
    self.festivalID = festivalID
    self.change = change
    self.idempotencyKey = idempotencyKey
  }
}

/// 깃발 하나가 참여하는 페스티벌 한 곳. 페스티벌마다 깃발 행(`flagID`)이 따로 있다.
public struct BearerFlagFestival: Sendable, Codable, Equatable, Identifiable {
  public var id: String { return festivalID }
  public let festivalID: String
  public let flagID: String
  public let name: String
  /// `yyyy-MM-dd`
  public let startDate: String?
  public let endDate: String?

  public init(
    festivalID: String,
    flagID: String,
    name: String,
    startDate: String? = nil,
    endDate: String? = nil
  ) {
    self.festivalID = festivalID
    self.flagID = flagID
    self.name = name
    self.startDate = startDate
    self.endDate = endDate
  }

  /// 예) `원더리벳 2026 · 11/20–22`
  public var title: String {
    let start = startDate?.split(separator: "-").compactMap { Int($0) } ?? []
    let end = endDate?.split(separator: "-").compactMap { Int($0) } ?? []
    guard start.count == 3 else { return name }
    var date = "\(start[1])/\(start[2])"
    if end.count == 3, end != start {
      date += end[1] == start[1] ? "–\(end[2])" : "–\(end[1])/\(end[2])"
    }
    return "\(name) · \(date)"
  }
}

/// 내가 원래 기수 또는 공동 기수인 깃발
public struct BearerOwnedFlag: Sendable, Equatable, Identifiable {
  public var id: String { return profile.id }
  public let festivalID: String
  /// 처음 깃발을 만든 원래 기수인지
  public let isOwner: Bool
  public let joinedAt: Date?
  public let profile: BearerFlagProfile
  /// 서버가 상태를 주지 않았거나 모르는 값이면 nil이다.
  public let lifecycle: BearerFlagLifecycle?
  public let isHidden: Bool
  /// 같은 값의 행들이 "한 깃발"이다. 서버가 주지 않으면 깃발 ID다.
  public let groupID: String
  /// 묶음 전체에서 중복 없는 팔로워 수
  public let groupFollowerCount: Int
  /// 참여 페스티벌(시작일 순). 서버가 주지 않으면 비어 있고 지금 페스티벌 하나로 본다.
  public let festivals: [BearerFlagFestival]

  public init(
    festivalID: String,
    isOwner: Bool,
    joinedAt: Date?,
    profile: BearerFlagProfile,
    lifecycle: BearerFlagLifecycle?,
    isHidden: Bool,
    groupID: String? = nil,
    groupFollowerCount: Int? = nil,
    festivals: [BearerFlagFestival] = []
  ) {
    self.festivalID = festivalID
    self.isOwner = isOwner
    self.joinedAt = joinedAt
    self.profile = profile
    self.lifecycle = lifecycle
    self.isHidden = isHidden
    self.groupID = groupID ?? profile.id
    self.groupFollowerCount = groupFollowerCount ?? profile.followerCount
    self.festivals = festivals
  }
}

/// 내 대표 깃발(계정당 하나)
public struct BearerPinnedFlag: Sendable, Equatable {
  public let flagID: String
  public let name: String
  public let festivalID: String?
  public let thumbnailURL: URL?

  public init(
    flagID: String,
    name: String,
    festivalID: String?,
    thumbnailURL: URL?
  ) {
    self.flagID = flagID
    self.name = name
    self.festivalID = festivalID
    self.thumbnailURL = thumbnailURL
  }
}

/// 내가 팔로우한 깃발(최근 팔로우순). 잠금화면에 보일 대표 깃발 후보다.
public struct BearerFollowedFlag: Sendable, Equatable, Identifiable {
  public let flagID: String
  public let festivalID: String
  public let name: String
  public let thumbnailURL: URL?
  /// 팔로우 시각. 형식을 읽지 못하면 nil이다.
  public let followedAt: Date?

  public var id: String { return flagID }

  public init(
    flagID: String,
    festivalID: String,
    name: String,
    thumbnailURL: URL?,
    followedAt: Date?
  ) {
    self.flagID = flagID
    self.festivalID = festivalID
    self.name = name
    self.thumbnailURL = thumbnailURL
    self.followedAt = followedAt
  }
}

/// 깃발을 만들 페스티벌 후보(S14 D). 받은 팩이 있으면 존과 팩 받기 권유가 달라진다.
public struct BearerFestivalOption: Sendable, Equatable, Identifiable {
  public let id: String
  public let name: String
  /// 예) `11/20–22`. 날짜를 모르면 nil이다.
  public let dateText: String?
  public let hasPack: Bool

  public init(
    id: String,
    name: String,
    dateText: String?,
    hasPack: Bool
  ) {
    self.id = id
    self.name = name
    self.dateText = dateText
    self.hasPack = hasPack
  }

  /// 목록 한 줄 문구. 예) `원더리벳 2026 · 11/20–22`
  public var title: String {
    guard let dateText else { return name }
    return "\(name) · \(dateText)"
  }
}
