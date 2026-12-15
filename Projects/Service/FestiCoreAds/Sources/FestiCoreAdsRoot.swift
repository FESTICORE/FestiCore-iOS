//
//  FestiCoreAdsRoot.swift
//  FestiCoreAds
//
//  Created by FestiCore on 12/2/26.
//

import SwiftUI

#if FESTICORE_ADMOB_STAGE_TEST_SDK && (!FESTICORE_ADMOB_STAGE_CONFIGURATION || !DEBUG || !targetEnvironment(simulator))
#error("FestiCore AdMob test graph requires a Stage simulator build.")
#endif

#if FESTICORE_ADMOB_SDK
import FestiCoreDesignKit

public struct FestiCoreAdsRoot: ViewModifier {
  let isHome: Bool

  @Environment(\.scenePhase) private var scenePhase
  @State private var ads = AdMobController()

  public init(isHome: Bool) {
    self.isHome = isHome
  }

  public func body(content: Content) -> some View {
    return content
      .environment(
        \.fcNativeAds,
        ads.views
      )
      .environment(
        \.fcFestivalListAds,
        ads.festivalListViews
      )
      .environment(
        \.fcAdPrivacyOptions,
        ads.privacyOptions
      )
      .task(id: isHome && scenePhase == .active) {
        guard isHome, scenePhase == .active else { return }
        await ads.refresh()
      }
  }
}
#else
public struct FestiCoreAdsRoot: ViewModifier {
  let isHome: Bool

  public init(isHome: Bool) {
    self.isHome = isHome
  }

  public func body(content: Content) -> some View {
    return content
  }
}
#endif
