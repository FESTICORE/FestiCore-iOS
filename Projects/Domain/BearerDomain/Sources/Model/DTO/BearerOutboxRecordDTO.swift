//
//  BearerOutboxRecordDTO.swift
//  BearerDomain
//
//  Created by FestiCore on 11/3/26.
//

import BearerDomainInterface
import Foundation

/// 파일에 남기는 대기열 한 건. 같은 멱등키와 누른 시각으로 다시 보내려고 그대로 보관한다.
struct BearerOutboxRecordDTO: Codable, Equatable {
  let flagID: String
  let ownerUserID: String?
  let idempotencyKey: String
  let clientAt: Date
  let kind: String
  let zoneID: String?
  /// 직접 쓴 위치. 이 값이 생기기 전에 남긴 파일에는 없다.
  let zoneLabel: String?
  let activity: String?

  init(_ item: BearerStatusOutboxImpl.Item) {
    flagID = item.flagID
    ownerUserID = item.ownerUserID
    idempotencyKey = item.request.idempotencyKey
    clientAt = item.request.clientAt
    let spot: BearerZoneSpot?
    switch item.request.change {
    case let .start(zoneSpot, activity):
      (kind, spot, self.activity) = ("start", zoneSpot, activity.rawValue)
    case let .move(zoneSpot):
      (kind, spot, self.activity) = ("move", zoneSpot, nil)
    case let .activity(activity):
      (kind, spot, self.activity) = ("activity", nil, activity.rawValue)
    case .rest:
      (kind, spot, self.activity) = ("rest", nil, nil)
    case .end:
      (kind, spot, self.activity) = ("end", nil, nil)
    case let .restart(zoneSpot, activity):
      (kind, spot, self.activity) = ("restart", zoneSpot, activity.rawValue)
    }
    zoneID = spot?.zoneID
    zoneLabel = spot?.zoneLabel
  }

  var item: BearerStatusOutboxImpl.Item? {
    // 사용자를 모르는 변경은 다른 계정으로 보낼 수 있어 읽지 않는다.
    guard let ownerUserID else { return nil }
    let activity = activity.flatMap(BearerActivity.init(rawValue:))
    let spot = zoneID.map(BearerZoneSpot.zone) ?? zoneLabel.map(BearerZoneSpot.label)
    let change: BearerStatusChange
    switch kind {
    case "start":
      guard let spot, let activity else { return nil }
      change = .start(
        spot: spot,
        activity: activity
      )
    case "move":
      guard let spot else { return nil }
      change = .move(spot: spot)
    case "activity":
      guard let activity else { return nil }
      change = .activity(activity)
    case "rest":
      change = .rest
    case "end":
      change = .end
    case "restart":
      guard let spot, let activity else { return nil }
      change = .restart(
        spot: spot,
        activity: activity
      )
    default:
      return nil
    }
    return .init(
      flagID: flagID,
      ownerUserID: ownerUserID,
      request: BearerStatusRequest(change: change, idempotencyKey: idempotencyKey, clientAt: clientAt)
    )
  }
}
