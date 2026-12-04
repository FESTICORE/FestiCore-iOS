//
//  FestivalFlagDetailUseCaseInterface.swift
//  FestivalDomainInterface
//
//  Created by FestiCore on 11/7/26.
//

import Dependencies

/// 깃발 상세 화면이 쓰는 조회·신고·사용자 차단·잠금화면 대표 깃발 지정 계약.
public protocol FestivalFlagDetailUseCaseInterface: Sendable {
  /// 깃발 프로필·현장 상태·오늘 계획과 팔로우·대표 여부를 조회한다.
  func detail(flagID: String) async throws(FestivalFlagDetailError) -> FestivalFlagDetail
  /// 고른 사유로 깃발을 신고한다.
  func report(
    flagID: String,
    reason: FestivalFlagReportReason
  ) async throws(FestivalFlagReportError)
  /// 잠금화면에 보일 대표 깃발을 바꾼다. nil이면 해제하고, 서버가 저장한 대표 깃발 ID를 돌려준다.
  func setPinnedFlag(_ flagID: String?) async throws(FestivalFlagPinError) -> String?
  /// 깃발의 기수를 차단한다. 차단한 사용자의 전체 깃발 ID로 앱의 차단 목록을 갱신해 돌려준다.
  func block(flagID: String) async throws(FestivalFlagBlockError) -> [String]
  /// 서버의 차단 목록을 받아 앱의 차단 목록을 채우고 돌려준다.
  func blockedFlagIDs() async throws(FestivalFlagBlockError) -> [String]
  /// 설정에서 내 차단 목록과 표시 이름을 조회한다.
  func blockedList() async throws(FestivalFlagBlockError) -> FestivalBlockedList
  /// 이 깃발을 차단 목록에서 해제한다.
  func unblockFlag(flagID: String) async throws(FestivalFlagBlockError)
  /// 이 크루원을 차단 목록에서 해제한다.
  func unblockCrewMember(userID: String) async throws(FestivalFlagBlockError)
  /// 앱의 차단 목록을 비운다. 로그아웃·탈퇴·계정 전환 때 쓴다.
  func clearBlockedFlags()
}

public extension FestivalFlagDetailUseCaseInterface {
  func blockedList() async throws(FestivalFlagBlockError) -> FestivalBlockedList {
    reportIssue("festivalFlagDetailUseCase.blockedList 미등록")
    throw .unavailable
  }

  func unblockFlag(flagID _: String) async throws(FestivalFlagBlockError) {
    reportIssue("festivalFlagDetailUseCase.unblockFlag 미등록")
    throw .unavailable
  }

  func unblockCrewMember(userID _: String) async throws(FestivalFlagBlockError) {
    reportIssue("festivalFlagDetailUseCase.unblockCrewMember 미등록")
    throw .unavailable
  }
}

public enum FestivalFlagDetailUseCaseDependency: TestDependencyKey {
  public static var testValue: any FestivalFlagDetailUseCaseInterface { return MockFestivalFlagDetailUseCase() }
  public static var previewValue: any FestivalFlagDetailUseCaseInterface { return testValue }
}

public extension DependencyValues {
  var festivalFlagDetailUseCase: any FestivalFlagDetailUseCaseInterface {
    get { return self[FestivalFlagDetailUseCaseDependency.self] }
    set { self[FestivalFlagDetailUseCaseDependency.self] = newValue }
  }
}
