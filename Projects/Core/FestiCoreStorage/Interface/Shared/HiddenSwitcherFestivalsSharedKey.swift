//
//  HiddenSwitcherFestivalsSharedKey.swift
//  FestiCoreStorageInterface
//
//  Created by FestiCore on 12/22/26.
//

import Foundation

import Sharing

public extension SharedReaderKey where Self == PersistentSharedKey<[String]>.Default {
  /// 페스티벌 전환 시트(Figma S01-A4)에서 밀어서 뺀 페스티벌. 받은 팩은 지우지 않고 목록에서만 숨긴다.
  static var hiddenSwitcherFestivalIDs: Self {
    return Self[
      .persistent(
        "FestiCore.switcher.hiddenFestivalIDs",
        encode: { try JSONEncoder().encode($0) },
        decode: { data in
          return try JSONDecoder().decode(
            [String].self,
            from: data
          )
        }
      ),
      default: []
    ]
  }
}
