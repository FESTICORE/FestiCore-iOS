//
//  FestiCoreAdConfigurationTests.swift
//  FestiCoreAdsTests
//
//  Created by FestiCore on 12/2/26.
//

import Foundation
import Testing
@testable import FestiCoreAds

struct FestiCoreAdConfigurationTests {
  @Test
  func stageAndProdHostsUseHTTPSWithoutExtraPath() {
    #expect(
      FestiCoreAdConfiguration.endpoint(host: "festicore.up.railway.app")?.absoluteString
        == "https://festicore.up.railway.app/api/v1/config/ads"
    )
    #expect(FestiCoreAdConfiguration.endpoint(host: "") == nil)
  }

  @Test
  func successAllowsEverySupportedPlacement() throws {
    let data = Data("""
      {"code":"SUCCESS","message":"OK","data":{"provider":"admob","enabled":true,"placements":[
        "festivalList","liveBoard","flagDirectory","flagDetail","checklist","profile","profile"
      ]}}
      """.utf8)

    #expect(try FestiCoreAdConfiguration.permittedPlacements(in: data) == [
      .festivalList, .liveBoard, .flagDirectory, .flagDetail, .packChecklist, .profile
    ])
  }

  @Test(arguments: [
    #"{"code":"SUCCESS","message":"OK","data":{"provider":"admob","enabled":false,"placements":["profile"]}}"#,
    #"{"code":"SUCCESS","message":"OK","data":{"provider":"other","enabled":true,"placements":["profile"]}}"#,
    #"{"code":"ERROR","message":"OK","data":{"provider":"admob","enabled":true,"placements":["profile"]}}"#,
    #"{"code":"SUCCESS","message":"OK","data":{"provider":"admob","enabled":true,"placements":["profile","unknown"]}}"#
  ])
  func rejectsDisabledUnrecognizedOrFailedConfiguration(json: String) throws {
    #expect(try FestiCoreAdConfiguration.permittedPlacements(in: Data(json.utf8)).isEmpty)
  }
}
