//
//  NetworkContainer.swift
//  ServiceAssembly
//
//  Created by FestiCore on 10/22/26.
//

import CoreAssembly
import FestiCoreAuth
import FestiCoreAuthInterface
import FestiCoreDevice
import FestiCoreDeviceInterface
import FestiCoreFestivalCatalog
import FestiCoreMetrics
import FestiCoreMetricsInterface
import FestivalDomainInterface
import FestiCoreNetworkInterface
import FestiCoreNetwork
import FestiCorePack
import FestiCorePackInterface
import FestiCoreStorage
import Dependencies
import Foundation

public enum NetworkContainer {
  private static let assembly = makeAssembly()

  public static var authenticatedClient: any FestiCoreNetworkClient { assembly.authenticatedClient }
  public static var authService: any AuthService { assembly.authService }
  public static var liveActivityRegistrationService: any LiveActivityRegistrationService {
    assembly.liveActivityRegistrationService
  }
  public static var deviceRegistrationService: any DeviceRegistrationService {
    assembly.deviceRegistrationService
  }
  public static var deviceNotificationSettingsService: any DeviceNotificationSettingsService {
    assembly.deviceNotificationSettingsService
  }
  public static var metricsRecorder: any MetricsRecorder {
    return assembly.metricsRecorder
  }
  public static var packSyncService: any PackSyncService { assembly.packSyncService }
  public static var festivalCatalogService: any FestivalCatalogService { assembly.festivalCatalogService }
  public static var festivalLiveBoardService: any FestivalLiveBoardService { assembly.festivalLiveBoardService }
  public static var festivalOfficialNewsService: any FestivalOfficialNewsService {
    return assembly.festivalOfficialNewsService
  }
  public static var festivalFlagFollowService: any FestivalFlagFollowService { assembly.festivalFlagFollowService }
  public static var festivalScheduleService: any FestivalScheduleService { assembly.festivalScheduleService }

  private static func makeAssembly() -> Assembly {
    let storage = StorageAssembly.secureStorage()
    let auth = AuthFactory.make(
      refreshClient: NetworkAssembly.plainClient(),
      storage: storage
    )
    let deviceRegistrationService = NetworkDeviceRegistrationService(
      client: auth.authenticatedClient,
      storage: storage,
      userSession: {
        guard let id = await auth.authenticatedSessionID,
              let userID = await auth.currentUserID else { return nil }
        return DeviceUserSession(
          id: id,
          userID: userID
        )
      }
    )
    let metricsRecorder = NetworkMetricsRecorder(
      client: NetworkAssembly.plainClient(),
      deviceID: { try await deviceRegistrationService.installationDeviceID() },
      currentFestivalID: {
        @Dependency(\.festivalSelectionStore) var selectionStore
        return selectionStore.load()
      }
    )
    return Assembly(
      authenticatedClient: auth.authenticatedClient,
      authService: auth,
      deviceRegistrationService: deviceRegistrationService,
      metricsRecorder: metricsRecorder,
      deviceNotificationSettingsService: NetworkDeviceNotificationSettingsService(
        client: auth.authenticatedClient,
        registration: deviceRegistrationService
      ),
      liveActivityRegistrationService: NetworkLiveActivityRegistrationService(client: auth.authenticatedClient),
      packSyncService: NetworkPackSyncService(
        cacheDirectory: packCacheDirectory,
        database: StorageFactory.persistentDatabaseWriter,
        client: NetworkAssembly.webSocketClient(),
        metrics: metricsRecorder
      ),
      festivalCatalogService: NetworkFestivalCatalogService(
        client: NetworkAssembly.plainClient(),
        cacheURL: packCacheDirectory.deletingLastPathComponent().appendingPathComponent("festival-catalog.json"),
        baseURL: NetworkClientFactory.bundleBaseURL
      ),
      festivalLiveBoardService: NetworkFestivalLiveBoardService(
        client: auth.authenticatedClient,
        auth: auth,
        device: deviceRegistrationService,
        baseURL: NetworkClientFactory.bundleBaseURL,
        metrics: metricsRecorder
      ),
      festivalOfficialNewsService: NetworkFestivalOfficialNewsService(client: NetworkAssembly.plainClient()),
      festivalFlagFollowService: NetworkFestivalFlagFollowService(client: auth.authenticatedClient, auth: auth),
      festivalScheduleService: NetworkFestivalScheduleService(client: auth.authenticatedClient)
    )
  }

  private static var packCacheDirectory: URL {
    let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
        .appendingPathComponent("Library/Application Support", isDirectory: true)
    return applicationSupport.appendingPathComponent("FestiCore/Packs", isDirectory: true)
  }
}

private extension NetworkContainer {
  struct Assembly {
    let authenticatedClient: any FestiCoreNetworkClient
    let authService: any AuthService
    let deviceRegistrationService: any DeviceRegistrationService
    let metricsRecorder: any MetricsRecorder
    let deviceNotificationSettingsService: any DeviceNotificationSettingsService
    let liveActivityRegistrationService: any LiveActivityRegistrationService
    let packSyncService: any PackSyncService
    let festivalCatalogService: any FestivalCatalogService
    let festivalLiveBoardService: any FestivalLiveBoardService
    let festivalOfficialNewsService: any FestivalOfficialNewsService
    let festivalFlagFollowService: any FestivalFlagFollowService
    let festivalScheduleService: any FestivalScheduleService
  }
}
