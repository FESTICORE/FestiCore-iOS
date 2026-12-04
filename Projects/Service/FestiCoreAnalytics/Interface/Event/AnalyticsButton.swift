//
//  AnalyticsButton.swift
//  FestiCoreAnalyticsInterface
//
//  Created by FestiCore on 11/3/26.
//

import Foundation

public enum AnalyticsButton: String, Sendable, CaseIterable {
  // 로그인
  case loginGoogle = "login_google"
  case loginApple = "login_apple"
  case loginRetry = "login_retry"
  case launchGuestContinue = "launch_guest_continue"
  // 하단 탭
  case tabLive = "tab_live"
  case tabTimetable = "tab_timetable"
  case tabFlag = "tab_flag"
  case tabMy = "tab_my"
  // 페스티벌 목록
  case festivalLiveActivity = "festival_live_activity"
  case festivalSearch = "festival_search"
  case festivalFilter = "festival_filter"
  case festivalRefresh = "festival_refresh"
  case festivalTicket = "festival_ticket"
  case festivalDirections = "festival_directions"
  case festivalPackDownload = "festival_pack_download"
  // 깃발
  case flagSort = "flag_sort"
  case flagDiscovery = "flag_discovery"
  case flagFollow = "flag_follow"
  // 타임테이블
  case timetableSearch = "timetable_search"
  case timetableNotify = "timetable_notify"
  case timetableMineOnly = "timetable_mine_only"
  case timetableDaySelect = "timetable_day_select"
  case timetableSchedulePick = "timetable_schedule_pick"
  case timetableScheduleRetry = "timetable_schedule_retry"
  case crewCreate = "crew_create"
  case crewJoin = "crew_join"
  case crewInviteLink = "crew_invite_link"
  case crewStateShare = "crew_state_share"
  case crewGather = "crew_gather"
  case notificationOpen = "notification_open"
  case notificationRowOpen = "notification_row_open"
  case notificationPreferenceChange = "notification_preference_change"
  case prepGuideNext = "prep_guide_next"
  case prepGuideSkip = "prep_guide_skip"
  // 프로필
  case profileSettings = "profile_settings"
  case profileLogout = "profile_logout"
  case profileWithdraw = "profile_withdraw"

  // 화면별 주요 동작. 문맥은 고정 AnalyticsScreen에서만 가져온다.
  case add
  case alternate
  case back
  case block
  case cancel
  case cancelPhoto = "cancel_photo"
  case changePreference = "change_preference"
  case checkUpdates = "check_updates"
  case clearSearchHistory = "clear_search_history"
  case clearSelection = "clear_selection"
  case close
  case closeSearch = "close_search"
  case confirm
  case delete
  case discard
  case dissolve
  case finish
  case invite
  case next
  case openAccount = "open_account"
  case openActivity = "open_activity"
  case openAppearance = "open_appearance"
  case openBearer = "open_bearer"
  case openBlockedList = "open_blocked_list"
  case openClaim = "open_claim"
  case openCrew = "open_crew"
  case openEditor = "open_editor"
  case openFestivalList = "open_festival_list"
  case openFlag = "open_flag"
  case openLegal = "open_legal"
  case openLink = "open_link"
  case openLocationTerms = "open_location_terms"
  case openLockScreen = "open_lock_screen"
  case openMenu = "open_menu"
  case openNotice = "open_notice"
  case openNotifications = "open_notifications"
  case openPack = "open_pack"
  case openPinnedFlag = "open_pinned_flag"
  case openPlan = "open_plan"
  case openPrivacy = "open_privacy"
  case openReport = "open_report"
  case openSet = "open_set"
  case openSources = "open_sources"
  case openSwitcher = "open_switcher"
  case openSystemSettings = "open_system_settings"
  case openTerms = "open_terms"
  case openTransfer = "open_transfer"
  case openZone = "open_zone"
  case pause
  case removeMember = "remove_member"
  case removeSearchHistory = "remove_search_history"
  case renewInvite = "renew_invite"
  case restart
  case resume
  case retry
  case retrySchedule = "retry_schedule"
  case retrySend = "retry_send"
  case save
  case select
  case selectAll = "select_all"
  case selectDay = "select_day"
  case selectFestival = "select_festival"
  case selectSort = "select_sort"
  case selectTab = "select_tab"
  case selectTag = "select_tag"
  case selectZone = "select_zone"
  case showAll = "show_all"
  case showMore = "show_more"
  case skip
  case start
  case stop
  case swipePage = "swipe_page"
  case submit
  case unblock
  case update
  case openGather = "open_gather"
  case signIn = "sign_in"
  case hideGuide = "hide_guide"
  case refresh
  case download
}
