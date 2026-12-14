//
//  FCNativeAdCard.swift
//  FestiCoreDesignKit
//
//  Created by FestiCore on 12/1/26.
//

import Foundation
import SwiftUI

/// 제공받은 광고만 그리는 v1.- 네이티브 카드.
public struct FCNativeAdCard: View {
  public enum Placement: String, CaseIterable, Hashable, Sendable {
    case festivalList
    case liveBoard
    case flagDirectory
    case flagDetail
    case packChecklist = "checklist"
    case profile
  }

  /// 신뢰하는 광고 제공자가 검증한 콘텐츠를 주입한다. 외부 링크는 웹 URL만 받는다.
  public struct Ad: Sendable {
    var advertiser: String
    var advertiserImage: Image?
    var media: Image
    var title: String
    var message: String
    var destination: URL
    var disclosureURL: URL

    public init?(
      advertiser: String,
      advertiserImage: Image? = nil,
      media: Image,
      title: String,
      message: String,
      destination: URL,
      disclosureURL: URL
    ) {
      guard Self.isWebURL(destination), Self.isWebURL(disclosureURL) else { return nil }

      self.advertiser = advertiser
      self.advertiserImage = advertiserImage
      self.media = media
      self.title = title
      self.message = message
      self.destination = destination
      self.disclosureURL = disclosureURL
    }

    private static func isWebURL(_ url: URL) -> Bool {
      let scheme = url.scheme?.lowercased()
      return (scheme == "https" || scheme == "http") && url.host()?.isEmpty == false
    }
  }

  @Environment(\.openURL) private var openURL
  private let ad: Ad

  public init(_ ad: Ad) {
    self.ad = ad
  }

  public var body: some View {
    VStack(
      alignment: .leading,
      spacing: FestiCoreSpacing.paddingP12
    ) {
      header
      HStack(
        alignment: .top,
        spacing: FestiCoreSpacing.paddingP16
      ) {
        ad.media
          .resizable()
          .scaledToFill()
          .frame(
            width: Metric.mediaSize,
            height: Metric.mediaSize
          )
          .background(FestiCoreSemanticColor.fillNormal.color)
          .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r12))
          .accessibilityHidden(true)
        VStack(
          alignment: .leading,
          spacing: FestiCoreSpacing.paddingP4
        ) {
          Text(ad.title)
            .festiCoreFont(.baseCalloutBold)
            .festiCoreLineBox(.baseCalloutBold)
            .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
            .lineLimit(1)
          Text(ad.message)
            .festiCoreFont(.baseFootnoteRegular)
            .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
            .lineLimit(2)
          Spacer(minLength: FestiCoreSpacing.paddingP4)
          FCButton("자세히 보기") { openURL(ad.destination) }
            .style(.secondary)
            .size(.medium)
            .isFullWidth(true)
        }
        .frame(minHeight: Metric.mediaSize)
      }
    }
    .padding(FestiCoreSpacing.paddingP16)
    .frame(
      maxWidth: .infinity,
      alignment: .leading
    )
    .background(
      FestiCoreSemanticColor.backgroundElevated.color,
      in: RoundedRectangle(cornerRadius: FestiCoreRadius.r16)
    )
    .accessibilityElement(children: .contain)
  }
}

public extension EnvironmentValues {
  /// 값이 없는 슬롯은 뷰나 간격을 만들지 않는다.
  @Entry var fcNativeAds: [FCNativeAdCard.Placement: AnyView] = [:]
  /// 페스티벌 목록에서 카드 3개마다 차례로 넣는 광고. 불러온 광고만 순서대로 담는다.
  @Entry var fcFestivalListAds: [AnyView] = []
  var fcAdPrivacyOptions: (@MainActor () -> Void)? {
    get { self[FCAdPrivacyOptionsKey.self] }
    set { self[FCAdPrivacyOptionsKey.self] = newValue }
  }
}

private enum FCAdPrivacyOptionsKey: EnvironmentKey {
  static let defaultValue: (@MainActor () -> Void)? = nil
}

private extension FCNativeAdCard {
  enum Metric {
    static let headerSize: CGFloat = 20
    static let badgeHeight: CGFloat = 18
    static let disclosureTarget: CGFloat = 44
    static let mediaSize: CGFloat = 120
  }

  var header: some View {
    return HStack(spacing: FestiCoreSpacing.paddingP8) {
      Text("광고")
        .festiCoreFont(.baseCaption2Bold)
        .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
        .padding(
          .horizontal,
          FestiCoreSpacing.marginM6
        )
        .frame(height: Metric.badgeHeight)
        .background(
          FestiCoreSemanticColor.fillStrong.color,
          in: RoundedRectangle(cornerRadius: FestiCoreRadius.r4)
        )
      Circle()
        .fill(FestiCoreSemanticColor.fillNormal.color)
        .overlay {
          if let advertiserImage = ad.advertiserImage {
            advertiserImage
              .resizable()
              .scaledToFill()
              .clipShape(Circle())
          }
        }
        .frame(
          width: Metric.headerSize,
          height: Metric.headerSize
        )
        .accessibilityHidden(true)
      Text(ad.advertiser)
        .festiCoreFont(.baseFootnoteRegular)
        .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
        .lineLimit(1)
        .frame(
          maxWidth: .infinity,
          alignment: .leading
        )
      Button { openURL(ad.disclosureURL) } label: {
        Text("i")
          .festiCoreFont(.baseCaption1Regular)
          .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
          .frame(
            width: Metric.headerSize,
            height: Metric.headerSize
          )
          .background(
            FestiCoreSemanticColor.fillNormal.color,
            in: Circle()
          )
          .frame(
            width: Metric.disclosureTarget,
            height: Metric.disclosureTarget
          )
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .frame(
        width: Metric.headerSize,
        height: Metric.headerSize
      )
      .accessibilityLabel("광고 정보")
    }
  }
}
