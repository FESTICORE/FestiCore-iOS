//
//  AppDelegate+ProtectedData.swift
//  FestiCore
//
//  Created by FestiCore on 12/20/26.
//

import UIKit

extension AppDelegate {
  /// 재부팅 뒤 첫 잠금 해제 전에 푸시·라이브 액티비티로 백그라운드 실행되면 DB와 키체인을 읽지 못한다.
  /// 그 프로세스는 메모리 DB·로그아웃 상태로 남아 잠금을 풀고 앱을 열어도 데이터가 사라진 것처럼 보인다.
  /// 잠금이 풀릴 때 화면에 떠 있지 않으면 프로세스를 끝내, 사용자가 열 때 저장소를 다시 읽게 한다.
  func relaunchAfterFirstUnlockIfNeeded(_ application: UIApplication) {
    guard !application.isProtectedDataAvailable else { return }
    protectedDataObserver = NotificationCenter.default.addObserver(
      forName: UIApplication.protectedDataDidBecomeAvailableNotification,
      object: nil,
      queue: .main
    ) { _ in
      MainActor.assumeIsolated {
        guard UIApplication.shared.applicationState != .active else { return }
        exit(0)
      }
    }
  }
}
