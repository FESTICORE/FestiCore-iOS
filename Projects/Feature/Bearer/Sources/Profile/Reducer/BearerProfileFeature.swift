//
//  BearerProfileFeature.swift
//  Bearer
//
//  Created by FestiCore on 11/3/26.
//

import BearerDomainInterface
import BearerInterface
import ComposableArchitecture
import FestiCoreSharedUI
import FestivalDomainInterface
import Foundation

/// Figma S10 A~E 깃발 프로필(처음·입력 완료·이름 중복·사진 업로드 중·저장 완료)
@Reducer
public struct BearerProfileFeature {
  public init() {}

  static let nameRange = 2 ... 20
  static let bioLimit = 60
  static let tagLimit = 3
  /// 원래 기수를 뺀 공동 기수 한도(서버 MAX_FLAG_BEARERS 4명 = 원래 기수 1 + 공동 기수 3)
  static let coBearerLimit = 3

  @ObservableState
  public struct State: Equatable {
    public let festivalID: String
    public let flagID: String
    /// 코드로 막 기수가 된 경우. 제목과 저장 버튼 문구가 다르다.
    public let isNewBearer: Bool
    /// 마이 내 깃발(More D)에서 연 수정(Figma S10 F). 참여 페스티벌을 잠가 보이고, 저장하면 완료 화면 없이 마이로 돌아간다.
    public let isEditMode: Bool
    /// 내가 이 깃발의 원래 기수다. 마이에서 연 수정이면 맨 아래에 '깃발 삭제'를 보인다.
    public let isOwner: Bool
    public var festivalName: String?
    public var festivalDateText: String?
    public var festivalDisplayTitle: String {
      guard let festivalName else { return "참여 페스티벌" }
      return BearerFestivalOption(
        id: festivalID,
        name: festivalName,
        dateText: isEditMode ? festivalDateText?.replacingOccurrences(
          of: "-",
          with: "–"
        ) : nil,
        hasPack: true
      ).title
    }
    public var zones: [BearerZone] = []
    public var isLoading: Bool
    public var loadFailed = false

    public var name = ""
    public var bio = ""
    public var tags: [BearerFlagTag] = []
    public var homeZoneID: String?
    public var planVisible = true
    /// 오늘 계획으로 고른 공연 ID(내 일정에서 고른 셋)
    public var plan: [String] = []
    /// 오늘 계획에서 고를 수 있는 공연(받아 둔 팩)
    public var sets: [BearerSet] = []
    /// 이 화면에서 오늘 계획을 다시 골랐다. 저장할 때만 계획을 함께 보낸다.
    public var isPlanEdited = false
    public var bearerCount = 1

    /// Figma S10 "공동 기수 초대 0 / 3명": 나(원래 기수)를 뺀 공동 기수 수
    public var coBearerText: String {
      return "\(max(0, bearerCount - 1)) / \(BearerProfileFeature.coBearerLimit)명"
    }

    public var photoURL: URL?
    /// 마지막으로 올리기에 성공한 사진
    public var uploadedPhotoData: Data?
    public var photoUpload: PhotoUpload = .idle

    public var nameError: String?
    public var saveError: String?
    public var isSaving = false
    public var isInviting = false
    public var isDeletePending = false
    /// 삭제 확인 문구에 쓰는 저장된 이름과 팔로워 수
    var savedName = ""
    /// 이 깃발이 참여하는 페스티벌. 비면 지금 페스티벌 하나다.
    public var festivals: [BearerFlagFestival] = []
    var removingFestivalID: String?
    @Presents var removeAlert: FCAlertState<FCAlertAction>?
    var followerCount = 0
    /// 저장을 마치면 완료 화면(E)을 보여 준다.
    public var savedProfile: BearerFlagProfile?
    @Presents public var destination: Destination.State?
    @Presents var deleteAlert: FCAlertState<FCAlertAction>?

    /// - Parameter profile: 코드 등록 응답의 프로필. 없으면 서버에서 읽는다.
    public init(
      festivalID: String,
      flagID: String,
      profile: BearerFlagProfile? = nil,
      isNewBearer: Bool = false,
      isEditMode: Bool = false,
      isOwner: Bool = false
    ) {
      self.festivalID = festivalID
      self.flagID = flagID
      self.isNewBearer = isNewBearer
      self.isEditMode = isEditMode
      self.isOwner = isOwner
      isLoading = profile == nil
      if let profile {
        apply(profile)
      }
    }
  }

  public enum PhotoUpload: Equatable, Sendable {
    case idle
    case uploading(data: Data, progress: Double)
    case failed(String)
  }

  @CasePathable
  public enum Action: ViewAction, Equatable {
    case view(View)
    case async(AsyncAction)
    case inner(InnerAction)
    case destination(PresentationAction<Destination.Action>)
    case deleteAlert(PresentationAction<FCAlertAction>)
    case removeAlert(PresentationAction<FCAlertAction>)
    case delegate(DelegateAction)
  }

  // MARK: - ViewAction

  @CasePathable
  public enum View: Equatable {
    case onAppear
    case retryTapped
    case nameChanged(String)
    case bioChanged(String)
    case tagTapped(BearerFlagTag)
    case zoneTapped(String)
    case planVisibleChanged(Bool)
    case planTapped
    /// 오늘 계획 고르기에서 고른 공연(시작 순)
    case planChanged([String])
    case photoPicked(Data)
    case photoCancelTapped
    case inviteTapped
    case deleteTapped
    case addFestivalTapped
    /// 참여 페스티벌 칩. 원래 기수는 둘 이상일 때 눌러 뺄 수 있다.
    case festivalChipTapped(String)
    case saveTapped
    case doneTapped
    case backTapped
  }

  // MARK: - AsyncAction 비동기 처리 액션

  @CasePathable
  public enum AsyncAction: Equatable {
    case load
    case uploadPhoto(Data)
    case save(BearerProfileChange)
    case invite
    case delete
    case removeFestival(String)
  }

  // MARK: - 앱내에서 사용하는 액션

  @CasePathable
  public enum InnerAction: Equatable {
    case loaded(
      BearerBoard?,
      BearerFestival?,
      String?
    )
    case loadFailed
    case photoProgress(Double)
    case photoUploaded(BearerFlagPhoto)
    case photoFailed(BearerError)
    case saved(BearerFlagProfile)
    case saveFailed(BearerError)
    case invited(BearerInvite)
    case inviteFailed(BearerError)
    case deleted
    case deleteFailed(BearerError)
    case festivalRemoved(String)
    case festivalRemoveFailed(BearerError)
  }

  // MARK: - Destination

  @Reducer(state: .equatable, action: .equatable)
  public enum Destination {
    case alert(FCConfirmAlert)
    case addFestivals(BearerFestivalAddFeature)
  }

  // MARK: - DelegateAction

  public typealias DelegateAction = BearerProfileDelegate

  enum CancelID {
    case load
    case upload
    case save
    case invite
    case delete
  }

  @Dependency(\.bearerUseCase) private var bearerUseCase
  @Dependency(\.festivalCatalogUseCase) private var catalogUseCase

  public var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case .view(let viewAction):
        return handleViewAction(state: &state, action: viewAction)

      case .async(let asyncAction):
        return handleAsyncAction(state: &state, action: asyncAction)

      case .inner(let innerAction):
        return handleInnerAction(state: &state, action: innerAction)

      case .destination(let destinationAction):
        return handleDestinationAction(state: &state, action: destinationAction)

      case .deleteAlert(.presented(.confirmTapped)):
        state.deleteAlert = nil
        guard state.showsDeleteMenu, !state.isDeletePending else { return .none }
        state.isDeletePending = true
        return .send(.async(.delete))

      case .deleteAlert:
        state.deleteAlert = nil
        return .none

      case .removeAlert(.presented(.confirmTapped)):
        state.removeAlert = nil
        guard state.canManageFestivals, let festivalID = state.removingFestivalID else { return .none }
        return .send(.async(.removeFestival(festivalID)))

      case .removeAlert:
        state.removeAlert = nil
        state.removingFestivalID = nil
        return .none

      case .delegate(let delegateAction):
        return handleDelegateAction(state: &state, action: delegateAction)
      }
    }
    .ifLet(\.$destination, action: \.destination)
    .ifLet(
      \.$deleteAlert,
      action: \.deleteAlert
    ) { FCConfirmAlert() }
    .ifLet(
      \.$removeAlert,
      action: \.removeAlert
    ) { FCConfirmAlert() }
  }
}

extension BearerProfileFeature.State {
  var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

  /// 여러 페스티벌 깃발의 이름·소개·태그·사진은 원래 기수만 고친다.
  public var canEditShared: Bool {
    return isOwner || festivals.count < 2
  }

  /// 페스티벌 추가·제거는 원래 기수에게만 보인다.
  public var canManageFestivals: Bool {
    return isEditMode && isOwner
  }

  public var isUploadingPhoto: Bool {
    if case .uploading = photoUpload { return true }
    return false
  }

  /// '깃발 삭제'는 마이에서 연 수정에서 내가 원래 기수일 때만 보인다. 공동 기수에게는 숨긴다.
  public var showsDeleteMenu: Bool {
    return isEditMode && isOwner && !isLoading
  }

  public var canSave: Bool {
    BearerProfileFeature.nameRange.contains(trimmedName.unicodeScalars.count)
      && bio.unicodeScalars.count <= BearerProfileFeature.bioLimit
      && (1 ... BearerProfileFeature.tagLimit).contains(tags.count)
      && nameError == nil
      && !isUploadingPhoto
      && !isSaving
      && !isLoading
  }

  var change: BearerProfileChange {
    var result = BearerProfileChange(
      name: trimmedName,
      bio: bio,
      tags: tags,
      planVisible: planVisible,
      homeZoneID: homeZoneID,
      plan: isPlanEdited ? plan : nil
    )
    result.includesSharedFields = canEditShared
    return result
  }

  /// 코드 등록 직후 서버가 붙인 임시 이름(`새 깃발 …`)과 기본 태그는 빈 입력으로 보여 준다.
  mutating func apply(_ profile: BearerFlagProfile) {
      savedName = profile.name
      followerCount = profile.followerCount
    let isPlaceholder = isNewBearer && profile.name.hasPrefix("새 깃발 ")
    name = isPlaceholder ? "" : profile.name
    bio = profile.bio ?? ""
    tags = isPlaceholder ? [] : profile.tags
    homeZoneID = profile.homeZoneID
    planVisible = profile.planVisible
    plan = profile.plan
    photoURL = profile.thumbnailURL ?? profile.photoURL
  }
}

extension BearerProfileFeature {
  private func handleViewAction(
    state: inout State,
    action: View
  ) -> Effect<Action> {
    switch action {
    case .onAppear, .retryTapped:
      state.loadFailed = false
      return .send(.async(.load))

    case .nameChanged(let text):
      state.name = Self.prefix(text, scalars: Self.nameRange.upperBound)
      state.nameError = nil
      state.saveError = nil
      return .none

    case .bioChanged(let text):
      state.bio = Self.prefix(text, scalars: Self.bioLimit)
      return .none

    case .tagTapped(let tag):
      if let index = state.tags.firstIndex(of: tag) {
        state.tags.remove(at: index)
      } else if state.tags.count < Self.tagLimit {
        state.tags.append(tag)
      }
      return .none

    case .zoneTapped(let zoneID):
      state.homeZoneID = state.homeZoneID == zoneID ? nil : zoneID
      return .none

    case .planVisibleChanged(let isVisible):
      state.planVisible = isVisible
      return .none

    case .photoPicked(let data):
      guard !state.isSaving else { return .none }
      state.photoUpload = .uploading(data: data, progress: 0)
      return .send(.async(.uploadPhoto(data)))

    case .photoCancelTapped:
      guard state.isUploadingPhoto else { return .none }
      state.photoUpload = .idle
      return .cancel(id: CancelID.upload)

    case .inviteTapped:
      guard !state.isInviting else { return .none }
      state.isInviting = true
      return .send(.async(.invite))

    case .deleteTapped:
      guard state.showsDeleteMenu, !state.isDeletePending else { return .none }
      state.deleteAlert = .bearerDeleteFlag(
        name: state.savedName,
        followerCount: state.followerCount
      )
      return .none

    case .addFestivalTapped:
      guard state.canManageFestivals else { return .none }
      let joined = state.festivals.isEmpty ? [state.festivalID] : state.festivals.map(\.festivalID)
      state.destination = .addFestivals(.init(
        flagID: state.flagID,
        joinedIDs: joined
      ))
      return .none

    case let .festivalChipTapped(festivalID):
      guard state.canManageFestivals, state.festivals.count > 1,
            let festival = state.festivals.first(where: { $0.festivalID == festivalID }) else { return .none }
      state.removingFestivalID = festivalID
      state.removeAlert = .bearerRemoveFestival(name: festival.name)
      return .none

    case .saveTapped:
      guard state.canSave else { return .none }
      state.isSaving = true
      state.saveError = nil
      return .send(.async(.save(state.change)))

    case .doneTapped:
      return .send(.delegate(.finished(flagID: state.flagID)))

    case .planTapped:
      return .send(.delegate(.planRequested(festivalID: state.festivalID)))

    case .planChanged(let setIDs):
      state.plan = setIDs
      state.isPlanEdited = true
      return .none

    case .backTapped:
      return .merge(
        .cancel(id: CancelID.upload),
        .send(.delegate(.closeRequested))
      )
    }
  }

  private func handleAsyncAction(
    state: inout State,
    action: AsyncAction
  ) -> Effect<Action> {
    switch action {
    case .load:
      let festivalID = state.festivalID
      let flagID = state.flagID
      let needsProfile = state.isLoading
      let isEditMode = state.isEditMode
      return .run { send in
        async let festival = try? bearerUseCase.fetchFestival(festivalID: festivalID)
        let dateText: String?
        if isEditMode,
           let catalog = try? await catalogUseCase.cachedFestivals(),
           let item = catalog.first(where: { $0.id == festivalID }) {
          dateText = BearerRegisterFeature.dateText(item)
        } else {
          dateText = nil
        }
        do {
          let board = try await bearerUseCase.fetchBoard(flagID: flagID)
          await send(.inner(.loaded(
            board,
            await festival,
            dateText
          )))
        } catch {
          // 프로필을 이미 받았으면 공동 기수 수만 못 채운 채로 입력을 계속한다.
          if needsProfile {
            _ = await festival
            await send(.inner(.loadFailed))
          } else {
            await send(.inner(.loaded(
              nil,
              await festival,
              dateText
            )))
          }
        }
      }
      .cancellable(id: CancelID.load, cancelInFlight: true)

    case .uploadPhoto(let data):
      let flagID = state.flagID
      return .run { send in
        do {
          for try await event in bearerUseCase.uploadPhoto(flagID: flagID, imageData: data) {
            switch event {
            case .progress(let fraction):
              await send(.inner(.photoProgress(fraction)))
            case .completed(let photo):
              await send(.inner(.photoUploaded(photo)))
            }
          }
        } catch let error as BearerError {
          await send(.inner(.photoFailed(error)))
        } catch is CancellationError {
          return
        } catch {
          await send(.inner(.photoFailed(.unavailable)))
        }
      }
      .cancellable(id: CancelID.upload, cancelInFlight: true)

    case .save(let change):
      let flagID = state.flagID
      return .run { send in
        do {
          let profile = try await bearerUseCase.updateProfile(flagID: flagID, change: change)
          await send(.inner(.saved(profile)))
        } catch let error as BearerError {
          await send(.inner(.saveFailed(error)))
        } catch {
          await send(.inner(.saveFailed(.unavailable)))
        }
      }
      .cancellable(id: CancelID.save, cancelInFlight: true)

    case .invite:
      let flagID = state.flagID
      return .run { send in
        do {
          await send(.inner(.invited(try await bearerUseCase.inviteCoBearer(flagID: flagID))))
        } catch let error as BearerError {
          await send(.inner(.inviteFailed(error)))
        } catch {
          await send(.inner(.inviteFailed(.unavailable)))
        }
      }
      .cancellable(id: CancelID.invite, cancelInFlight: true)

    case let .removeFestival(festivalID):
      let flagID = state.flagID
      return .run { send in
        do {
          try await bearerUseCase.removeFestival(
            flagID: flagID,
            festivalID: festivalID
          )
          await send(.inner(.festivalRemoved(festivalID)))
        } catch let error as BearerError {
          await send(.inner(.festivalRemoveFailed(error)))
        } catch {
          await send(.inner(.festivalRemoveFailed(.unavailable)))
        }
      }

    case .delete:
      let flagID = state.flagID
      return .run { send in
        do {
          try await bearerUseCase.deleteFlag(flagID: flagID)
          await send(.inner(.deleted))
        } catch let error as BearerError {
          await send(.inner(.deleteFailed(error)))
        } catch {
          await send(.inner(.deleteFailed(.unavailable)))
        }
      }
      .cancellable(
        id: CancelID.delete,
        cancelInFlight: true
      )
    }
  }

  private func handleInnerAction(
    state: inout State,
    action: InnerAction
  ) -> Effect<Action> {
    switch action {
    case let .loaded(board, festival, dateText):
      if let festival {
        state.festivalName = festival.name
        state.festivalDateText = state.isEditMode ? dateText : nil
        state.zones = festival.zones
        state.sets = festival.sets
      }
      if let board {
        state.festivals = board.festivals
        if state.isLoading { state.apply(board.profile) }
        state.followerCount = board.groupFollowerCount
        state.photoURL = board.profile.thumbnailURL ?? board.profile.photoURL
        state.bearerCount = max(1, board.coBearers.count)
      }
      state.isLoading = false
      return .none

    case let .festivalRemoved(festivalID):
      state.removingFestivalID = nil
      state.festivals.removeAll { $0.festivalID == festivalID }
      // 지금 보고 있는 페스티벌을 뺐으면 그 깃발 행이 없어졌으니 화면을 닫는다.
      guard festivalID != state.festivalID else { return .send(.delegate(.deleted(flagID: state.flagID))) }
      return .none

    case let .festivalRemoveFailed(error):
      state.removingFestivalID = nil
      state.destination = .alert(.bearerFestivalFailed(message: error.festivalMessage(name: nil)))
      return .none

    case .loadFailed:
      state.loadFailed = true
      return .none

    case .photoProgress(let fraction):
      guard case let .uploading(data, _) = state.photoUpload else { return .none }
      state.photoUpload = .uploading(data: data, progress: fraction)
      return .none

    case .photoUploaded(let photo):
      guard case let .uploading(data, _) = state.photoUpload else { return .none }
      state.uploadedPhotoData = data
      state.photoURL = photo.thumbnailURL ?? photo.photoURL
      state.photoUpload = .idle
      return .none

    case .photoFailed(let error):
      guard state.isUploadingPhoto else { return .none }
      state.photoUpload = .failed(Self.photoMessage(for: error))
      return .none

    case .saved(let profile):
      state.isSaving = false
      state.isPlanEdited = false
      // Figma S10 F: 마이에서 연 수정은 저장하면 바로 마이 D로 돌아간다.
      guard !state.isEditMode else { return .send(.delegate(.closeRequested)) }
      state.savedProfile = profile
      return .none

    case .saveFailed(let error):
      state.isSaving = false
      if error == .nameTaken {
        state.nameError = "이미 있는 깃발 이름이에요. 다른 이름을 지어 주세요."
      } else {
        state.saveError = Self.saveMessage(for: error)
      }
      return .none

    case .invited(let invite):
      state.isInviting = false
      state.destination = .alert(.coBearerInvite(code: invite.code))
      return .none

    case .inviteFailed(let error):
      state.isInviting = false
      state.destination = .alert(.coBearerInviteFailed(message: Self.inviteMessage(for: error)))
      return .none

    case .deleted:
      guard state.isDeletePending else { return .none }
      state.isDeletePending = false
      return .send(.delegate(.deleted(flagID: state.flagID)))

    case .deleteFailed(let error):
      guard state.isDeletePending else { return .none }
      state.isDeletePending = false
      state.destination = .alert(.bearerDeleteFlagFailed(message: Self.deleteMessage(for: error)))
      return .none
    }
  }

  private func handleDestinationAction(
    state: inout State,
    action: PresentationAction<Destination.Action>
  ) -> Effect<Action> {
    switch action {
    case let .presented(.addFestivals(.delegate(.added(festivals)))):
      state.festivals = festivals
      state.destination = nil
      return .none

    case .presented(.alert(.confirmTapped)), .presented(.alert(.cancelTapped)):
      state.destination = nil
      return .none

    case .dismiss, .presented:
      return .none
    }
  }

  private func handleDelegateAction(
    state: inout State,
    action: DelegateAction
  ) -> Effect<Action> {
    switch action {
    case .finished, .closeRequested, .planRequested, .deleted:
      return .none
    }
  }

  /// 서버처럼 코드포인트 수로 길이를 자른다. 이모지 하나가 글자 여러 개로 세어질 수 있다.
  static func prefix(_ text: String, scalars limit: Int) -> String {
    var view = String.UnicodeScalarView()
    view.append(contentsOf: text.unicodeScalars.prefix(limit))
    return String(view)
  }

  static func photoMessage(for error: BearerError) -> String {
    switch error {
    case .photoTooSmall: return "256×256보다 큰 사진을 골라 주세요"
    case .photoTooLarge: return "사진이 너무 커요. 다른 사진을 골라 주세요"
    case .unsupportedPhoto, .invalidRequest: return "이 사진은 올릴 수 없어요. JPEG·PNG·HEIC 사진을 골라 주세요"
    case .offline: return "인터넷에 연결되지 않아 사진을 올리지 못했어요"
    default: return "사진을 올리지 못했어요. 다시 골라 주세요"
    }
  }

  static func saveMessage(for error: BearerError) -> String {
    switch error {
    case .offline: return "인터넷에 연결되지 않았어요. 연결 후 다시 눌러 주세요"
    case .notBearer: return "이 깃발의 기수가 아니에요"
    case .zoneNotFound: return "고른 존을 찾을 수 없어요. 다른 존을 골라 주세요"
    case .termsRequired: return "새 약관에 동의한 뒤에 저장해 주세요"
    case .notAuthenticated: return "로그인한 뒤에 저장해 주세요"
    default: return "저장하지 못했어요. 잠시 후 다시 시도해 주세요"
    }
  }

  /// 깃발 상세의 삭제 실패 안내와 같은 문구
  static func deleteMessage(for error: BearerError) -> String {
    switch error {
    case .notOwner, .notBearer: return "처음 깃발을 만든 기수만 지울 수 있어요"
    case .notAuthenticated: return "로그인한 뒤에 다시 시도해 주세요"
    case .termsRequired: return "새 약관에 동의한 뒤에 다시 시도해 주세요"
    default: return "깃발을 지우지 못했어요. 잠시 후 다시 시도해 주세요"
    }
  }

  static func inviteMessage(for error: BearerError) -> String {
    switch error {
    case .notOwner: return "처음 깃발을 만든 기수만 초대할 수 있어요."
    case .coBearerFull: return "공동 기수는 깃발마다 3명까지예요."
    case .offline: return "인터넷에 연결되지 않았어요."
    default: return "초대 코드를 만들지 못했어요. 잠시 후 다시 시도해 주세요."
    }
  }
}
