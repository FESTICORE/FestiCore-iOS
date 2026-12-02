//
//  AnalyticsScreen.swift
//  FestiCoreAnalyticsInterface
//
//  Created by FestiCore on 11/3/26.
//

import Foundation

public enum AnalyticsScreen: String, Sendable, CaseIterable {
  case splash
  case login
  case signUp = "sign_up"
  /// 하단 탭의 ui_action에서 쓰는 공통 진입면.
  case mainTab = "main_tab"
  case festivalList = "festival_list"
  case festivalSearch = "festival_search"
  case festivalFlag = "festival_flag"
  case flagDetail = "flag_detail"
  case liveBoard = "live_board"
  case timetable
  case crew
  case notificationInbox = "notification_inbox"
  case notificationSettings = "notification_settings"
  case zoneMap = "zone_map"
  case prepGuide = "prep_guide"
  case profile
  case accountSettings = "account_settings"
  case web
  case onboarding
  case loginSheet = "login_sheet"
  case bearerActivityPicker = "bearer_activity_picker"
  case bearerBoard = "bearer_board"
  case bearerZonePicker = "bearer_zone_picker"
  case bearerClaim = "bearer_claim"
  case bearerPlanPick = "bearer_plan_pick"
  case bearerProfile = "bearer_profile"
  case bearerRegister = "bearer_register"
  case bearerRoleChoice = "bearer_role_choice"
  case bearerFestivalTransfer = "bearer_festival_transfer"
  case crewJoin = "crew_join"
  case crewMenu = "crew_menu"
  case flagReport = "flag_report"
  case crewCreate = "crew_create"
  case crewGather = "crew_gather"
  case festivalSwitcher = "festival_switcher"
  case nicknameEdit = "nickname_edit"
  case appearanceSettings = "appearance_settings"
  case lockScreenSettings = "lock_screen_settings"
  case pinnedFlagPicker = "pinned_flag_picker"
  case noticeDetail = "notice_detail"
  case noticeList = "notice_list"
  case packDetail = "pack_detail"
  case prepChecklist = "prep_checklist"
  case settingsHome = "settings_home"
  case blockedList = "blocked_list"
  case schedulePick = "schedule_pick"
  case timetableSetDetail = "timetable_set_detail"
  case timetableSetList = "timetable_set_list"
  case authMigration = "auth_migration"
  case authRetry = "auth_retry"
}
