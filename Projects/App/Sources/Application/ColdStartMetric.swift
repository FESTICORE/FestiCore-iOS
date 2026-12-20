//
//  ColdStartMetric.swift
//  FestiCore
//
//  Created by FestiCore on 12/20/26.
//

import Darwin
import FestiCoreMetricsInterface
import Foundation

/// 프로세스 시작부터 첫 화면이 그려지기까지의 시간을 서버 운영 지표(app.cold_start)로 한 번만 보낸다.
@MainActor
enum ColdStartMetric {
  private static var recorded = false
  /// 프리워밍으로 프로세스가 훨씬 먼저 만들어졌다면 콜드 스타트가 아니므로 버린다.
  private static let maximumMilliseconds = 120_000

  static func recordOnce(
    to recorder: any MetricsRecorder,
    processStart: Date? = processStartDate(),
    now: Date = Date()
  ) {
    guard !recorded, let processStart else { return }
    recorded = true
    let milliseconds = Int((now.timeIntervalSince(processStart) * 1000).rounded())
    guard (0...maximumMilliseconds).contains(milliseconds) else { return }
    recorder.record(MetricEvent(
      .appColdStart,
      at: now,
      value: milliseconds
    ))
  }

  static func processStartDate() -> Date? {
    var info = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
    let result = sysctl(
      &name,
      UInt32(name.count),
      &info,
      &size,
      nil,
      0
    )
    guard result == 0 else { return nil }
    let start = info.kp_proc.p_un.__p_starttime
    let seconds = TimeInterval(start.tv_sec) + TimeInterval(start.tv_usec) / 1_000_000
    return Date(timeIntervalSince1970: seconds)
  }
}
