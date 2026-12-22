//
//  LockScreenGuideShownSharedKey.swift
//  FestiCoreStorageInterface
//
//  Created by FestiCore on 12/22/26.
//

import Foundation

import Sharing

public extension SharedReaderKey where Self == PersistentSharedKey<Bool>.Default {
  /// 첫 내 일정 추가 때의 잠금화면 안내(Figma S03 B-1)를 이미 보였는지
  static var lockScreenGuideShown: Self {
    return Self[
      .persistent(
        "FestiCore.lockScreen.guideShown",
        encode: { try JSONEncoder().encode($0) },
        decode: { data in
          return try JSONDecoder().decode(
            Bool.self,
            from: data
          )
        }
      ),
      default: false
    ]
  }
}
