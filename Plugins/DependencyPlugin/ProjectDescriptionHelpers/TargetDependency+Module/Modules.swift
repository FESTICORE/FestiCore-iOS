//
//  Modules.swift
//  FestiCore
//
//  Created by FestiCore on 10/22/26.
//

import ProjectDescription

public enum FeatureModule: String, CaseIterable {
  case assembly = "FeatureAssembly"
  case auth = "Auth"
  case bearer = "Bearer"
  case festival = "Festival"
  case onboarding = "Onboarding"
  case profile = "Profile"
  case timetable = "Timetable"
  case web = "Web"

  var path: Path { .relativeToFeature(rawValue) }
}

public enum CoreModule: String, CaseIterable {
  case assembly = "CoreAssembly"
  case location = "FestiCoreLocation"
  case logger = "FestiCoreLogger"
  case network = "FestiCoreNetwork"
  case storage = "FestiCoreStorage"
  case utility = "FestiCoreUtility"

  var path: Path { .relativeToCore(rawValue) }
}

public enum DomainModule: String, CaseIterable {
  case appUpdate = "AppUpdateDomain"
  case auth = "AuthDomain"
  case bearer = "BearerDomain"
  case festival = "FestivalDomain"
  case notice = "NoticeDomain"
  case timetable = "TimetableDomain"
  case userNotification = "UserNotificationDomain"

  var path: Path { .relativeToDomain(rawValue) }
}

public enum UIModule: String, CaseIterable {
  case animation = "FestiCoreAnimation"
  case designSystem = "FestiCoreDesignKit"
  case liveActivity = "FestiCoreLiveActivity"
  case sharedUI = "FestiCoreSharedUI"

  var path: Path { .relativeToUI(rawValue) }
}

public enum WidgetModule: String, CaseIterable {
  case liveActivity = "FestiCoreWidget"

  var path: Path { .relativeToWidget(rawValue) }
  var targetName: String { "FestiCoreLiveActivityExtension" }
}

public enum ExtensionModule: String, CaseIterable {
  case notificationService = "FestiCoreNotificationService"

  var path: Path { .relativeToExtension(rawValue) }
  var targetName: String { "FestiCoreNotificationServiceExtension" }
}

public enum ServiceModule: String, CaseIterable {
  case ads = "FestiCoreAds"
  case api = "API"
  case apiEndpoint = "APIEndpoint"
  case analytics = "FestiCoreAnalytics"
  case auth = "FestiCoreAuth"
  case config = "FestiCoreConfig"
  case festivalCatalog = "FestiCoreFestivalCatalog"
  case device = "FestiCoreDevice"
  case metrics = "FestiCoreMetrics"
  case pack = "FestiCorePack"
  case assembly = "ServiceAssembly"

  var path: Path { .relativeToService(rawValue) }
}
