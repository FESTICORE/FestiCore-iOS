//
//  BearerProfileFeatureTests.swift
//  BearerTests
//
//  Created by FestiCore on 11/3/26.
//

import BearerDomainInterface
import ComposableArchitecture
import FestiCoreSharedUI
import FestivalDomainInterface
import Foundation
import Testing
@testable import Bearer

@MainActor
struct BearerProfileFeatureTests {
  @Test("프로필 수정의 잠긴 페스티벌에는 캐시 날짜를 붙이고 이름 원본은 유지한다")
  func editFestivalLabelIncludesCachedDates() async {
    let festival = BearerFestival(
      id: "fst_1",
      name: "원더리벳 2026",
      zones: []
    )
    let catalog = FestivalCatalogItem(
      id: "fst_1",
      name: "원더리벳 2026",
      firstDate: "2026-11-20",
      lastDate: "2026-11-22",
      packVersion: 1
    )
    let store = TestStore(initialState: BearerProfileFeature.State(
      festivalID: "fst_1",
      flagID: "flg_1",
      profile: BearerSample.profile,
      isEditMode: true
    )) {
      BearerProfileFeature()
    } withDependencies: {
      $0.bearerUseCase = BearerUseCaseStub(
        fetchFestival: { _ in festival },
        fetchBoard: { _ in throw BearerError.invalidResponse }
      )
      $0.festivalCatalogUseCase = MockFestivalCatalogUseCase(cachedFestivals: { [catalog] })
    }

    await store.send(.view(.onAppear))
    await store.receive(\.async.load)
    await store.receive(\.inner.loaded) {
      $0.festivalName = "원더리벳 2026"
      $0.festivalDateText = "11/20–22"
    }
    #expect(store.state.festivalName == "원더리벳 2026")
    #expect(store.state.festivalDisplayTitle == "원더리벳 2026 · 11/20–22")
  }

  @Test("수정 날짜만 en dash로 표시하고 기존 날짜 포맷과 이름은 유지한다")
  func editFestivalDateFormatting() {
    let ranges = [
      ("2026-11-20", "2026-11-22", "11/20–22", "11/20–22"),
      ("2026-11-30", "2026-12-01", "11/30–12/1", "11/30–12/1"),
      ("2026-11-20", "2026-11-20", "11/20", "11/20"),
    ]
    for range in ranges {
      let item = FestivalCatalogItem(
        id: "fst_1",
        name: "원더리벳 2026",
        firstDate: range.0,
        lastDate: range.1,
        packVersion: 1
      )
      let dateText = BearerRegisterFeature.dateText(item)
      #expect(dateText == range.2)
      var state = BearerProfileFeature.State(
        festivalID: "fst_1",
        flagID: "flg_1",
        profile: BearerSample.profile,
        isEditMode: true
      )
      state.festivalName = item.name
      state.festivalDateText = dateText
      #expect(state.festivalDisplayTitle == "원더리벳 2026 · \(range.3)")
      #expect(state.festivalName == "원더리벳 2026")
    }
    var nonEdit = newState()
    nonEdit.festivalName = "원더리벳 2026"
    nonEdit.festivalDateText = "11/20–22"
    #expect(nonEdit.festivalDisplayTitle == "원더리벳 2026")
  }

  @Test("수정 화면의 캐시가 없거나 다른 축제거나 실패하면 이름만 보인다")
  func editFestivalMissingCatalogDates() async {
    for variant in 0 ... 3 {
      let festival = BearerFestival(
        id: "fst_1",
        name: "원더리벳 2026",
        zones: []
      )
      let store = TestStore(initialState: BearerProfileFeature.State(
        festivalID: "fst_1",
        flagID: "flg_1",
        profile: BearerSample.profile,
        isEditMode: true
      )) {
        BearerProfileFeature()
      } withDependencies: {
        $0.bearerUseCase = BearerUseCaseStub(
          fetchFestival: { _ in festival },
          fetchBoard: { _ in throw BearerError.invalidResponse }
        )
        $0.festivalCatalogUseCase = MockFestivalCatalogUseCase(cachedFestivals: {
          if variant == 0 { return [] }
          if variant == 1 { throw BearerError.invalidResponse }
          return [FestivalCatalogItem(
            id: variant == 2 ? "another-festival" : "fst_1",
            name: "다른 축제",
            firstDate: variant == 2 ? "2026-11-20" : nil,
            lastDate: variant == 2 ? "2026-11-22" : nil,
            packVersion: 1
          )]
        })
      }
      await store.send(.view(.onAppear))
      await store.receive(\.async.load)
      await store.receive(\.inner.loaded) {
        $0.festivalName = "원더리벳 2026"
      }
      #expect(store.state.festivalDateText == nil)
      #expect(store.state.festivalDisplayTitle == "원더리벳 2026")
    }
  }

  @Test("다시 불러올 때 축제 실패는 이름과 날짜를 함께 유지하고 날짜 없음은 지운다")
  func editFestivalReloadKeepsNameAndDateTogether() async {
    var state = BearerProfileFeature.State(
      festivalID: "fst_1",
      flagID: "flg_1",
      profile: BearerSample.profile,
      isEditMode: true
    )
    state.festivalName = "원더리벳 2026"
    state.festivalDateText = "11/20–22"
    let store = TestStore(initialState: state) {
      BearerProfileFeature()
    }
    await store.send(.inner(.loaded(
      nil,
      nil,
      "12/1–2"
    )))
    #expect(store.state.festivalDisplayTitle == "원더리벳 2026 · 11/20–22")
    await store.send(.inner(.loaded(
      nil,
      BearerFestival(
        id: "fst_1",
        name: "원더리벳 새 이름",
        zones: []
      ),
      nil
    ))) {
      $0.festivalName = "원더리벳 새 이름"
      $0.festivalDateText = nil
    }
    #expect(store.state.festivalDisplayTitle == "원더리벳 새 이름")
  }

  private func newState() -> BearerProfileFeature.State {
    BearerProfileFeature.State(festivalID: "fst_1", flagID: "flg_1", profile: BearerSample.profile, isNewBearer: true)
  }

  @Test("코드 등록 직후에는 서버 임시 이름과 기본 태그를 비워 둔다")
  func placeholderCleared() {
    let state = newState()
    #expect(state.name.isEmpty)
    #expect(state.tags.isEmpty)
    #expect(!state.isLoading)
    #expect(!state.canSave)
  }

  @Test("오늘 계획은 프로필의 고른 공연을 들고 누르면 부모에게 내 일정을 요청한다")
  func planOpensMySchedule() async {
    let profile = BearerFlagProfile(
      id: "flg_1",
      name: "호락호락",
      plan: [
        "set_1",
        "set_2"
      ]
    )
    let store = TestStore(initialState: BearerProfileFeature.State(
      festivalID: "fst_1",
      flagID: "flg_1",
      profile: profile
    )) {
      BearerProfileFeature()
    }
    #expect(store.state.plan == [
      "set_1",
      "set_2"
    ])

    await store.send(.view(.planTapped))
    await store.receive(.delegate(.planRequested(festivalID: "fst_1")))
  }

  @Test("공동 기수는 나를 빼고 세어 3명까지 보인다")
  func coBearerText() {
    var state = newState()
    #expect(state.coBearerText == "0 / 3명")
    state.bearerCount = 4
    #expect(state.coBearerText == "3 / 3명")
  }

  @Test("팩의 존·축제 이름과 기수 수를 채운다")
  func loads() async {
    let festival = BearerFestival(id: "fst_1", name: "원더리벳 2026", zones: [BearerZone(id: "zone_a", name: "리벳 스테이지 앞 왼쪽")])
    let board = BearerBoard(
      profile: BearerSample.profile,
      status: BearerFlagStatus(flagID: "flg_1", lifecycle: .scheduled, zoneID: nil, activity: nil, updatedAt: Date(timeIntervalSince1970: 0)),
      followerCount: 0,
      coBearers: [BearerCoBearer(userID: "usr_1", nickname: "로이"), BearerCoBearer(userID: "usr_2", nickname: "민지")]
    )
    let store = TestStore(initialState: newState()) {
      BearerProfileFeature()
    } withDependencies: {
      $0.bearerUseCase = BearerUseCaseStub(
        fetchFestival: { _ in festival },
        fetchBoard: { _ in board }
      )
    }

    await store.send(.view(.onAppear))
    await store.receive(\.async.load)
    await store.receive(\.inner.loaded) {
      $0.festivalName = "원더리벳 2026"
      $0.zones = festival.zones
      $0.bearerCount = 2
    }
  }

  @Test("소개는 서버처럼 코드포인트 60개까지 받는다")
  func bioCountsScalars() async {
    let store = TestStore(initialState: newState()) { BearerProfileFeature() }
    let flag = "🏳️‍🌈"
    let text = String(repeating: flag, count: 20)

    await store.send(.view(.bioChanged(text))) {
      $0.bio = BearerProfileFeature.prefix(text, scalars: 60)
    }
    #expect(store.state.bio.unicodeScalars.count == 60)
    #expect(store.state.bio.count < 20)
  }

  @Test("태그는 3개까지 고르고 다시 누르면 뺀다")
  func tags() async {
    let store = TestStore(initialState: newState()) { BearerProfileFeature() }

    await store.send(.view(.tagTapped(.slam))) { $0.tags = [.slam] }
    await store.send(.view(.tagTapped(.sing))) { $0.tags = [.slam, .sing] }
    await store.send(.view(.tagTapped(.newbie))) { $0.tags = [.slam, .sing, .newbie] }
    await store.send(.view(.tagTapped(.calm)))
    await store.send(.view(.tagTapped(.sing))) { $0.tags = [.slam, .newbie] }
  }

  @Test("저장하면 완료 화면으로 바뀌고 이름 중복이면 이름 칸에 오류를 보인다")
  func save() async {
    let saved = BearerFlagProfile(id: "flg_1", name: "호락호락", tags: [.slam])
    var state = newState()
    state.name = " 호락호락 "
    state.tags = [.slam]
    state.homeZoneID = "zone_a"
    let store = TestStore(initialState: state) {
      BearerProfileFeature()
    } withDependencies: {
      $0.bearerUseCase = BearerUseCaseStub(updateProfile: { flagID, change in
        #expect(flagID == "flg_1")
        #expect(change == BearerProfileChange(name: "호락호락", bio: "", tags: [.slam], planVisible: true, homeZoneID: "zone_a"))
        return saved
      })
    }

    await store.send(.view(.saveTapped)) { $0.isSaving = true }
    await store.receive(\.async.save)
    await store.receive(\.inner.saved) {
      $0.isSaving = false
      $0.savedProfile = saved
    }
    await store.send(.view(.doneTapped))
    await store.receive(.delegate(.finished(flagID: "flg_1")))
  }

  @Test("마이에서 연 수정(S10 F)은 저장하면 완료 화면 없이 바로 닫는다")
  func editModeSaveCloses() async {
    let saved = BearerFlagProfile(
      id: "flg_1",
      name: "호락호락"
    )
    var state = BearerProfileFeature.State(
      festivalID: "fst_1",
      flagID: "flg_1",
      profile: BearerFlagProfile(
        id: "flg_1",
        name: "호락"
      ),
      isEditMode: true
    )
    state.name = "호락호락"
    state.tags = [.slam]
    let store = TestStore(initialState: state) {
      BearerProfileFeature()
    } withDependencies: {
      $0.bearerUseCase = BearerUseCaseStub(updateProfile: { _, _ in
        return saved
      })
    }

    await store.send(.view(.saveTapped)) { $0.isSaving = true }
    await store.receive(\.async.save)
    await store.receive(\.inner.saved) { $0.isSaving = false }
    await store.receive(.delegate(.closeRequested))
  }

  @Test("오늘 계획을 다시 고르면 저장할 때 plan을 함께 보내고, 고르지 않았으면 보내지 않는다")
  func savesEditedPlan() async {
    let saved = BearerFlagProfile(
      id: "flg_1",
      name: "호락호락",
      tags: [.slam]
    )
    var state = newState()
    state.name = "호락호락"
    state.tags = [.slam]
    #expect(state.change.plan == nil)
    let store = TestStore(initialState: state) {
      BearerProfileFeature()
    } withDependencies: {
      $0.bearerUseCase = BearerUseCaseStub(updateProfile: { _, change in
        #expect(change.plan == [
          "set_2",
          "set_1"
        ])
        return saved
      })
    }

    await store.send(.view(.planChanged([
      "set_2",
      "set_1"
    ]))) {
      $0.plan = [
        "set_2",
        "set_1"
      ]
      $0.isPlanEdited = true
    }
    await store.send(.view(.saveTapped)) { $0.isSaving = true }
    await store.receive(\.async.save)
    await store.receive(\.inner.saved) {
      $0.isSaving = false
      $0.isPlanEdited = false
      $0.savedProfile = saved
    }
  }

  @Test("이름이 겹치면 이름 칸에 오류를 보이고 고치면 지운다")
  func nameTaken() async {
    var state = newState()
    state.name = "호락호락"
    state.tags = [.slam]
    let store = TestStore(initialState: state) { BearerProfileFeature() }

    await store.send(.inner(.saveFailed(.nameTaken))) {
      $0.nameError = "이미 있는 깃발 이름이에요. 다른 이름을 지어 주세요."
    }
    #expect(!store.state.canSave)
    await store.send(.view(.nameChanged("호락호락2"))) {
      $0.name = "호락호락2"
      $0.nameError = nil
    }
  }

  @Test("사진은 고르는 즉시 올리며 진행률을 보이고 끝나면 채운다")
  func uploadsPhoto() async {
    let data = Data([1, 2, 3])
    let photo = BearerFlagPhoto(photoURL: URL(string: "https://festicore.test/p"), thumbnailURL: URL(string: "https://festicore.test/t"))
    let store = TestStore(initialState: newState()) {
      BearerProfileFeature()
    } withDependencies: {
      $0.bearerUseCase = BearerUseCaseStub(uploadPhoto: { _, imageData in
        #expect(imageData == data)
        return AsyncThrowingStream { continuation in
          continuation.yield(.progress(0.64))
          continuation.yield(.completed(photo))
          continuation.finish()
        }
      })
    }

    await store.send(.view(.photoPicked(data))) { $0.photoUpload = .uploading(data: data, progress: 0) }
    #expect(!store.state.canSave)
    await store.receive(\.async.uploadPhoto)
    await store.receive(\.inner.photoProgress) { $0.photoUpload = .uploading(data: data, progress: 0.64) }
    await store.receive(\.inner.photoUploaded) {
      $0.photoUpload = .idle
      $0.uploadedPhotoData = data
      $0.photoURL = photo.thumbnailURL
    }
  }

  @Test("업로드를 취소하면 전송을 멈추고 이전 사진을 둔다")
  func cancelsUpload() async {
    let data = Data([1])
    let store = TestStore(initialState: newState()) {
      BearerProfileFeature()
    } withDependencies: {
      $0.bearerUseCase = BearerUseCaseStub(uploadPhoto: { _, _ in AsyncThrowingStream { _ in } })
    }

    await store.send(.view(.photoPicked(data))) { $0.photoUpload = .uploading(data: data, progress: 0) }
    await store.receive(\.async.uploadPhoto)
    await store.send(.view(.photoCancelTapped)) { $0.photoUpload = .idle }
  }

  @Test("작은 사진은 이유를 보인다")
  func photoTooSmall() async {
    var state = newState()
    state.photoUpload = .uploading(data: Data([1]), progress: 0)
    let store = TestStore(initialState: state) { BearerProfileFeature() }

    await store.send(.inner(.photoFailed(.photoTooSmall))) {
      $0.photoUpload = .failed("256×256보다 큰 사진을 골라 주세요")
    }
  }

  @Test("공동 기수 초대 코드를 팝업으로 보인다")
  func invites() async {
    let invite = BearerInvite(code: "ABC234", expiresAt: Date(timeIntervalSince1970: 0))
    let store = TestStore(initialState: newState()) {
      BearerProfileFeature()
    } withDependencies: {
      $0.bearerUseCase = BearerUseCaseStub(inviteCoBearer: { _ in invite })
    }

    await store.send(.view(.inviteTapped)) { $0.isInviting = true }
    await store.receive(\.async.invite)
    await store.receive(\.inner.invited) {
      $0.isInviting = false
      $0.destination = .alert(.coBearerInvite(code: "ABC234"))
    }
    await store.send(.destination(.presented(.alert(.confirmTapped)))) { $0.destination = nil }
  }

  @Test("깃발 삭제는 마이에서 연 수정의 원래 기수에게만 보인다")
  func deleteMenuOnlyForOwnerInEditMode() {
    #expect(ownerEditState().showsDeleteMenu)
    #expect(!BearerProfileFeature.State(
      festivalID: "fst_1",
      flagID: "flg_1",
      profile: BearerSample.profile,
      isEditMode: true
    ).showsDeleteMenu)
    #expect(!BearerProfileFeature.State(
      festivalID: "fst_1",
      flagID: "flg_1",
      profile: BearerSample.profile,
      isOwner: true
    ).showsDeleteMenu)
    #expect(!newState().showsDeleteMenu)
  }

  @Test("공동 기수는 깃발 삭제를 눌러도 확인 팝업을 띄우지 않는다")
  func coBearerCannotDelete() async {
    let store = TestStore(initialState: BearerProfileFeature.State(
      festivalID: "fst_1",
      flagID: "flg_1",
      profile: BearerSample.profile,
      isEditMode: true
    )) {
      BearerProfileFeature()
    }

    await store.send(.view(.deleteTapped))
  }

  @Test("삭제를 확인하면 깃발을 지우고 부모에 알린다")
  func deleteConfirmedDeletesAndNotifiesParent() async {
    let deleted = LockIsolated<[String]>([])
    let store = TestStore(initialState: ownerEditState()) {
      BearerProfileFeature()
    } withDependencies: {
      $0.bearerUseCase = BearerUseCaseStub(deleteFlag: { flagID in
        deleted.withValue { $0.append(flagID) }
      })
    }

    await store.send(.view(.deleteTapped)) { $0.deleteAlert = .bearerDeleteFlag(
        name: BearerSample.profile.name,
        followerCount: BearerSample.profile.followerCount
      )
    }
    await store.send(.deleteAlert(.presented(.confirmTapped))) {
      $0.deleteAlert = nil
      $0.isDeletePending = true
    }
    await store.receive(\.async.delete)
    await store.receive(\.inner.deleted) { $0.isDeletePending = false }
    await store.receive(\.delegate.deleted)
    #expect(deleted.value == ["flg_1"])
  }

  @Test("삭제 팝업에서 취소하면 지우지 않는다")
  func deleteCancelledKeepsFlag() async {
    let store = TestStore(initialState: ownerEditState()) {
      BearerProfileFeature()
    }

    await store.send(.view(.deleteTapped)) { $0.deleteAlert = .bearerDeleteFlag(
        name: BearerSample.profile.name,
        followerCount: BearerSample.profile.followerCount
      )
    }
    await store.send(.deleteAlert(.presented(.cancelTapped))) { $0.deleteAlert = nil }
  }

  @Test("삭제에 실패하면 이유를 팝업으로 알리고 화면을 닫지 않는다")
  func deleteFailureShowsMessage() async {
    let cases: [(error: BearerError, message: String)] = [
      (.notOwner, "처음 깃발을 만든 기수만 지울 수 있어요"),
      (.unavailable, "깃발을 지우지 못했어요. 잠시 후 다시 시도해 주세요"),
    ]
    for item in cases {
      let error = item.error
      let message = item.message
      let store = TestStore(initialState: ownerEditState()) {
        BearerProfileFeature()
      } withDependencies: {
        $0.bearerUseCase = BearerUseCaseStub(deleteFlag: { _ in throw error })
      }

      await store.send(.view(.deleteTapped)) { $0.deleteAlert = .bearerDeleteFlag(
        name: BearerSample.profile.name,
        followerCount: BearerSample.profile.followerCount
      )
    }
      await store.send(.deleteAlert(.presented(.confirmTapped))) {
        $0.deleteAlert = nil
        $0.isDeletePending = true
      }
      await store.receive(\.async.delete)
      await store.receive(\.inner.deleteFailed) {
        $0.isDeletePending = false
        $0.destination = .alert(.bearerDeleteFlagFailed(message: message))
      }
    }
  }

  @Test("여러 페스티벌 깃발의 공동 기수는 이름·소개·태그를 보내지 않는다")
  func coBearerOmitsSharedFields() {
    var state = ownerEditState()
    #expect(state.change.includesSharedFields)
    state = BearerProfileFeature.State(
      festivalID: "fst_1",
      flagID: "flg_1",
      profile: BearerSample.profile,
      isEditMode: true
    )
    state.festivals = [
      festival("fst_1"),
      festival("fst_2")
    ]
    #expect(!state.canEditShared)
    #expect(!state.change.includesSharedFields)
    #expect(!state.canManageFestivals)
  }

  @Test("같은 선택의 페스티벌 추가를 다시 보내면 같은 멱등키를 쓴다")
  func addRetryReusesKey() async {
    let keys = LockIsolated<[String]>([])
    var state = BearerFestivalAddFeature.State(
      flagID: "flg_1",
      joinedIDs: ["fst_1"]
    )
    state.selectedIDs = ["fst_2"]
    let store = TestStore(initialState: state) {
      BearerFestivalAddFeature()
    } withDependencies: {
      $0.uuid = .incrementing
      $0.bearerUseCase = BearerUseCaseStub(addFestivalsHandler: { _, _, key in
        keys.withValue { $0.append(key) }
        throw BearerError.offline
      })
    }
    store.exhaustivity = .off

    await store.send(.view(.addTapped))
    await store.skipReceivedActions()
    await store.send(.view(.addTapped))
    await store.skipReceivedActions()

    #expect(keys.value.count == 2)
    #expect(Set(keys.value).count == 1)
  }

  private func festival(_ festivalID: String) -> BearerFlagFestival {
    return BearerFlagFestival(
      festivalID: festivalID,
      flagID: "flg_\(festivalID)",
      name: festivalID
    )
  }

  @Test("고른 페스티벌을 더하면 참여 목록을 부모에게 돌려준다")
  func addsFestivals() async {
    let joined = [
      festival("fst_1"),
      festival("fst_2")
    ]
    var state = BearerFestivalAddFeature.State(
      flagID: "flg_1",
      joinedIDs: ["fst_1"]
    )
    state.selectedIDs = ["fst_2"]
    let store = TestStore(initialState: state) {
      BearerFestivalAddFeature()
    } withDependencies: {
      $0.uuid = .incrementing
      $0.bearerUseCase = BearerUseCaseStub(addFestivalsHandler: { _, _, _ in joined })
    }
    store.exhaustivity = .off(showSkippedAssertions: false)

    await store.send(.view(.addTapped))
    #expect(store.state.isSaving)
    await store.receive(.delegate(.added(joined)))
    #expect(!store.state.isSaving)
  }

  @Test("원래 기수가 다른 페스티벌을 빼면 참여 목록에서 지운다")
  func removesFestival() async {
    var state = ownerEditState()
    state.festivals = [
      festival("fst_1"),
      festival("fst_2")
    ]
    let store = TestStore(initialState: state) {
      BearerProfileFeature()
    } withDependencies: {
      $0.analyticsUseCase.track = { _ in }
      $0.bearerUseCase = BearerUseCaseStub(removeFestivalHandler: { _, _ in })
    }
    store.exhaustivity = .off(showSkippedAssertions: false)

    await store.send(.view(.festivalChipTapped("fst_2")))
    await store.send(.removeAlert(.presented(.confirmTapped)))
    await store.skipReceivedActions()
    await store.finish()
    #expect(store.state.festivals.map(\.festivalID) == ["fst_1"])
  }

  private func ownerEditState() -> BearerProfileFeature.State {
    return BearerProfileFeature.State(
      festivalID: "fst_1",
      flagID: "flg_1",
      profile: BearerSample.profile,
      isEditMode: true,
      isOwner: true
    )
  }
}
