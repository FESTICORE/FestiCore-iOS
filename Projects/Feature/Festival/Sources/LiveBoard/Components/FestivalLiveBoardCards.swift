import FestiCoreDesignKit
import FestiCoreSharedUI
import SwiftUI

/// 내 크루 카드. 멤버 행은 `FCCrewRow`와 같은 구성이며 구역이 없으면 칩을 그리지 않는다.
struct FestivalLiveBoardCrewCard: View {
  let crew: FestivalLiveBoardPresentation.Crew
  let showsGather: Bool
  let canGather: Bool
  let onGather: () -> Void
  /// 존 칩을 누르면 존 지도를 연다(Figma Zone Chip).
  let onZoneTap: (String) -> Void
  let onOpen: () -> Void

  var body: some View {
    VStack(spacing: .zero) {
      VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP4) {
        Text(crew.title)
          .festiCoreFont(.baseHeadlineBold)
          .festiCoreLineBox(.baseHeadlineBold)
          .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
        Text(crew.subtitle)
          .festiCoreFont(.baseFootnoteRegular)
          .festiCoreLineBox(.baseFootnoteRegular)
          .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
      }
      .lineLimit(1)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(
        .trailing,
        showsGather ? 76 : 0
      )
      .padding(EdgeInsets(
        top: FestiCoreSpacing.paddingP16, leading: FestiCoreSpacing.paddingP16,
        bottom: FestiCoreSpacing.paddingP8, trailing: FestiCoreSpacing.paddingP16
      ))
      .overlay(alignment: .topTrailing) {
        if showsGather {
          FCButton(
            "모여!",
            action: onGather
          )
            .style(.inverse)
            .size(.medium)
            .isEnabled(canGather)
            .padding(FestiCoreSpacing.paddingP16)
        }
      }
      ForEach(Array(crew.members.enumerated()), id: \.element.id) { index, member in
        memberRow(member, tint: Self.tints[index % Self.tints.count])
      }
    }
    .background(FestiCoreSemanticColor.backgroundElevated.color)
    .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r16))
    // 모여! 버튼 밖을 누르면 크루 화면(S07)을 연다.
    .contentShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r16))
    .onTapGesture(perform: onOpen)
    .accessibilityAction(
      named: "크루 화면 열기",
      onOpen
    )
  }
}

private extension FestivalLiveBoardCrewCard {
  static let tints: [FCAvatar.Tint] = [.blue, .pink, .orange, .green, .purple, .yellow]

  func memberRow(_ member: FestivalLiveBoardPresentation.CrewMember, tint: FCAvatar.Tint) -> some View {
    let primary = member.isLeaving ? FestiCoreSemanticColor.labelAssistive : .labelNormal
    return HStack(spacing: FestiCoreSpacing.paddingP16) {
      FCAvatar(member.nickname)
        .tint(tint)
        // Figma S01: 크루 아바타는 다크 화면에서도 라이트 톤 배경·글자를 쓴다.
        .environment(
          \.colorScheme,
          .light
        )
      VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP8) {
        HStack(spacing: FestiCoreSpacing.paddingP4) {
          Text(member.nickname)
            .festiCoreFont(.baseCalloutBold)
            .festiCoreLineBox(.baseCalloutBold)
            .foregroundStyle(primary.color)
          if member.isMe {
            FCTag("나")
          }
          Spacer(minLength: .zero)
          if let time = member.time {
            Text(time)
              .festiCoreFont(.baseCaption1Regular)
              .festiCoreLineBox(.baseCaption1Regular)
              .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
              .fixedSize(
                horizontal: true,
                vertical: false
              )
          }
        }
        HStack(spacing: FestiCoreSpacing.paddingP8) {
          if let zone = member.zone {
            FCZoneChip(zone) {
              if let zoneID = member.zoneID { onZoneTap(zoneID) }
            }
          }
          if let status = member.status {
            Text(status)
              .festiCoreFont(.baseFootnoteBold)
              .festiCoreLineBox(.baseFootnoteBold)
              .foregroundStyle(primary.color)
          }
        }
      }
      .lineLimit(1)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    // Figma S01 Crew Row(161:2073): 높이 82, 위아래 여백 12.
    .padding(
      .vertical,
      FestiCoreSpacing.paddingP12
    )
    .padding(.horizontal, FestiCoreSpacing.paddingP16)
    .opacity(member.isLeaving ? 0.6 : 1)
    .accessibilityElement(children: .combine)
  }
}

/// 팔로우한 깃발 타일. `FCFlagTile`과 같은 구성이며 썸네일은 서버 URL로 그린다.
struct FestivalLiveBoardFlagTile: View {
  let flag: FestivalLiveBoardPresentation.Flag

  var body: some View {
    VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP8) {
      FestivalLiveBoardFlagThumbnail(url: flag.thumbnailURL)
        .frame(maxWidth: .infinity)
        .frame(height: 88)
        .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r12))
      HStack(spacing: FestiCoreSpacing.paddingP4) {
        Text(flag.name)
          .festiCoreFont(.baseCalloutBold)
          .festiCoreLineBox(.baseCalloutBold)
          .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
          .lineLimit(1)
          .frame(maxWidth: .infinity, alignment: .leading)
        if let status = flag.status {
          FCStatusChip(status.chip)
            .fixedSize(
              horizontal: true,
              vertical: false
            )
        }
      }
      if let zone = flag.zone {
        FCZoneChip(zone) {}
          .allowsHitTesting(false)
      }
      HStack(spacing: FestiCoreSpacing.paddingP8) {
        Text(flag.tags)
          .festiCoreFont(.baseFootnoteRegular)
          .festiCoreLineBox(.baseFootnoteRegular)
          .foregroundStyle(FestiCoreSemanticColor.labelNeutral.color)
          .frame(maxWidth: .infinity, alignment: .leading)
        if let time = flag.time {
          Text(time)
            .festiCoreFont(.baseCaption1Regular)
            .festiCoreLineBox(.baseCaption1Regular)
            .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        }
      }
      .lineLimit(1)
    }
    .padding(FestiCoreSpacing.paddingP12)
    .frame(
      width: flag.status == .ended ? 184 : 156,
      alignment: .topLeading
    )
    .frame(minHeight: 204, alignment: .top)
    .background(FestiCoreSemanticColor.backgroundElevated.color, in: RoundedRectangle(cornerRadius: FestiCoreRadius.r16))
    .accessibilityElement(children: .combine)
  }
}

/// 활성 깃발 행. `FCActiveFlagRow`와 같은 구성이며 썸네일은 서버 URL로 그린다.
struct FestivalLiveBoardActiveFlagRow: View {
  let flag: FestivalLiveBoardPresentation.Flag

  var body: some View {
    HStack(spacing: FestiCoreSpacing.paddingP12) {
      FestivalLiveBoardFlagThumbnail(url: flag.thumbnailURL)
        .frame(width: 40, height: 40)
        .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r12))
      VStack(alignment: .leading, spacing: FestiCoreSpacing.paddingP4) {
        Text(flag.name)
          .festiCoreFont(.baseCalloutBold)
          .festiCoreLineBox(.baseCalloutBold)
          .foregroundStyle(FestiCoreSemanticColor.labelNormal.color)
        if !flag.meta.isEmpty {
          Text(flag.meta)
            .festiCoreFont(.baseFootnoteRegular)
            .festiCoreLineBox(.baseFootnoteRegular)
            .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        }
      }
      .lineLimit(1)
      .frame(maxWidth: .infinity, alignment: .leading)
      VStack(alignment: .trailing, spacing: FestiCoreSpacing.paddingP4) {
        if let status = flag.status {
          FCStatusChip(status.chip)
        }
        if let time = flag.time {
          Text(time)
            .festiCoreFont(.baseCaption1Regular)
            .festiCoreLineBox(.baseCaption1Regular)
            .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        }
      }
    }
    // Figma S01 Active Flag Row(160:261): 높이 70, 위아래 여백 12.
    .padding(
      .vertical,
      FestiCoreSpacing.paddingP12
    )
    .padding(.horizontal, FestiCoreSpacing.paddingP16)
    .accessibilityElement(children: .combine)
  }
}

/// 로그아웃 상태에서 크루·팔로우 자리에 보이는 로그인 카드.
struct FestivalLiveBoardLoginCard: View {
  let title: String
  let action: () -> Void

  var body: some View {
    FCListRow(title, action: action)
      .background(FestiCoreSemanticColor.backgroundElevated.color)
      .clipShape(RoundedRectangle(cornerRadius: FestiCoreRadius.r16))
  }
}

private struct FestivalLiveBoardFlagThumbnail: View {
  let url: URL?

  var body: some View {
    if url != nil {
      FCRemoteImage(url: url)
        .placeholderIcon(
          .flag20,
          size: 20
        )
    } else {
      Image(asset: .flag20)
        .resizable()
        .frame(width: 20, height: 20)
        .foregroundStyle(FestiCoreSemanticColor.labelAssistive.color)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(FestiCoreSemanticColor.fillStrong.color)
        .accessibilityHidden(true)
    }
  }
}

private extension FestivalLiveBoardPresentation.FlagStatus {
  var chip: FCStatusChip.Status {
    switch self {
    case .active: .active
    case .resting: .resting
    case .ended: .endedToday
    }
  }
}
