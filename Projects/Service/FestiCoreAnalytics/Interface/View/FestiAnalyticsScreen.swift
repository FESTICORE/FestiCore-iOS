//
//  FestiAnalyticsScreen.swift
//  FestiCoreAnalyticsInterface
//
//  Created by FestiCore on 11/30/26.
//

import ComposableArchitecture
import SwiftUI

public extension View {
  func festiAnalyticsScreen(_ screen: AnalyticsScreen) -> some View {
    return modifier(FestiAnalyticsScreenModifier(screen: screen))
  }
}

struct AnalyticsScreenVisibility {
  private var isVisible = false

  mutating func appear() -> Bool {
    guard !isVisible else { return false }
    isVisible = true
    return true
  }

  mutating func disappear() {
    isVisible = false
  }
}

private struct FestiAnalyticsScreenModifier: ViewModifier {
  @Dependency(\.analyticsUseCase) private var analyticsUseCase
  @State private var visibility = AnalyticsScreenVisibility()
  let screen: AnalyticsScreen

  func body(content: Content) -> some View {
    return content
      .onAppear {
        guard visibility.appear() else { return }
        analyticsUseCase.track(.screenView(
          screen: screen,
          referrer: nil
        ))
      }
      .onDisappear { visibility.disappear() }
  }
}

public extension AnalyticsScreen {
  @MainActor
  @discardableResult
  func trackAction<Result>(
    _ action: AnalyticsButton,
    perform: () -> Result
  ) -> Result {
    @Dependency(\.analyticsUseCase) var analyticsUseCase
    analyticsUseCase.track(.uiAction(
      action: action,
      screen: self
    ))
    return perform()
  }
}
