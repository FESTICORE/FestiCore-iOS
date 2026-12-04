//
//  SplashView.swift
//  FestiCore
//
//  Created by FestiCore on 10/28/26.
//

import ComposableArchitecture
import FestiCoreAnalyticsInterface
import FestiCoreAnimation
import FestiCoreDesignKit
import FestiCoreSharedUI
import SwiftUI

@ViewAction(for: SplashFeature.self)
struct SplashView: View {
  @Bindable var store: StoreOf<SplashFeature>

  var body: some View {
    ZStack {
      Color.staticInk
        .ignoresSafeArea()

      GeometryReader { geometry in
        FestiCoreLottieView(.splash)
          .duration(2)
          .playOnce()
          .contentMode(.scaleAspectFill)
          .frame(width: geometry.size.width, height: geometry.size.height)
          .clipped()
      }
      .ignoresSafeArea()
    }
    .statusBarHidden()
    .fcAlert($store.scope(
      \.customAlert,
      action: \.scope.customAlert
    ))
    .onAppear { send(.onAppear) }
    .accessibilityIdentifier("splash_root")
    .festiAnalyticsScreen(.splash)
  }
}

#Preview {
  SplashView(
    store: Store(initialState: SplashFeature.State()) {
      SplashFeature()
    }
  )
}
