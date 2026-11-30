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
}
