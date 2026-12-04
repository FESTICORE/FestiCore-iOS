//
//  FestivalBlockedList.swift
//  FestivalDomainInterface
//
//  Created by FestiCore on 12/1/26.
//

/// 로그인한 사용자가 차단한 깃발과 크루원.
public struct FestivalBlockedList: Equatable, Sendable {
  public let flags: [FestivalBlockedFlag]
  public let crewMembers: [FestivalBlockedCrewMember]

  public init(
    flags: [FestivalBlockedFlag],
    crewMembers: [FestivalBlockedCrewMember]
  ) {
    self.flags = flags
    self.crewMembers = crewMembers
  }
}

public struct FestivalBlockedFlag: Equatable, Sendable {
  public let flagID: String
  public let name: String

  public init(
    flagID: String,
    name: String
  ) {
    self.flagID = flagID
    self.name = name
  }
}

public struct FestivalBlockedCrewMember: Equatable, Sendable {
  public let userID: String
  public let nickname: String

  public init(
    userID: String,
    nickname: String
  ) {
    self.userID = userID
    self.nickname = nickname
  }
}
