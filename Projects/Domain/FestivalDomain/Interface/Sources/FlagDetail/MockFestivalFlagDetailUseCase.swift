//
//  MockFestivalFlagDetailUseCase.swift
//  FestivalDomainInterface
//
//  Created by FestiCore on 11/7/26.
//

import Dependencies

/// 테스트·프리뷰용 깃발 상세 유스케이스. 처리기를 주지 않은 호출은 테스트 오류로 알린다.
public struct MockFestivalFlagDetailUseCase: FestivalFlagDetailUseCaseInterface {
  private let detailHandler: @Sendable (String) async throws(FestivalFlagDetailError) -> FestivalFlagDetail
  private let reportHandler: @Sendable (
    String,
    FestivalFlagReportReason
  ) async throws(FestivalFlagReportError) -> Void
  private let setPinnedFlagHandler: @Sendable (String?) async throws(FestivalFlagPinError) -> String?
  private let blockHandler: @Sendable (String) async throws(FestivalFlagBlockError) -> [String]
  private let blockedFlagIDsHandler: @Sendable () async throws(FestivalFlagBlockError) -> [String]
  private let clearBlockedFlagsHandler: @Sendable () -> Void

  public init(
    detail: @escaping @Sendable (String) async throws(FestivalFlagDetailError) -> FestivalFlagDetail = { _ in
      reportIssue("festivalFlagDetailUseCase.detail 미등록")
      throw .unavailable
    },
    report: @escaping @Sendable (
      String,
      FestivalFlagReportReason
    ) async throws(FestivalFlagReportError) -> Void = {
      _, _ throws(FestivalFlagReportError) in
      reportIssue("festivalFlagDetailUseCase.report 미등록")
      throw .unavailable
    },
    setPinnedFlag: @escaping @Sendable (String?) async throws(FestivalFlagPinError) -> String? = {
      _ throws(FestivalFlagPinError) in
      reportIssue("festivalFlagDetailUseCase.setPinnedFlag 미등록")
      throw .unavailable
    },
    block: @escaping @Sendable (String) async throws(FestivalFlagBlockError) -> [String] = {
      _ throws(FestivalFlagBlockError) in
      reportIssue("festivalFlagDetailUseCase.block 미등록")
      throw .unavailable
    },
    // 차단한 사용자가 없는 것이 기본 상태라 목록 조회·비우기는 처리기가 없어도 이슈로 알리지 않는다.
    blockedFlagIDs: @escaping @Sendable () async throws(FestivalFlagBlockError) -> [String] = { [] },
    clearBlockedFlags: @escaping @Sendable () -> Void = {}
  ) {
    self.detailHandler = detail
    self.reportHandler = report
    self.setPinnedFlagHandler = setPinnedFlag
    self.blockHandler = block
    self.blockedFlagIDsHandler = blockedFlagIDs
    self.clearBlockedFlagsHandler = clearBlockedFlags
  }

  public func detail(flagID: String) async throws(FestivalFlagDetailError) -> FestivalFlagDetail {
    return try await detailHandler(flagID)
  }

  public func report(
    flagID: String,
    reason: FestivalFlagReportReason
  ) async throws(FestivalFlagReportError) {
    try await reportHandler(
      flagID,
      reason
    )
  }

  public func setPinnedFlag(_ flagID: String?) async throws(FestivalFlagPinError) -> String? {
    return try await setPinnedFlagHandler(flagID)
  }

  public func block(flagID: String) async throws(FestivalFlagBlockError) -> [String] {
    return try await blockHandler(flagID)
  }

  public func blockedFlagIDs() async throws(FestivalFlagBlockError) -> [String] {
    return try await blockedFlagIDsHandler()
  }

  public func clearBlockedFlags() {
    clearBlockedFlagsHandler()
  }
}
