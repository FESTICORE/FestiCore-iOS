//
//  FestivalBlockedFlagStore.swift
//  FestivalDomainInterface
//
//  Created by FestiCore on 12/1/26.
//

import Dependencies
import Foundation

/// 내가 차단한 사용자가 기수인 깃발 ID를 앱 전체가 같이 쓰는 메모리 저장소. 로그아웃·탈퇴 때 비운다.
public final class FestivalBlockedFlagStore: Sendable {
  private let storage = LockIsolated<Set<String>>([])

  public init() {}

  public var flagIDs: Set<String> { return storage.value }

  public func replace(_ flagIDs: [String]) {
    storage.setValue(Set(flagIDs))
  }

  public func remove(_ flagID: String) {
    storage.withValue { ids in
      _ = ids.remove(flagID)
    }
  }

  public func clear() {
    storage.setValue([])
  }
}

public enum FestivalBlockedFlagStoreDependency: TestDependencyKey {
  public static var testValue: FestivalBlockedFlagStore { return FestivalBlockedFlagStore() }
  public static var previewValue: FestivalBlockedFlagStore { return testValue }
}

public extension DependencyValues {
  var festivalBlockedFlagStore: FestivalBlockedFlagStore {
    get { return self[FestivalBlockedFlagStoreDependency.self] }
    set { self[FestivalBlockedFlagStoreDependency.self] = newValue }
  }
}
