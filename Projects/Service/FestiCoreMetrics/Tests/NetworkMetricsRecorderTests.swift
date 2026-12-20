//
//  NetworkMetricsRecorderTests.swift
//  FestiCoreMetricsTests
//
//  Created by FestiCore on 12/20/26.
//

import Foundation
import Testing
import FestiCoreMetricsInterface
import FestiCoreNetworkInterface
@testable import FestiCoreMetrics

private final class FakeClient: FestiCoreRequestClient, @unchecked Sendable {
  private let lock = NSLock()
  private var storedRequests: [MetricEventsRequest] = []
  private var failure: FestiCoreNetworkError?

  var requests: [MetricEventsRequest] {
    return lock.withLock { storedRequests }
  }

  func fail(with error: FestiCoreNetworkError?) {
    lock.withLock { failure = error }
  }

  func send<R: FestiCoreDataRequest, T: Decodable & Sendable>(
    _ request: R,
    as type: T.Type
  ) async throws(FestiCoreNetworkError) -> T {
    throw FestiCoreNetworkError.response(ResponseError(httpStatus: 501))
  }

  func sendResponse<R: FestiCoreDataRequest>(
    _ request: R
  ) async throws(FestiCoreNetworkError) -> FestiCoreHTTPResponse {
    throw FestiCoreNetworkError.response(ResponseError(httpStatus: 501))
  }

  func send<R: FestiCoreDataRequest>(_ request: R) async throws(FestiCoreNetworkError) -> R.Response {
    if let metrics = request as? MetricEventsRequest {
      lock.withLock { storedRequests.append(metrics) }
    }
    if let failure = lock.withLock({ failure }) { throw failure }
    guard let response = FestiCoreEmptyResponse() as? R.Response else {
      throw FestiCoreNetworkError.response(ResponseError(httpStatus: 501))
    }
    return response
  }
}

private func makeRecorder(
  _ client: FakeClient,
  currentFestivalID: @escaping @Sendable () -> String? = { nil },
  configure: (inout NetworkMetricsRecorder.Policy) -> Void = { _ in }
) -> NetworkMetricsRecorder {
  var policy = NetworkMetricsRecorder.Policy()
  policy.minimumSendInterval = 0
  policy.interval = .seconds(3600)
  configure(&policy)
  return NetworkMetricsRecorder(
    client: client,
    deviceID: { "device-id" },
    currentFestivalID: currentFestivalID,
    policy: policy
  )
}

private func poll(
  _ status: MetricEvent.Property = .int(200),
  festival: String = "fst_abc"
) -> MetricEvent {
  return MetricEvent(
    .livePoll,
    festivalID: festival,
    props: ["status": status]
  )
}

private typealias Condition = () -> Bool

private func waitUntil(_ condition: Condition) async {
  for _ in 0..<200 where !condition() {
    try? await Task.sleep(for: .milliseconds(10))
  }
}

private func events(_ request: MetricEventsRequest?) throws -> [[String: Any]] {
  let request = try #require(request)
  let parameters = try #require(request.parameters)
  let data = try JSONEncoder().encode(parameters)
  let body = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
  #expect(body.keys.sorted() == ["events"])
  return try #require(body["events"] as? [[String: Any]])
}

@Suite("운영 지표 기록기")
struct NetworkMetricsRecorderTests {
  @Test("본문은 events 키 하나이고 at은 밀리초 3자리 Z 형식, live.poll status는 숫자나 'err' 문자열이다")
  func serialization() async throws {
    let client = FakeClient()
    let recorder = makeRecorder(client)
    // 서버는 7일이 지난 시각을 거절하므로 기록기도 버린다. 지금에 가까운 시각을 쓴다.
    let seconds = (Date().timeIntervalSince1970 - 60).rounded(.down)
    recorder.record(MetricEvent(
      .livePoll,
      at: Date(timeIntervalSince1970: seconds + 0.678),
      festivalID: "fst_abc",
      props: ["status": .int(304)]
    ))
    recorder.record(poll(.string("err")))
    await recorder.flush()

    let request = try #require(client.requests.first)
    #expect(request.headers.value(for: "X-Device-Id") == "device-id")
    #expect(request.path == "api/v1/metrics/events")
    let sent = try events(request)
    #expect(sent.count == 2)
    let at = try #require(sent[0]["at"] as? String)
    #expect(at.count == 24)
    // 부동소수점 때문에 마지막 자리는 .677·.678 어느 쪽도 될 수 있어 형식만 본다.
    #expect(at.wholeMatch(of: /\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z/) != nil)
    #expect(sent[0]["name"] as? String == "live.poll")
    #expect(sent[0]["festivalId"] as? String == "fst_abc")
    #expect((sent[0]["props"] as? [String: Any])?["status"] as? Int == 304)
    #expect((sent[1]["props"] as? [String: Any])?["status"] as? String == "err")
  }

  @Test("서버가 거절할 이벤트는 보내기 전에 버린다")
  func dropsInvalidEvents() async throws {
    let client = FakeClient()
    let recorder = makeRecorder(client)
    recorder.record(MetricEvent(
      .livePoll,
      festivalID: "fst_abc"
    ))
    recorder.record(poll(.int(500)))
    recorder.record(poll(festival: "FST_BAD"))
    recorder.record(MetricEvent(.appColdStart))
    recorder.record(MetricEvent(
      .screenOpen,
      props: ["screen": .string("  ")]
    ))
    recorder.record(MetricEvent(
      .statusUpdate,
      festivalID: "fst_abc",
      props: ["kind": .string("flag")]
    ))
    recorder.record(MetricEvent(
      .offlineOpen,
      festivalID: "bad id",
      props: ["screen": .string("live_board")]
    ))
    await recorder.flush()

    let sent = try events(client.requests.first)
    #expect(sent.count == 1)
    #expect(sent[0]["name"] as? String == "offline.open")
    #expect(sent[0]["festivalId"] == nil)
  }

  @Test("토큰 같은 키는 props에서 빼고 문자열은 256자로 자르며 value는 0 이상으로 맞춘다")
  func sanitizesProps() async throws {
    let client = FakeClient()
    let recorder = makeRecorder(client)
    let longText = String(
      repeating: "a",
      count: 300
    )
    recorder.record(MetricEvent(
      .appColdStart,
      value: -5,
      props: [
        "pushToken": .string("x"),
        "1bad": .int(1),
        "note": .string(longText)
      ]
    ))
    await recorder.flush()

    let sent = try events(client.requests.first)
    #expect(sent[0]["value"] as? Int == 0)
    let props = try #require(sent[0]["props"] as? [String: Any])
    #expect(props.keys.sorted() == ["note"])
    #expect((props["note"] as? String)?.count == 256)
  }

  @Test("선택한 축제를 screen.open에만 채워 넣는다")
  func fillsCurrentFestival() async throws {
    let client = FakeClient()
    let recorder = makeRecorder(
      client,
      currentFestivalID: { "fst_sel" }
    )
    recorder.record(MetricEvent(
      .screenOpen,
      props: ["screen": .string("live_board")]
    ))
    recorder.record(MetricEvent(
      .pushReceived,
      props: ["type": .string("flag")]
    ))
    await recorder.flush()

    let sent = try events(client.requests.first)
    #expect(sent[0]["festivalId"] as? String == "fst_sel")
    #expect(sent[1]["festivalId"] == nil)
  }

  @Test("20건이 쌓이면 한 번에 보낸다")
  func flushesAtBatchSize() async throws {
    let client = FakeClient()
    let recorder = makeRecorder(client)
    for _ in 0..<19 { recorder.record(poll()) }
    try await Task.sleep(for: .milliseconds(50))
    #expect(client.requests.isEmpty)
    recorder.record(poll())
    await waitUntil { !client.requests.isEmpty }

    #expect(client.requests.count == 1)
    #expect(client.requests.first?.events.count == 20)
  }

  @Test("보낼 것이 없으면 요청하지 않는다")
  func emptyFlushSendsNothing() async {
    let client = FakeClient()
    await makeRecorder(client).flush()
    #expect(client.requests.isEmpty)
  }

  @Test("5xx·네트워크 실패는 버퍼에 되돌려 다음 전송에 다시 보낸다")
  func retriesAfterServerError() async {
    let client = FakeClient()
    let recorder = makeRecorder(client)
    recorder.record(poll())
    client.fail(with: .response(ResponseError(httpStatus: 503)))
    await recorder.flush()
    recorder.record(poll(.int(304)))
    client.fail(with: nil)
    await recorder.flush()

    #expect(client.requests.map(\.events.count) == [1, 2])
  }

  @Test("400과 404는 같은 배치를 버린다")
  func discardsRejectedBatches() async {
    for status in [400, 404] {
      let client = FakeClient()
      let recorder = makeRecorder(client)
      recorder.record(poll())
      client.fail(with: .response(ResponseError(httpStatus: status)))
      await recorder.flush()
      client.fail(with: nil)
      await recorder.flush()
      #expect(client.requests.count == 1)
    }
  }

  @Test("버퍼는 최대 100건이고 넘치면 오래된 것부터 버린다")
  func dropsOldestBeyondCapacity() async throws {
    let client = FakeClient()
    let recorder = makeRecorder(client) { $0.batchSize = 1000 }
    for index in 0..<120 {
      recorder.record(MetricEvent(
        .pushReceived,
        props: ["type": .string("n\(index)")]
      ))
    }
    await recorder.flush()

    let sent = try events(client.requests.first)
    #expect(sent.count == 100)
    #expect((sent.first?["props"] as? [String: Any])?["type"] as? String == "n20")
  }

  @Test("자동 전송은 최소 간격 안에서는 쉬고 백그라운드 flush는 바로 보낸다")
  func respectsMinimumIntervalExceptFlush() async {
    let client = FakeClient()
    let recorder = makeRecorder(client) {
      $0.batchSize = 1
      $0.minimumSendInterval = 3600
    }
    recorder.record(poll())
    await waitUntil { client.requests.count == 1 }
    recorder.record(poll())
    try? await Task.sleep(for: .milliseconds(50))
    #expect(client.requests.count == 1)
    await recorder.flush()
    #expect(client.requests.count == 2)
  }
}
