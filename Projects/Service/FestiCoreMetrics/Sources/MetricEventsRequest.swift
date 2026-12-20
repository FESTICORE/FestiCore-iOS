//
//  MetricEventsRequest.swift
//  FestiCoreMetrics
//
//  Created by FestiCore on 12/20/26.
//

import Alamofire
import FestiCoreMetricsInterface
import FestiCoreNetworkInterface
import Foundation

/// 서버가 한 건이라도 어긋나면 배치 전체를 400으로 거절하므로, 보내기 전에 서버 검증과 같은 규칙으로 걸러낸다.
struct MetricEventBody: Encodable, Sendable, Equatable {
  let name: String
  let at: String
  let festivalId: String?
  let value: Int?
  let props: [String: MetricEvent.Property]?

  /// 서버가 받지 않을 이벤트면 nil.
  init?(
    _ event: MetricEvent,
    fallbackFestivalID: String?
  ) {
    var festivalID = Self.validFestivalID(event.festivalID)
    if festivalID == nil, event.name == .screenOpen || event.name == .offlineOpen {
      festivalID = Self.validFestivalID(fallbackFestivalID)
    }
    let props = Self.sanitize(event.props)
    guard Self.hasRequiredFields(
      event,
      props: props,
      festivalID: festivalID
    ) else { return nil }
    name = event.name.rawValue
    at = event.at.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
    festivalId = festivalID
    value = event.value.map { $0 < 0 ? 0 : $0 }
    self.props = props.isEmpty ? nil : props
  }

  private static func validFestivalID(_ id: String?) -> String? {
    guard let id, isValidFestivalID(id) else { return nil }
    return id
  }

  static func isValidFestivalID(_ id: String) -> Bool {
    guard id.hasPrefix("fst_") else { return false }
    let suffix = id.dropFirst(4)
    guard (1...28).contains(suffix.utf8.count) else { return false }
    return suffix.utf8.allSatisfy { ($0 >= 48 && $0 <= 57) || ($0 >= 97 && $0 <= 122) }
  }

  private static let forbiddenKeyParts = [
    "token", "secret", "password", "authorization", "cookie", "credential", "apikey", "api_key", "api-key"
  ]

  private static func isValidKey(_ key: String) -> Bool {
    guard let first = key.utf8.first,
          (first >= 65 && first <= 90) || (first >= 97 && first <= 122),
          key.utf8.count <= 64 else { return false }
    let allowed = key.utf8.allSatisfy {
      ($0 >= 48 && $0 <= 57) || ($0 >= 65 && $0 <= 90) || ($0 >= 97 && $0 <= 122)
        || $0 == 95 || $0 == 46 || $0 == 45
    }
    let lowered = key.lowercased()
    return allowed && !forbiddenKeyParts.contains { lowered.contains($0) }
  }

  private static func sanitize(_ props: [String: MetricEvent.Property]) -> [String: MetricEvent.Property] {
    var result: [String: MetricEvent.Property] = [:]
    for key in props.keys.sorted() where isValidKey(key) && result.count < 16 {
      guard let property = props[key] else { continue }
      if case let .string(text) = property {
        result[key] = .string(String(text.prefix(256)))
      } else {
        result[key] = property
      }
    }
    return result
  }

  private static func hasRequiredFields(
    _ event: MetricEvent,
    props: [String: MetricEvent.Property],
    festivalID: String?
  ) -> Bool {
    func text(_ key: String) -> String {
      guard case let .string(text)? = props[key] else { return "" }
      return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    switch event.name {
    case .appColdStart, .packDownload:
      return event.value != nil
    case .livePoll:
      guard festivalID != nil else { return false }
      switch props["status"] {
      case .int(200), .int(304), .string("err"): return true
      default: return false
      }
    case .screenOpen, .offlineOpen:
      return !text("screen").isEmpty
    case .statusUpdate:
      guard case .bool? = props["queued"] else { return false }
      return text("kind") == "flag" || text("kind") == "crew"
    case .pushReceived:
      return !text("type").isEmpty
    }
  }
}

extension MetricEvent.Property: Encodable {
  public func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    switch self {
    case let .string(value): try container.encode(value)
    case let .int(value): try container.encode(value)
    case let .bool(value): try container.encode(value)
    }
  }
}

struct MetricEventsRequest: FestiCoreDataRequest {
  typealias Response = FestiCoreEmptyResponse

  let deviceID: String
  let events: [MetricEventBody]

  var path: String {
    return "api/v1/metrics/events"
  }

  var method: HTTPMethod {
    return .post
  }

  var authorization: FestiCoreAuthorization {
    return .none
  }

  /// 재시도는 레코더가 버퍼로 한다. 같은 배치를 두 번 보내 중복 집계하지 않게 한다.
  var maxRetryAttempts: Int {
    return 0
  }

  var headers: HTTPHeaders {
    return ["X-Device-Id": deviceID]
  }

  var parameters: (any Encodable & Sendable)? {
    return Body(events: events)
  }

  private struct Body: Encodable, Sendable {
    let events: [MetricEventBody]
  }
}
