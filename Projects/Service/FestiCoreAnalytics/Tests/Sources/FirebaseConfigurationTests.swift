//
//  FirebaseConfigurationTests.swift
//  FestiCoreAnalyticsTests
//
//  Created by FestiCore on 11/28/26.
//

import Foundation
import Testing
@testable import FestiCoreConfig

struct FirebaseConfigurationTests {
  @Test func loggerLevelsFollowKnownEnvironmentsAndPreserveSDKDefaults() {
    #expect(FirebaseConfiguration.loggerLevel(environment: "stage") == .notice)
    #expect(FirebaseConfiguration.loggerLevel(environment: "production") == .error)
    #expect(FirebaseConfiguration.loggerLevel(environment: nil) == nil)
    #expect(FirebaseConfiguration.loggerLevel(environment: "unknown") == nil)
  }

  @Test func optionsRejectMissingAndMalformedConfigurationBeforeStartingFirebase() throws {
    #expect(FirebaseConfiguration.options(at: nil) == nil)

    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    #expect(FirebaseConfiguration.options(at: url) == nil)
    defer { try? FileManager.default.removeItem(at: url) }

    let invalidOptions: [[String: Any]] = [
      ["GOOGLE_APP_ID": "malformed", "GCM_SENDER_ID": "123"],
      ["GOOGLE_APP_ID": "1:123:ios:ca5e"],
      ["GOOGLE_APP_ID": 123, "GCM_SENDER_ID": "123"]
    ]
    for plist in invalidOptions {
      let data = try PropertyListSerialization.data(
        fromPropertyList: plist,
        format: .xml,
        options: 0
      )
      try data.write(to: url)
      #expect(FirebaseConfiguration.options(at: url) == nil)
    }

    let data = try PropertyListSerialization.data(
      fromPropertyList: ["GOOGLE_APP_ID": "1:123:ios:ca5e", "GCM_SENDER_ID": "123"],
      format: .xml,
      options: 0
    )
    try data.write(to: url)
    #expect(FirebaseConfiguration.options(at: url) != nil)
    #expect(!FirebaseConfiguration.isConfigured)
  }
}
