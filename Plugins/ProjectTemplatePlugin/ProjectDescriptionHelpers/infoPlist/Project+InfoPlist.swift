//
//  Project+InfoPlist.swift
//  FestiCore
//
//  Created by FestiCore on 10/22/26.
//

import ProjectDescription

public extension InfoPlist {
  static let appInfoPlist: Self = .extendingDefault(
    with: InfoPlistDictionary()
      .setCFBundleName("$(FESTICORE_DISPLAY_NAME)")
      .set("CFBundleDisplayName", .string("$(FESTICORE_DISPLAY_NAME)"))
      .setCFBundleShortVersionString("$(FESTICORE_VERSION)")
      .setCFBundleVersion("$(FESTICORE_BUILD_NUMBER)")
      .setFestiCoreEnvironment("$(FESTICORE_ENVIRONMENT)")
      .set(
        "FirebaseAutomaticScreenReportingEnabled",
        .boolean(false)
      )
      .set(
        "FIREBASE_ANALYTICS_COLLECTION_ENABLED",
        .boolean(false)
      )
      .set(
        "GOOGLE_ANALYTICS_IDFV_COLLECTION_ENABLED",
        .boolean(false)
      )
      .set(
        "GOOGLE_ANALYTICS_DEFAULT_ALLOW_AD_PERSONALIZATION_SIGNALS",
        .boolean(false)
      )
      .set("FestiCoreAPNsEnvironment", .string("$(FESTICORE_APNS_ENVIRONMENT)"))
      .setFestiCoreAPIHost("$(FESTICORE_API_HOST)")
      .setFestiCoreLegalBaseURL("$(FESTICORE_LEGAL_BASE_URL)")
      .set("GIDClientID", .string("$(GOOGLE_IOS_CLIENT_ID)"))
      .set("GIDServerClientID", .string("$(GOOGLE_CLIENT_ID)"))
      .set(
        "CFBundleURLTypes",
        .array([
          .dictionary([
            "CFBundleURLName": .string("google-oauth"),
            "CFBundleURLSchemes": .array([
              .string("$(REVERSED_CLIENT_ID)")
            ])
          ]),
          .dictionary([
            "CFBundleURLName": .string("festicore-widget"),
            "CFBundleURLSchemes": .array([
              .string("festicore")
            ])
          ])
        ])
      )
      // 가는 길의 지도 앱 설치 확인(canOpenURL). FestiCoreLocation `MapApp`의 스킴과 같게 둔다.
      .set(
        "LSApplicationQueriesSchemes",
        .array([
          .string("nmap"),
          .string("kakaomap")
        ])
      )
      .setFestiCoreMixpanelToken("$(FESTICORE_MIXPANEL_TOKEN)")
      .setFestiCoreSentryDSN("$(FESTICORE_SENTRY_DSN)")
      .set(
        "NSLocationWhenInUseUsageDescription",
        .string("귀가 카드에서 지금 위치부터 역·셔틀 정류장까지 걸어서 걸리는 시간을 Apple 지도로 계산하는 데 사용해요.")
      )
      .set("NSSupportsLiveActivities", .boolean(true))
      // 무대가 바뀔 때마다 우선순위 10 갱신을 받으므로 시스템 갱신 예산을 늘린다.
      .set(
        "NSSupportsLiveActivitiesFrequentUpdates",
        .boolean(true)
      )
      .set(
        "UIBackgroundModes",
        .array([.string("remote-notification")])
      )
      // HTTPS 등 표준 암호화만 사용한다. TestFlight 수출 규정 질문 없이 내부 배포되게 한다.
      .set("ITSAppUsesNonExemptEncryption", .boolean(false))
      .setUILaunchScreen()
      .setUISupportedInterfaceOrientations(["UIInterfaceOrientationPortrait"])
  )

  static let moduleInfoPlist: Self = .extendingDefault(with: InfoPlistDictionary())

  static let liveActivityWidgetInfoPlist: Self = .extendingDefault(
    with: InfoPlistDictionary()
      .set("CFBundleDisplayName", .string("$(FESTICORE_DISPLAY_NAME)"))
      .setCFBundleShortVersionString("$(FESTICORE_VERSION)")
      .setCFBundleVersion("$(FESTICORE_BUILD_NUMBER)")
      .setNSExtension(pointIdentifier: "com.apple.widgetkit-extension")
  )

  static let notificationServiceInfoPlist: Self = .extendingDefault(
    with: InfoPlistDictionary()
      .set("CFBundleDisplayName", .string("$(FESTICORE_DISPLAY_NAME)"))
      .setCFBundleShortVersionString("$(FESTICORE_VERSION)")
      .setCFBundleVersion("$(FESTICORE_BUILD_NUMBER)")
      .setNSExtension(
        pointIdentifier: "com.apple.usernotifications.service",
        principalClass: "$(PRODUCT_MODULE_NAME).NotificationService"
      )
  )
}
