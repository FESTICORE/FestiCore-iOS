//
//  BearerRequestBody+Mapper.swift
//  BearerDomain
//
//  Created by FestiCore on 11/3/26.
//

import APIEndpoint
import BearerDomainInterface
import Foundation

extension BearerStatusRequest {
  /// 서버 전이 규칙의 본문. `status`와 `activity`를 함께 보내지 않고, 종료에는 존을 넣지 않는다.
  var body: FlagStatusBody {
    let clientAt = BearerDateFormat.string(from: clientAt)
    switch change {
    case let .start(spot, activity):
      return FlagStatusBody(
        clientAt: clientAt,
        zoneId: spot?.zoneID,
        zoneLabel: spot?.zoneLabel,
        activity: activity.rawValue
      )
    case let .move(spot):
      return FlagStatusBody(
        clientAt: clientAt,
        zoneId: spot.zoneID,
        zoneLabel: spot.zoneLabel
      )
    case let .activity(activity):
      return FlagStatusBody(clientAt: clientAt, activity: activity.rawValue)
    case .rest:
      return FlagStatusBody(clientAt: clientAt, status: "resting")
    case .end:
      return FlagStatusBody(clientAt: clientAt, status: "ended")
    case let .restart(spot, activity):
      return FlagStatusBody(
        clientAt: clientAt,
        zoneId: spot?.zoneID,
        zoneLabel: spot?.zoneLabel,
        activity: activity.rawValue,
        restart: true
      )
    }
  }
}

extension BearerZoneSpot {
  /// 서버는 `zoneId`와 `zoneLabel`을 함께 받지 않으므로 하나만 채운다.
  var zoneID: String? {
    guard case let .zone(id) = self else { return nil }
    return id
  }

  var zoneLabel: String? {
    guard case let .label(label) = self else { return nil }
    return label
  }
}

extension BearerRegisterRequest {
  /// 프로필 본문과 같은 규칙으로 다듬고, 비운 소개·존·고르지 않은 계획은 보내지 않는다.
  var body: BearerRegisterBody {
    let profile = change.body
    var result = BearerRegisterBody(
      festivalId: festivalID,
      name: profile.name ?? change.name,
      bio: profile.bio,
      tags: profile.tags ?? change.tags.map(\.rawValue),
      planVisible: profile.planVisible,
      homeZoneId: profile.homeZoneId,
      plan: profile.plan
    )
    result.additionalFestivalIds = additionalFestivalIDs.isEmpty ? nil : additionalFestivalIDs
    return result
  }
}

extension BearerFestivalTransferRequest {
  var body: FlagFestivalTransferBody {
    return FlagFestivalTransferBody(
      fromFestivalId: fromFestivalID,
      toFestivalId: toFestivalID
    )
  }
}

extension BearerProfileChange {
  /// 앞뒤 공백을 지우고, 비운 소개·존은 null로 보낸다.
  var body: FlagProfileBody {
    let trimmedBio = bio?.trimmingCharacters(in: .whitespacesAndNewlines)
    return FlagProfileBody(
      name: includesSharedFields ? name.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
      bio: trimmedBio?.isEmpty == false ? trimmedBio : nil,
      tags: includesSharedFields ? tags.map(\.rawValue) : nil,
      includesBio: includesSharedFields,
      planVisible: planVisible,
      homeZoneId: homeZoneID,
      plan: plan
    )
  }
}
