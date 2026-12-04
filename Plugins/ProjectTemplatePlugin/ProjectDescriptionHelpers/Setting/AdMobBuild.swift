//
//  AdMobBuild.swift
//  FestiCore
//
//  Created by FestiCore on 12/4/26.
//

import ProjectDescription

/// Tuist 환경변수 `TUIST_FESTICORE_AD_MODE`(production · stage-test)로 광고 SDK 포함 여부를 정한다.
/// 광고 ID는 `Config/{Stage,Prod}.xcconfig`의 `FESTICORE_ADMOB_*`에서 Info.plist로 치환된다.
public enum AdMobBuild {
  public static let mode = ProjectDescription.Environment.festicoreAdMode.getString(default: "")
  public static let isStageTest = mode == "stage-test"
  public static let includesAds = isStageTest || mode == "production"

  public static var dependencies: [TargetDependency] {
    return includesAds ? [
      .external(name: "GoogleMobileAds"),
      .external(name: "GoogleUserMessagingPlatform")
    ] : []
  }

  /// 광고 코드를 컴파일하는 타깃의 조건. Stage 구성에서만 `FESTICORE_ADMOB_STAGE_CONFIGURATION`을 켠다.
  public static var compilationSettings: SettingsDictionary {
    let conditions = isStageTest
      ? "FESTICORE_ADMOB_SDK FESTICORE_ADMOB_STAGE_TEST_SDK $(FESTICORE_ADMOB_STAGE_CONDITION_$(CONFIGURATION))"
      : (includesAds ? "FESTICORE_ADMOB_SDK" : "")
    return [
      "FESTICORE_ADMOB_STAGE_CONDITION_\(BuildEnvironment.stage.rawValue)": "FESTICORE_ADMOB_STAGE_CONFIGURATION",
      "SWIFT_ACTIVE_COMPILATION_CONDITIONS": .string("$(inherited) \(conditions)")
    ]
  }
}
