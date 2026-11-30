//
//  AnalyticsUseCaseTests.swift
//  FestiCoreAnalyticsTests
//
//  Created by FestiCore on 11/3/26.
//

import ComposableArchitecture
import Testing
@testable import FestiCoreAnalytics
@testable import FestiCoreAnalyticsInterface

struct AnalyticsUseCaseTests {
  @Test func releaseUIActionsSendOncePerProviderOnlyWithConsent() {
    let cases: [(action: AnalyticsButton, screen: AnalyticsScreen, actionValue: String, screenValue: String)] = [
      (.tabLive, .mainTab, "tab_live", "main_tab"),
      (.tabTimetable, .mainTab, "tab_timetable", "main_tab"),
      (.tabFlag, .mainTab, "tab_flag", "main_tab"),
      (.tabMy, .mainTab, "tab_my", "main_tab"),
      (.notificationOpen, .liveBoard, "notification_open", "live_board"),
      (.profileSettings, .profile, "profile_settings", "profile"),
      (.launchGuestContinue, .login, "launch_guest_continue", "login"),
      (.flagDiscovery, .liveBoard, "flag_discovery", "live_board"),
      (.timetableSchedulePick, .timetable, "timetable_schedule_pick", "timetable"),
      (.timetableScheduleRetry, .timetable, "timetable_schedule_retry", "timetable"),
      (.crewCreate, .liveBoard, "crew_create", "live_board"),
      (.notificationRowOpen, .notificationInbox, "notification_row_open", "notification_inbox"),
      (.notificationPreferenceChange, .notificationSettings, "notification_preference_change", "notification_settings"),
      (.next, .onboarding, "next", "onboarding"),
      (.closeSearch, .festivalSearch, "close_search", "festival_search"),
      (.save, .timetableSetDetail, "save", "timetable_set_detail"),
      (.retry, .authRetry, "retry", "auth_retry"),
      (.selectZone, .bearerZonePicker, "select_zone", "bearer_zone_picker"),
      (.openPrivacy, .settingsHome, "open_privacy", "settings_home"),
    ]
    let consent = LockIsolated(false)
    let firebaseEvents = LockIsolated<[AnalyticsEvent]>([])
    let mixpanelEvents = LockIsolated<[String]>([])
    let mixpanelProperties = LockIsolated<[[String: String]]>([])
    let firebase = FirebaseAnalyticsClient(
      configure: { _ in true },
      isConfigured: { true },
      setCollectionEnabled: { _ in },
      setAnalyticsConsent: { _ in },
      clearIdentity: {},
      resetAnalyticsData: {},
      registerBaseProperties: {},
      track: { event in firebaseEvents.withValue { $0.append(event) } }
    )
    let live = AnalyticsUseCase.makeLiveValue(
      firebase: firebase,
      collectionEnabled: { consent.value },
      firebaseCollectionEnabled: { consent.value },
      trackMixpanel: { name, properties in
        mixpanelEvents.withValue { $0.append(name) }
        mixpanelProperties.withValue { $0.append(properties.mapValues { ($0 as? String) ?? "<non-string>" }) }
      }
    )

    let events = cases.map { item in
      AnalyticsEvent.uiAction(
        action: item.action,
        screen: item.screen
      )
    }
    events.forEach(live.track)
    #expect(firebaseEvents.value.isEmpty)
    #expect(mixpanelEvents.value.isEmpty)

    consent.setValue(true)
    events.forEach(live.track)

    consent.setValue(false)
    events.forEach(live.track)
    #expect(firebaseEvents.value == events)
    #expect(mixpanelEvents.value == events.map { _ in "ui_action" })
    #expect(mixpanelProperties.value == cases.map { ["action": $0.actionValue, "screen": $0.screenValue] })
    for index in events.indices {
      let event = events[index]
      let item = cases[index]
      #expect(AnalyticsUseCase.eventName(event) == "ui_action")
      let properties = AnalyticsUseCase.firebaseProperties(for: event)
      #expect(properties.count == 2)
      #expect(properties["action"] as? String == item.actionValue)
      #expect(properties["screen"] as? String == item.screenValue)
    }
  }

  @Test func newUIActionsKeepSentryBreadcrumbsWithoutAddingInteractionMetrics() {
    let originalActions: Set<AnalyticsButton> = [
      .loginGoogle, .loginApple, .loginRetry,
      .tabLive, .tabTimetable, .tabFlag, .tabMy,
      .festivalLiveActivity, .festivalSearch, .festivalFilter, .festivalRefresh,
      .festivalTicket, .festivalDirections, .festivalPackDownload,
      .flagSort, .flagFollow,
      .timetableSearch, .timetableNotify, .timetableMineOnly, .timetableDaySelect,
      .crewJoin, .crewInviteLink, .crewStateShare, .crewGather,
      .notificationOpen, .prepGuideNext, .prepGuideSkip,
      .profileSettings, .profileLogout, .profileWithdraw,
    ]
    for action in AnalyticsButton.allCases {
      let event = AnalyticsEvent.uiAction(
        action: action,
        screen: .liveBoard
      )
      #expect(AnalyticsUseCase.includesSentryInteractionMetric(event) == originalActions.contains(action))
    }
    let originalScreens: Set<AnalyticsScreen> = [
      .festivalList, .festivalFlag, .flagDetail, .liveBoard, .timetable, .crew,
      .notificationInbox, .prepGuide, .profile, .web,
    ]
    for screen in AnalyticsScreen.allCases {
      let event = AnalyticsEvent.screenView(
        screen: screen,
        referrer: nil
      )
      #expect(AnalyticsUseCase.includesSentryInteractionMetric(event) == originalScreens.contains(screen))
    }
    #expect(AnalyticsUseCase.includesSentryInteractionMetric(.signUp(method: .apple)))
  }

  @Test func screenEntryEmitsOnceDuringEachVisibleInterval() {
    var visibility = AnalyticsScreenVisibility()
    let initialAppearance = visibility.appear()
    let duplicateAppearance = visibility.appear()
    visibility.disappear()
    let reopenedAppearance = visibility.appear()
    #expect(initialAppearance)
    #expect(!duplicateAppearance)
    #expect(reopenedAppearance)
  }

  @Test @MainActor func trackedActionRunsOriginalControlAndSendsOneFixedEvent() {
    let events = LockIsolated<[AnalyticsEvent]>([])
    let result = withDependencies {
      $0.analyticsUseCase.track = { event in events.withValue { $0.append(event) } }
    } operation: {
      AnalyticsScreen.festivalSearch.trackAction(.closeSearch) { 1 }
    }
    #expect(result == 1)
    #expect(events.value == [.uiAction(
      action: .closeSearch,
      screen: .festivalSearch
    )])
  }

  @Test func firebaseEventsRequireConsentProductionAndInitialization() {
    let collectionEnabled = LockIsolated(true)
    let firebaseCollectionEnabled = LockIsolated(false)
    let configured = LockIsolated(false)
    let calls = LockIsolated<[String]>([])
    let firebase = FirebaseAnalyticsClient(
      configure: { _ in false },
      isConfigured: { configured.value },
      setCollectionEnabled: { _ in },
      setAnalyticsConsent: { _ in },
      clearIdentity: { calls.withValue { $0.append("clear") } },
      resetAnalyticsData: { calls.withValue { $0.append("reset") } },
      registerBaseProperties: { calls.withValue { $0.append("base") } },
      track: { event in calls.withValue { $0.append(AnalyticsUseCase.eventName(event)) } }
    )
    let live = AnalyticsUseCase.makeLiveValue(
      firebase: firebase,
      collectionEnabled: { collectionEnabled.value },
      firebaseCollectionEnabled: { firebaseCollectionEnabled.value }
    )
    configured.setValue(true)
    live.registerBaseProperties()
    live.track(.signUp(method: .google))
    firebaseCollectionEnabled.setValue(true)
    configured.setValue(false)
    live.registerBaseProperties()
    live.track(.signUp(method: .google))
    live.reset()
    #expect(calls.value.isEmpty)

    configured.setValue(true)
    live.registerBaseProperties()
    live.identify(
      "test-user@example.invalid",
      "free text"
    )
    live.track(.screenView(
      screen: .profile,
      referrer: nil
    ))
    collectionEnabled.setValue(false)
    firebaseCollectionEnabled.setValue(false)
    live.registerBaseProperties()
    live.identify(
      "blocked-user",
      "google"
    )
    live.track(.signUp(method: .google))
    live.reset()
    #expect(calls.value == ["base", "screen_view", "clear", "reset"])
  }

  @Test func firebaseScreenEventUsesGA4ScreenParameters() {
    let event = AnalyticsEvent.screenView(
      screen: .profile,
      referrer: nil
    )
    let parameters = AnalyticsUseCase.firebaseProperties(for: event)
    #expect(parameters["screen_name"] as? String == "profile")
    #expect(parameters["screen_class"] as? String == "profile")
    #expect(parameters["screen"] == nil)
    #expect(parameters["referrer_screen"] == nil)
  }

  @Test func firebaseMapsOnlyTheAllowedScalarsForEveryEvent() {
    let cases: [(event: AnalyticsEvent, name: String, expected: [String: AnyHashable])] = [
      (.signUp(method: .apple), "sign_up", ["method": "apple"]),
      (
        .screenView(
          screen: .liveBoard,
          referrer: .festivalList
        ),
        "screen_view",
        ["screen_name": "live_board", "screen_class": "live_board", "referrer_screen": "festival_list"]
      ),
      (
        .uiAction(
          action: .profileLogout,
          screen: .profile
        ),
        "ui_action",
        ["action": "profile_logout", "screen": "profile"]
      ),
      (
        .flagFollow(.init(
          flagID: "private-flag",
          isFollowing: true
        )),
        "flag_follow",
        ["is_following": 1]
      ),
      (
        .flagFollow(.init(
          flagID: "private-flag",
          isFollowing: false
        )),
        "flag_follow",
        ["is_following": 0]
      ),
      (
        .timetableAction(.init(
          action: .setOpen,
          festivalID: "private-festival",
          setID: "private-set"
        )),
        "timetable_action",
        ["action": "set_open"]
      ),
      (
        .packSync(.init(
          festivalID: "private-festival",
          result: .updated
        )),
        "pack_sync",
        ["result": "updated"]
      ),
      (.festivalJourney(.init(action: .searchSubmitted)), "festival_journey", ["action": "search_submitted"]),
      (.crewAction(.init(action: .joined)), "crew_action", ["action": "joined", "result": "success"]),
      (.liveActivityAction(.init(action: .started)), "live_activity_action", ["action": "started", "result": "success"])
    ]
    for testCase in cases {
      #expect(AnalyticsUseCase.eventName(testCase.event) == testCase.name)
      let parameters = AnalyticsUseCase.firebaseProperties(for: testCase.event)
      #expect(parameters.values.allSatisfy { $0 is String || $0 is Int })
      #expect(parameters.compactMapValues { $0 as? AnyHashable } == testCase.expected)
    }
  }

  @Test func eventNamesAreSnakeCase() {
    let events: [(AnalyticsEvent, String)] = [
      (.signUp(method: .apple), "sign_up"),
      (.screenView(screen: .login, referrer: nil), "screen_view"),
      (.uiAction(action: .flagSort, screen: .festivalFlag), "ui_action"),
      (.flagFollow(.init(flagID: "flag", isFollowing: true)), "flag_follow"),
      (.timetableAction(.init(action: .setOpen, festivalID: "fst")), "timetable_action"),
      (.packSync(.init(festivalID: "fst", result: .updated)), "pack_sync")
    ]

    for (event, name) in events {
      #expect(AnalyticsUseCase.eventName(event) == name)
    }
  }

  @Test func screenViewSendsReferrerOnlyWhenPresent() {
    let withoutReferrer = AnalyticsUseCase.eventProperties(.screenView(screen: .festivalList, referrer: nil))
    #expect(withoutReferrer.count == 1)
    #expect(withoutReferrer["screen"] as? String == "festival_list")

    let withReferrer = AnalyticsUseCase.eventProperties(.screenView(screen: .liveBoard, referrer: .festivalList))
    #expect(withReferrer["screen"] as? String == "live_board")
    #expect(withReferrer["referrer"] as? String == "festival_list")
  }

  @Test func eventPropertiesUseSnakeCaseKeys() {
    #expect(AnalyticsUseCase.eventProperties(.signUp(method: .google))["method"] as? String == "google")

    let uiAction = AnalyticsUseCase.eventProperties(.uiAction(action: .profileLogout, screen: .profile))
    #expect(uiAction["action"] as? String == "profile_logout")
    #expect(uiAction["screen"] as? String == "profile")

    let follow = AnalyticsUseCase.eventProperties(.flagFollow(.init(flagID: "flag", isFollowing: false)))
    #expect(follow.count == 1)
    #expect(follow["flag_id"] == nil)
    #expect(follow["is_following"] as? Bool == false)

    let timetable = AnalyticsUseCase.eventProperties(.timetableAction(.init(action: .scheduleToggle, festivalID: "fst")))
    #expect(timetable.count == 1)
    #expect(timetable["action"] as? String == "schedule_toggle")
    #expect(timetable["festival_id"] == nil)
    let setOpen = AnalyticsUseCase.eventProperties(.timetableAction(.init(action: .setOpen, festivalID: "fst", setID: "set")))
    #expect(setOpen.count == 1)
    #expect(setOpen["set_id"] == nil)

    let pack = AnalyticsUseCase.eventProperties(.packSync(.init(festivalID: "fst", result: .notModified)))
    #expect(pack.count == 1)
    #expect(pack["festival_id"] == nil)
    #expect(pack["result"] as? String == "not_modified")
  }

  @Test func rawValuesAreUniqueSnakeCase() {
    let names = AnalyticsScreen.allCases.map(\.rawValue) + AnalyticsButton.allCases.map(\.rawValue)
    #expect(Set(AnalyticsScreen.allCases.map(\.rawValue)).count == AnalyticsScreen.allCases.count)
    #expect(Set(AnalyticsButton.allCases.map(\.rawValue)).count == AnalyticsButton.allCases.count)
    #expect(names.allSatisfy { $0 == $0.lowercased() && !$0.contains(" ") })
  }

  @Test func baseSuperPropertiesCarryPlatformAndVersion() {
    let properties = AnalyticsUseCase.baseSuperProperties()
    #expect(Set(properties.keys) == ["os_type", "app_version", "build", "environment"])
    #expect(properties["os_type"] as? String == "ios")
  }

  @Test func unregisteredTestValueReportsIssues() {
    @Dependency(\.analyticsUseCase) var analyticsUseCase

    withKnownIssue {
      analyticsUseCase.identify("user", "apple")
    }
    withKnownIssue {
      analyticsUseCase.track(.screenView(screen: .login, referrer: nil))
    }
    withKnownIssue {
      analyticsUseCase.reset()
    }
    // 테스트 호스트 앱 시작 시 호출되므로 이슈를 남기지 않는다.
    analyticsUseCase.registerBaseProperties()
  }

  @Test func previewValueDoesNotReportIssues() {
    let analyticsUseCase = AnalyticsUseCase.previewValue
    analyticsUseCase.registerBaseProperties()
    analyticsUseCase.identify("user", nil)
    analyticsUseCase.track(.screenView(screen: .profile, referrer: nil))
    analyticsUseCase.reset()
  }
}
