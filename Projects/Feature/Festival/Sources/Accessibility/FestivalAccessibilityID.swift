//
//  FestivalAccessibilityID.swift
//  Festival
//
//  Created by FestiCore on 11/2/26.
//

/// Festival 화면의 UI 테스트·접근성 식별자
enum FestivalAccessibilityID {
  static let listSkeleton = "festivalListSkeleton"
  static let searchSkeleton = "festivalSearchSkeleton"
  static let liveBoardSkeleton = "festivalLiveBoardSkeleton"
  static let flagDetailSkeleton = "festivalFlagDetailSkeleton"
  static let flagDetailTransfer = "festivalFlagDetailTransfer"
  static let flagDetailInvite = "festivalFlagDetailInvite"
  static let flagDetailDelete = "festivalFlagDetailDelete"

  static func card(_ festivalID: String) -> String {
    "festivalCard_\(festivalID)"
  }
}
