//
//  LiveActivityDismissedDaySharedKey.swift
//  FestiCoreStorageInterface
//
//  Created by FestiCore on 12/22/26.
//

import Foundation

import Sharing

public extension SharedReaderKey where Self == PersistentSharedKey<String>.Default {
  /// 마이 > 잠금화면에서 "잠금화면에서 끄기"를 누른 날(`yyyy-MM-dd`, 서울). 그날은 자동으로 다시 띄우지 않는다.
  static var liveActivityDismissedDay: Self {
    return Self[
      .persistent(
        "FestiCore.liveActivity.dismissedDay",
        encode: { try JSONEncoder().encode($0) },
        decode: { data in
          return try JSONDecoder().decode(
            String.self,
            from: data
          )
        }
      ),
      default: ""
    ]
  }
}

public extension Date {
  /// 잠금화면 끄기를 하루 단위로 기억할 때 쓰는 서울 날짜
  var liveActivityDay: String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter.string(from: self)
  }
}
