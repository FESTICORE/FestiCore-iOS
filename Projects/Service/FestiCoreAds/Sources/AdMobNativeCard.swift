//
//  AdMobNativeCard.swift
//  FestiCoreAds
//
//  Created by FestiCore on 12/2/26.
//

#if FESTICORE_ADMOB_SDK
import FestiCoreDesignKit
import GoogleMobileAds
import SwiftUI
import UIKit

/// Figma 카드의 실제 광고 자산과 클릭·노출은 Google NativeAdView가 관리한다.
struct AdMobNativeCard: UIViewRepresentable {
  let ad: NativeAd

  func makeUIView(context: Context) -> NativeAdView {
    return CardView()
  }

  func updateUIView(
    _ view: NativeAdView,
    context: Context
  ) {
    guard view.nativeAd !== ad else { return }
    (view.headlineView as? UILabel)?.text = ad.headline
    view.mediaView?.mediaContent = ad.mediaContent
    (view.iconView as? UIImageView)?.image = ad.icon?.image
    view.iconView?.isHidden = ad.icon == nil
    (view.advertiserView as? UILabel)?.text = ad.advertiser
    view.advertiserView?.isHidden = ad.advertiser == nil
    (view.bodyView as? UILabel)?.text = ad.body
    view.bodyView?.isHidden = ad.body == nil
    (view.callToActionView as? UILabel)?.text = ad.callToAction
    view.callToActionView?.isHidden = ad.callToAction == nil
    ad.rootViewController = view.window?.rootViewController
    view.nativeAd = ad
  }

  static func dismantleUIView(
    _ view: NativeAdView,
    coordinator: Void
  ) {
    view.nativeAd = nil
  }

  func sizeThatFits(
    _ proposal: ProposedViewSize,
    uiView: NativeAdView,
    context: Context
  ) -> CGSize? {
    guard let width = proposal.width else { return nil }
    return CGSize(
      width: width,
      height: 184
    )
  }
}

private final class CardView: NativeAdView {
  private let headerSpacer = UIView()

  init() {
    super.init(frame: .zero)
    registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: CardView, _) in
      view.updateBorderColor()
    }
    backgroundColor = FestiCoreSemanticColor.backgroundElevated.uiColor
    layer.cornerRadius = 16

    let header = makeHeader()
    let body = makeBody()
    let layout = UIStackView(arrangedSubviews: [header, body])
    layout.axis = .vertical
    layout.spacing = 12
    layout.translatesAutoresizingMaskIntoConstraints = false
    addSubview(layout)
    NSLayoutConstraint.activate([
      layout.leadingAnchor.constraint(
        equalTo: leadingAnchor,
        constant: 16
      ),
      layout.trailingAnchor.constraint(
        equalTo: trailingAnchor,
        constant: -16
      ),
      layout.topAnchor.constraint(
        equalTo: topAnchor,
        constant: 16
      ),
      layout.bottomAnchor.constraint(
        equalTo: bottomAnchor,
        constant: -16
      )
    ])
    updateBorderColor()
  }

  @available(
    *,
    unavailable
  )
  required init?(coder: NSCoder) {
    return nil
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    nativeAd?.rootViewController = window?.rootViewController
  }

  private func makeHeader() -> UIView {
    let attribution = label(
      "광고",
      size: 11,
      weight: .bold,
      color: .labelNormal
    )
    attribution.textAlignment = .center
    attribution.backgroundColor = FestiCoreSemanticColor.fillStrong.uiColor
    attribution.layer.cornerRadius = 4
    attribution.clipsToBounds = true
    let icon = UIImageView()
    icon.contentMode = .scaleAspectFill
    icon.layer.cornerRadius = 10
    icon.clipsToBounds = true
    let advertiser = label(
      nil,
      size: 13,
      weight: .regular,
      color: .labelNeutral
    )
    advertiser.setContentCompressionResistancePriority(
      .defaultLow,
      for: .horizontal
    )
    let row = UIStackView(arrangedSubviews: [attribution, icon, advertiser, headerSpacer])
    row.alignment = .center
    row.spacing = 8
    NSLayoutConstraint.activate([
      row.heightAnchor.constraint(equalToConstant: 20),
      attribution.widthAnchor.constraint(greaterThanOrEqualToConstant: 32),
      attribution.heightAnchor.constraint(equalToConstant: 18),
      icon.heightAnchor.constraint(equalToConstant: 20),
      headerSpacer.widthAnchor.constraint(equalToConstant: 24)
    ])
    let iconWidth = icon.widthAnchor.constraint(equalToConstant: 20)
    iconWidth.priority = .defaultHigh
    iconWidth.isActive = true
    iconView = icon
    advertiserView = advertiser
    return row
  }

  private func makeBody() -> UIView {
    let media = MediaView()
    media.layer.cornerRadius = 12
    media.clipsToBounds = true
    media.backgroundColor = FestiCoreSemanticColor.fillNormal.uiColor
    media.contentMode = .scaleAspectFit

    let title = label(
      nil,
      size: 16,
      weight: .bold,
      color: .labelNormal
    )
    let message = label(
      nil,
      size: 13,
      weight: .regular,
      color: .labelAssistive
    )
    message.numberOfLines = 2
    let cta = label(
      nil,
      size: 15,
      weight: .bold,
      color: .labelNormal
    )
    cta.textAlignment = .center
    cta.layer.cornerRadius = 8
    cta.layer.borderWidth = 1
    cta.isUserInteractionEnabled = false
    cta.accessibilityTraits = .button

    let text = UIStackView(arrangedSubviews: [title, message, UIView(), cta])
    text.axis = .vertical
    text.spacing = 4
    let row = UIStackView(arrangedSubviews: [media, text])
    row.spacing = 16
    NSLayoutConstraint.activate([
      media.widthAnchor.constraint(equalToConstant: 120),
      row.heightAnchor.constraint(equalToConstant: 120)
    ])
    let ctaHeight = cta.heightAnchor.constraint(equalToConstant: 40)
    ctaHeight.priority = .defaultHigh
    ctaHeight.isActive = true
    mediaView = media
    headlineView = title
    bodyView = message
    callToActionView = cta
    return row
  }

  private func updateBorderColor() {
    callToActionView?.layer.borderColor = FestiCoreSemanticColor.lineStrong.uiColor
      .resolvedColor(with: traitCollection).cgColor
  }

  private func label(
    _ text: String?,
    size: CGFloat,
    weight: UIFont.Weight,
    color: FestiCoreSemanticColor
  ) -> UILabel {
    let label = UILabel()
    label.text = text
    label.font = .pretendardFontFamily(
      family: weight == .bold ? .Bold : .Regular,
      size: size
    )
    label.lineBreakMode = .byTruncatingTail
    label.textColor = color.uiColor
    return label
  }
}
#endif
