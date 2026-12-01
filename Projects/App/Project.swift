//
//  Project.swift
//  FestiCore
//
//  Created by FestiCore on 10/22/26.
//

import DependencyPlugin
import DependencyPackagePlugin
import ProjectTemplatePlugin

import ProjectDescription
import Foundation

let adMode = ProjectDescription.Environment.festicoreAdMode.getString(default: "")
let configuredAdAppID = ProjectDescription.Environment.festicoreAdmobAppId.getString(default: "")
let configuredAdUnitID = ProjectDescription.Environment.festicoreAdmobNativeUnitId.getString(default: "")
let publisherPrefix = "ca-app-pub-3940256099942544"
let appID = adMode == "stage-test" ? "\(publisherPrefix)~1458002511" : configuredAdAppID
let unitID = adMode == "stage-test" ? "\(publisherPrefix)/3986624511" : configuredAdUnitID
let validProdIDs = !appID.hasPrefix(publisherPrefix) && !unitID.hasPrefix(publisherPrefix)
  && appID.range(
    of: #"^ca-app-pub-[0-9]{16}~[0-9]{10}$"#,
    options: .regularExpression
  ) != nil
  && unitID.range(
    of: #"^ca-app-pub-[0-9]{16}/[0-9]{10}$"#,
    options: .regularExpression
  ) != nil
  && appID.split(separator: "~").first == unitID.split(separator: "/").first
let includesAds = adMode == "stage-test" || (adMode == "production" && validProdIDs)
let adsDependencies: [TargetDependency] = includesAds ? [
  .external(name: "GoogleMobileAds"),
  .external(name: "GoogleUserMessagingPlatform")
] : []
let appInfoPlist: InfoPlist = {
  guard includesAds, case let .extendingDefault(info) = InfoPlist.appInfoPlist else {
    return .appInfoPlist
  }
  var configuredInfo = info
  configuredInfo["GADApplicationIdentifier"] = .string(appID)
  configuredInfo["GADDelayAppMeasurementInit"] = .boolean(true)
  configuredInfo["FestiCoreAdMode"] = .string(adMode)
  configuredInfo["FestiCoreAdNativeUnitID"] = .string(unitID)
  configuredInfo["SKAdNetworkItems"] = .array(skAdNetworkIdentifiers.map {
    .dictionary(["SKAdNetworkIdentifier": .string($0)])
  })
  return .extendingDefault(with: configuredInfo)
}()

let project = Project.makeAppModule(
  name: Project.Environment.appName,
  bundleId: .mainBundleID(),
  settings: .appMainSettings(
    includesAds: includesAds,
    stageTestAds: adMode == "stage-test"
  ),
  dependencies: [
    .feature(.assembly),
    .domain(.auth, .interface),
    .domain(.festival, .interface),
    .domain(.timetable, .interface),
    .service(.auth, .interface),
    .core(.network, .interface),
    .core(.storage, .interface),
    .ui(.designSystem),
    .ui(.sharedUI),
    .ui(.animation),
    .ui(.liveActivity),
    .core(.logger),
    .core(.utility),
    .core(.assembly),
    .service(.analytics),
    .service(.analytics, .interface),
    .service(.assembly),
    .service(.config),
    .service(.device, .interface),
    .widget(.liveActivity),
    .appExtension(.notificationService),
    .SPM.composableArchitecture,
    .SPM.tcaFlow,
    .SPM.dependencies,
    .SPM.sharing
  ] + adsDependencies,
  sources: ["Sources/**"],
  resources: ["Resources/**"],
  infoPlist: appInfoPlist,
  entitlements: .file(path: "../../Entitlements/FestiCore.entitlements"),
  hasTests: true,
  testDependencies: [
    .domain(.festival),
    .feature(.timetable)
  ],
  hasUITests: true
)

// Google의 최신 광고 전환 네트워크 목록, 2026-12-02.
private var skAdNetworkIdentifiers: [String] {
  return [
    "cstr6suwn9.skadnetwork",
    "4fzdc2evr5.skadnetwork",
    "2fnua5tdw4.skadnetwork",
    "ydx93a7ass.skadnetwork",
    "p78axxw29g.skadnetwork",
    "v72qych5uu.skadnetwork",
    "ludvb6z3bs.skadnetwork",
    "cp8zw746q7.skadnetwork",
    "3sh42y64q3.skadnetwork",
    "c6k4g5qg8m.skadnetwork",
    "s39g8k73mm.skadnetwork",
    "wg4vff78zm.skadnetwork",
    "3qy4746246.skadnetwork",
    "f38h382jlk.skadnetwork",
    "hs6bdukanm.skadnetwork",
    "mlmmfzh3r3.skadnetwork",
    "v4nxqhlyqp.skadnetwork",
    "wzmmz9fp6w.skadnetwork",
    "su67r6k2v3.skadnetwork",
    "yclnxrl5pm.skadnetwork",
    "t38b2kh725.skadnetwork",
    "7ug5zh24hu.skadnetwork",
    "gta9lk7p23.skadnetwork",
    "vutu7akeur.skadnetwork",
    "y5ghdn5j9k.skadnetwork",
    "v9wttpbfk9.skadnetwork",
    "n38lu8286q.skadnetwork",
    "47vhws6wlr.skadnetwork",
    "kbd757ywx3.skadnetwork",
    "9t245vhmpl.skadnetwork",
    "a2p9lx4jpn.skadnetwork",
    "22mmun2rn5.skadnetwork",
    "44jx6755aq.skadnetwork",
    "k674qkevps.skadnetwork",
    "4468km3ulz.skadnetwork",
    "2u9pt9hc89.skadnetwork",
    "8s468mfl3y.skadnetwork",
    "klf5c3l5u5.skadnetwork",
    "ppxm28t8ap.skadnetwork",
    "kbmxgpxpgc.skadnetwork",
    "uw77j35x4d.skadnetwork",
    "578prtvx9j.skadnetwork",
    "4dzt52r2t5.skadnetwork",
    "tl55sbb4fm.skadnetwork",
    "c3frkrj4fj.skadnetwork",
    "e5fvkxwrpn.skadnetwork",
    "8c4e2ghe7u.skadnetwork",
    "3rd42ekr43.skadnetwork",
    "97r2b46745.skadnetwork",
    "3qcr597p9d.skadnetwork",
  ]
}
