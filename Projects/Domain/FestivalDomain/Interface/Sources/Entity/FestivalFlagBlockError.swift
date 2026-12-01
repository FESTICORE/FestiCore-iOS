//
//  FestivalFlagBlockError.swift
//  FestivalDomainInterface
//
//  Created by FestiCore on 12/1/26.
//

/// 깃발 기수 차단 실패.
public enum FestivalFlagBlockError: Error, Equatable, Sendable {
  /// 로그아웃 상태이거나 토큰 갱신 후에도 인증되지 않았다.
  case loginRequired
  /// 차단 전에 최신 약관에 다시 동의해야 한다.
  case termsRequired
  /// 내가 기수인 깃발이라 차단할 수 없다.
  case cannotBlockSelf
  /// 없거나 공개하지 않는 깃발이다.
  case notFound
  /// 요청 URL을 만들 수 없어 서버에 전송하지 못했다.
  case invalidRequest
  /// 응답 형식이 계약과 다르다.
  case invalidResponse
  /// 연결 오류·5xx처럼 결과를 알 수 없다.
  case unavailable
}
