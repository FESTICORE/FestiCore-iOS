//
//  MainTabView.swift
//  FestiCore
//
//  Created by FestiCore on 10/30/26.
//

import ComposableArchitecture
import FeatureAssembly
import FestiCoreDesignKit
import FestiCoreSharedUI
import SwiftUI

/// Figma 커스텀 탭바(`FCTabBar`)로 탭을 바꾸는 메인 화면
struct MainTabView: View {
  @Bindable var store: StoreOf<MainTabCoordinator>
  /// 어느 탭에서든 fcModal 시트가 뜨면 탭바를 먼저 숨긴 채 시트를 올린다.
  @State private var isModalPresented = false
  /// 탭바 높이와 하단 안전 영역. 탭 화면 안의 시트·팝업이 숨긴 탭바 자리까지 덮는 데 쓴다.
  @State private var tabBarHeight: CGFloat = 0
  @State private var safeAreaBottom: CGFloat = 0

  var body: some View {
    // 탭바는 safeAreaInset이 아니라 탭 화면 아래에 쌓는다. 탭 화면의 NavigationStack은 바깥 safeAreaInset을
    // 안쪽 ScrollView에 전달하지 않아, 스크롤 끝 여백(fcScrollBottomInset 20)이 탭바 아래로 들어갔다.
    VStack(spacing: .zero) {
      tabContent
        .frame(
          maxWidth: .infinity,
          maxHeight: .infinity
        )
        .environment(
          \.fcModalBottomExtension,
          modalBottomExtension
        )
      if reservesTabBarSpace {
        FCTabBar(
          selection: Binding(
            get: { store.selectedTab },
            set: { store.send(.tabTapped($0)) }
          )
        )
        .onGeometryChange(for: CGFloat.self) { proxy in
          return proxy.size.height
        } action: { height in
          tabBarHeight = height
        }
        .opacity(isTabBarHidden ? 0 : 1)
        .allowsHitTesting(!isTabBarHidden)
        // 시트 이동 애니메이션과 별개로 탭바는 즉시 사라지고 나타난다.
        .animation(
          nil,
          value: isTabBarHidden
        )
      }
    }
    .background(FestiCoreSemanticColor.backgroundNormal.color)
    .onGeometryChange(for: CGFloat.self) { proxy in
      return proxy.safeAreaInsets.bottom
    } action: { inset in
      safeAreaBottom = inset
    }
    // 첫 진입 흐름이 덮는 동안 메인은 화면 오른쪽 밖에 두고, 가입·관객 선택을 마치면 push처럼 오른쪽에서 들어온다.
    .visualEffect { [coversMainTab = store.authFlow.coversMainTab] content, proxy in
      content.offset(x: coversMainTab ? proxy.size.width : 0)
    }
    .overlay {
      if store.selectedTab == .timetable, store.timetableState.setDetail != nil {
        // 공연 상세 시트는 탭바까지 덮도록 탭을 그리는 이 화면에서 띄운다.
        Color.clear.fcModal($store.scope(
          state: \.timetableState.setDetail,
          action: \.timetable.scope.setDetail
        )) { detailStore in
          TimetableSetDetailView(store: detailStore)
        } accessory: { detailStore in
          TimetableScheduleToast(isVisible: detailStore.isScheduleToastVisible)
        }
      }
    }
    .overlay {
      if store.selectedTab == .timetable, store.timetableState.lockScreenGuide != nil {
        Color.clear.fcModal(item: Binding(
          get: { store.timetableState.lockScreenGuide },
          set: { guide in
            if guide == nil {
              store.send(.timetable(.view(.lockScreenGuideDismissed)))
            }
          }
        )) { _ in
          TimetableLockScreenGuideView(
            onConfirm: { store.send(.timetable(.view(.lockScreenGuideDismissed))) },
            onSettings: { store.send(.timetable(.view(.lockScreenSettingsTapped))) }
          )
        } accessory: { guide in
          TimetableScheduleToast(isVisible: guide.isToastVisible)
        }
      }
    }
    .overlay {
      if store.selectedTab == .my {
        Color.clear
          .fcAlert(
            $store.scope(
              state: \.profileState.destination?.alert,
              action: \.profileCoordinator.profile.destination.alert
            ),
            dismissesOnDimTap: true
          )
          .fcAlert(
            $store.scope(
              state: \.profileState.destination?.settings?.destination?.blockedList?.confirmation,
              action: \.profileCoordinator.profile.destination.settings.destination.blockedList.confirmation
            ),
            textAlignment: .center
          )
      }
    }
    .overlay {
      // 로그아웃 상태로 켠 앱은 홈을 그리기 전부터 S14 A 첫 진입 화면으로 덮는다.
      // 그 화면에서 로그인하면 계정 확인·가입 정보·기수 설정을 마칠 때까지 메인 탭을 보이지 않는다.
      if store.authFlow.coversMainTab {
        launchFlow()
          // 앱을 켤 때는 서서히 보이고, 흐름을 마치면 메인에 밀려 왼쪽으로 나간다.
          .transition(.asymmetric(
            insertion: .opacity,
            removal: .move(edge: .leading)
          ))
      }
    }
    .overlay {
      // 로그인 시트에서 이어진 가입 정보(S14 B2)는 시트를 닫고 메인 탭 위 전체 화면에 오른쪽에서 밀어 넣는다.
      // 알림 꺼짐 안내보다 아래 층이라 두 상태가 겹쳐도 안내를 누를 수 있다.
      if store.authFlow.showsSignUpCover {
        AuthCoordinatorView(
          store: store.scope(
            state: \.authFlow,
            action: \.auth
          ),
          sheet: .onboarding
        )
        .background(FestiCoreSemanticColor.backgroundNormal.color)
        .transition(.move(edge: .trailing))
      }
    }
    .animation(
      .easeInOut(duration: 0.3),
      value: store.authFlow.showsSignUpCover
    )
    .overlay {
      // 알림 꺼짐 안내는 가입 정보 덮개 위에 띄운다. 첫 진입 흐름이 덮는 동안은 리듀서가 표시를 미룬다.
      Color.clear
        .fcAlert($store.scope(
          state: \.notificationSettingsAlert,
          action: \.notificationSettingsAlert
        ))
    }
    .animation(
      .easeInOut(duration: 0.35),
      value: store.authFlow.coversMainTab
    )
    .fcModal(
      item: authSheet,
      height: authSheet.wrappedValue == .onboarding ? .fraction(1) : .auto,
      showsGrabber: authSheet.wrappedValue != .onboarding
    ) { sheet in
      authSheetContent(sheet)
    }
    .onPreferenceChange(FCModalPresentedKey.self) { isModalPresented = $0 }
  }
}

private extension MainTabView {
  var isTabBarHidden: Bool {
    return store.shouldHideTabBar || isModalPresented
  }

  /// 시트가 떠 있으면 탭바 자리를 비워 탭 화면을 화면 아래 끝까지 늘린다.
  /// 탭 화면의 NavigationStack이 자기 영역 밖을 잘라, 시트를 탭바 자리까지 늘려 그려도 그 부분이 보이지 않았다.
  var reservesTabBarSpace: Bool {
    return store.shouldReserveTabBarSpace && !isModalPresented
  }

  /// 탭바 자리를 남겨 둔 동안 탭 화면 안의 팝업이 그 자리와 하단 안전 영역까지 덮게 한다.
  var modalBottomExtension: FCModalBottomExtension {
    guard reservesTabBarSpace else { return .zero }
    return FCModalBottomExtension(
      height: tabBarHeight + safeAreaBottom,
      safeAreaBottom: safeAreaBottom
    )
  }

  /// 인증 시트 내용(로그인·이전 확인·재시도). 가입 정보는 시트가 아니라 전체 화면 덮개(`showsSignUpCover`)에서 그린다.
  func authSheetContent(_ sheet: AuthCoordinatorView.Sheet) -> some View {
    return ZStack {
      AuthCoordinatorView(
        store: store.scope(
          state: \.authFlow,
          action: \.auth
        ),
        sheet: sheet
      )
      .id(sheet)
      .transition(.asymmetric(
        insertion: .move(edge: .trailing),
        removal: .move(edge: .leading)
      ))
    }
    .clipped()
    .animation(
      .easeInOut(duration: 0.3),
      value: sheet
    )
  }

  /// 첫 진입 화면 위로 가입 정보(S14 B)를 push처럼 오른쪽에서 밀어 넣고, 그 뒤 C~E는 가입 스택 안에서 push한다.
  @ViewBuilder
  func launchFlow() -> some View {
    ZStack {
      LoginView(store: store.scope(
        state: \.authFlow.login,
        action: \.auth.login
      ))
      if store.authFlow.showsLaunchSignUp {
        AuthCoordinatorView(
          store: store.scope(
            state: \.authFlow,
            action: \.auth
          ),
          sheet: .onboarding
        )
        .background(FestiCoreSemanticColor.backgroundNormal.color)
        .transition(.move(edge: .trailing))
      }
    }
    .animation(
      .easeInOut(duration: 0.3),
      value: store.authFlow.showsLaunchSignUp
    )
  }

  /// 인증 흐름의 표시 상태를 시트 바인딩으로 바꾼다. 시트를 내리면 흐름을 닫는다.
  var authSheet: Binding<AuthCoordinatorView.Sheet?> {
    return Binding(
      get: {
        // 가입 정보·기수 설정은 시트가 아니라 메인 탭을 덮는 전체 화면에서 그린다(첫 진입·로그인 시트 모두).
        guard !store.authFlow.showsLaunchSignUp, !store.authFlow.showsSignUpCover else { return nil }
        return AuthCoordinatorView.Sheet(store.authFlow.presentation)
      },
      set: { value in
        if value == nil { store.send(.auth(.view(.dismissFlow))) }
      }
    )
  }

  /// 선택한 탭의 화면만 만든다. 탭 상태는 스토어에 남아 있어 다시 돌아와도 유지된다.
  @ViewBuilder
  var tabContent: some View {
    switch store.selectedTab {
    case .live:
      FestivalCoordinatorView(
        store: store.scope(
          state: \.festivalState,
          action: \.festival
        )
      )

    case .timetable:
      timetableView

    case .flag:
      FlagCoordinatorView(store: store.scope(
        state: \.flagCoordinatorState,
        action: \.flagCoordinator
      ))

    case .my:
      profileView
    }
  }

  var profileView: some View {
    ProfileCoordinatorView(store: store.scope(
      state: \.profileCoordinatorState,
      action: \.profileCoordinator
    ))
  }

  var timetableView: some View {
    TimetableCoordinatorView(store: store.scope(
      state: \.timetableCoordinatorState,
      action: \.timetableCoordinator
    ))
  }
}

#Preview {
  MainTabView(
    store: Store(initialState: MainTabCoordinator.State()) {
      MainTabCoordinator()
    }
  )
}
