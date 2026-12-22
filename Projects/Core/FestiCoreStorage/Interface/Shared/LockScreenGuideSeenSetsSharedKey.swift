//
//  LockScreenGuideSeenSetsSharedKey.swift
//  FestiCoreStorageInterface
//
//  Created by FestiCore on 12/22/26.
//

import Foundation

import Sharing

public extension SharedReaderKey where Self == PersistentSharedKey<Set<String>>.Default {
  /// 내 일정에 넣으며 잠금화면 안내(Figma S03 B-1)를 이미 보인 공연. 값은 `페스티벌ID/공연ID`다.
  static var lockScreenGuideSeenSets: Self {
    return Self[
      .persistent(
        "FestiCore.lockScreen.guideSeenSets",
        encode: { try JSONEncoder().encode($0) },
        decode: { data in
          return try JSONDecoder().decode(
            Set<String>.self,
            from: data
          )
        }
      ),
      default: []
    ]
  }
}
