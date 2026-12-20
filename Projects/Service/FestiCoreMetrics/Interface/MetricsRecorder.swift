//
//  MetricsRecorder.swift
//  FestiCoreMetricsInterface
//
//  Created by FestiCore on 12/20/26.
//

import Dependencies
import Foundation

/// 서버 운영 지표(`POST /api/v1/metrics/events`)가 받는 이벤트 한 건. 개인 정보·토큰은 담지 않는다.
public struct MetricEvent: Sendable, Equatable {
  public enum Name: String, Sendable {
    case appColdStart = "app.cold_start"
    case livePoll = "live.poll"
    case statusUpdate = "status.update"
    case offlineOpen = "offline.open"
    case screenOpen = "screen.open"
    case pushReceived = "push.received"
    case packDownload = "pack.download"
  }

  public enum Property: Sendable, Equatable {
    case string(String)
    case int(Int)
    case bool(Bool)
  }

  public let name: Name
  public let at: Date
  public let festivalID: String?
  /// 밀리초 같은 0 이상의 값. `app.cold_start`·`pack.download`는 필수다.
  public let value: Int?
  public let props: [String: Property]

  public init(
    _ name: Name,
    at: Date = Date(),
    festivalID: String? = nil,
    value: Int? = nil,
    props: [String: Property] = [:]
  ) {
    self.name = name
    self.at = at
    self.festivalID = festivalID
    self.value = value
    self.props = props
  }
}

/// 운영 지표를 모아 서버로 보낸다. `record`는 즉시 돌아오고 전송 실패가 앱 동작에 영향을 주지 않는다.
public protocol MetricsRecorder: Sendable {
  func record(_ event: MetricEvent)
  /// 쌓인 이벤트를 지금 보낸다. 앱이 백그라운드로 갈 때 쓴다.
  func flush() async
}

/// 아무것도 하지 않는 기록기. 테스트·프리뷰 기본값이다.
public struct NoopMetricsRecorder: MetricsRecorder {
  public init() {}
  public func record(_: MetricEvent) {}
  public func flush() async {}
}

public enum MetricsRecorderDependency: TestDependencyKey {
  public static let testValue: any MetricsRecorder = NoopMetricsRecorder()
  public static let previewValue: any MetricsRecorder = NoopMetricsRecorder()
}

public extension DependencyValues {
  var metricsRecorder: any MetricsRecorder {
    get { self[MetricsRecorderDependency.self] }
    set { self[MetricsRecorderDependency.self] = newValue }
  }
}
