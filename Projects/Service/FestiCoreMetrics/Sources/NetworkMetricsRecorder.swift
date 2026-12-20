//
//  NetworkMetricsRecorder.swift
//  FestiCoreMetrics
//
//  Created by FestiCore on 12/20/26.
//

import FestiCoreMetricsInterface
import FestiCoreNetworkInterface
import Foundation
import Synchronization

/// 이벤트를 메모리 버퍼에 모아 20건·30초·백그라운드 진입 중 먼저 오는 때 한 번에 보낸다.
/// 서버 제한(분당 30회·배치 100건)을 넘지 않도록 자동 전송은 최소 간격을 둔다.
public final class NetworkMetricsRecorder: MetricsRecorder, Sendable {
  public struct Policy: Sendable {
    public var batchSize = 20
    public var capacity = 100
    public var interval: Duration = .seconds(30)
    /// 분당 30회 제한 아래로 두는 자동 전송 간격(초).
    public var minimumSendInterval: TimeInterval = 2.5
    /// 실패 뒤 자동 전송을 쉬는 시간(초).
    public var failureBackoff: TimeInterval = 30
    /// 서버가 받는 가장 오래된 시각(7일)보다 여유를 둔다.
    public var maximumAge: TimeInterval = 6 * 24 * 60 * 60

    public init() {}
  }

  private struct State {
    var buffer: [MetricEventBody] = []
    var timerStarted = false
    var isSending = false
    var lastSendAt: Date?
    var retryNotBefore: Date?

    /// 넘치면 오래된 것부터 버린다.
    mutating func trim(to capacity: Int) {
      if buffer.count > capacity { buffer.removeFirst(buffer.count - capacity) }
    }
  }

  private let client: any FestiCoreRequestClient
  private let deviceID: @Sendable () async throws -> String
  private let currentFestivalID: @Sendable () -> String?
  private let now: @Sendable () -> Date
  private let policy: Policy
  private let state = Mutex(State())

  public init(
    client: any FestiCoreRequestClient,
    deviceID: @escaping @Sendable () async throws -> String,
    currentFestivalID: @escaping @Sendable () -> String? = { nil },
    policy: Policy = Policy(),
    now: @escaping @Sendable () -> Date = { Date() }
  ) {
    self.client = client
    self.deviceID = deviceID
    self.currentFestivalID = currentFestivalID
    self.policy = policy
    self.now = now
  }

  public func record(_ event: MetricEvent) {
    guard let body = MetricEventBody(
      event,
      fallbackFestivalID: currentFestivalID()
    ) else { return }
    let capacity = policy.capacity
    let isFirstRecord = state.withLock { state in
      state.buffer.append(body)
      state.trim(to: capacity)
      let isFirst = !state.timerStarted
      state.timerStarted = true
      return isFirst
    }
    let shouldFlush = state.withLock { $0.buffer.count >= policy.batchSize }
    if isFirstRecord { startTimer() }
    if shouldFlush { Task { await send(force: false) } }
  }

  public func flush() async {
    await send(force: true)
  }

  private func startTimer() {
    Task { [weak self, interval = policy.interval] in
      while !Task.isCancelled {
        try? await Task.sleep(for: interval)
        guard let self else { return }
        await self.send(force: false)
      }
    }
  }

  private func send(force: Bool) async {
    let current = now()
    let batch: [MetricEventBody]? = state.withLock { state in
      guard !state.isSending, !state.buffer.isEmpty else { return nil }
      if !force {
        if let last = state.lastSendAt, current.timeIntervalSince(last) < policy.minimumSendInterval { return nil }
        if let retry = state.retryNotBefore, current < retry { return nil }
      }
      state.isSending = true
      state.lastSendAt = current
      let batch = Array(state.buffer.prefix(policy.capacity))
      state.buffer.removeFirst(batch.count)
      return batch
    }
    guard var batch else { return }
    // 7일을 넘긴 이벤트가 하나라도 있으면 서버가 배치 전체를 거절하므로 미리 버린다.
    let oldest = current.addingTimeInterval(-policy.maximumAge).formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
    batch.removeAll { $0.at < oldest }
    guard !batch.isEmpty else {
      state.withLock { $0.isSending = false }
      return
    }

    let outcome = await deliver(batch)
    state.withLock { state in
      state.isSending = false
      guard case .retry = outcome else { return }
      state.retryNotBefore = current.addingTimeInterval(policy.failureBackoff)
      state.buffer = batch + state.buffer
      state.trim(to: policy.capacity)
    }
  }

  private enum Outcome { case delivered, discard, retry }

  private func deliver(_ batch: [MetricEventBody]) async -> Outcome {
    do {
      let id = try await deviceID()
      _ = try await client.send(MetricEventsRequest(
        deviceID: id,
        events: batch
      ))
      return .delivered
    } catch let FestiCoreNetworkError.response(error) where error.httpStatus == 400 || error.httpStatus == 404 {
      // 400은 형식 오류, 404는 기기가 아직 서버에 등록되지 않았다. 같은 배치를 다시 보내도 같은 결과다.
      return .discard
    } catch {
      return .retry
    }
  }
}
