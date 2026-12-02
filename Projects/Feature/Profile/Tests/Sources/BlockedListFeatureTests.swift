//
//  BlockedListFeatureTests.swift
//  ProfileTests
//
//  Created by FestiCore on 12/1/26.
//

import ComposableArchitecture
import FestiCoreSharedUI
import FestivalDomainInterface
import Testing
@testable import Profile

@MainActor
struct BlockedListFeatureTests {
  @Test("목록 조회 후 확인한 종류의 차단만 해제한다")
  func fetchesAndUnblocksBothTypes() async {
    let flag = FestivalBlockedFlag(
      flagID: "flag-a",
      name: "호락호락"
    )
    let member = FestivalBlockedCrewMember(
      userID: "crew-a",
      nickname: "민지"
    )
    let requests = LockIsolated<[String]>([])
    let list = FestivalBlockedList(
      flags: [flag],
      crewMembers: [member]
    )
    let flagTarget = BlockedListFeature.Target.flag(flag)
    let memberTarget = BlockedListFeature.Target.crewMember(member)
    let store = TestStore(initialState: BlockedListFeature.State()) {
      BlockedListFeature()
    } withDependencies: {
      $0.analyticsUseCase.track = { _ in }
      $0.festivalFlagDetailUseCase = MockFestivalFlagDetailUseCase(
        blockedList: { return list },
        unblockFlag: { id in requests.withValue { $0.append("flag:\(id)") } },
        unblockCrewMember: { id in requests.withValue { $0.append("crew:\(id)") } }
      )
    }

    await store.send(.view(.onAppear)) {
      $0.load = .loading
    }
    await store.receive(\.async.load)
    await store.receive(\.inner.loaded) {
      $0.load = .loaded(list)
    }
    await store.send(.view(.unblockTapped(flagTarget))) {
      $0.confirmationTarget = flagTarget
      $0.confirmation = .alert(
        title: "호락호락 차단을 풀까요?",
        message: "깃발 목록과 라이브 보드에서 다시 보여요. 팔로우는 다시 눌러야 해요.",
        confirmTitle: "차단 해제"
      )
    }
    #expect(requests.value.isEmpty)
    await store.send(.confirmation(.presented(.confirmTapped))) {
      $0.confirmation = nil
      $0.confirmationTarget = nil
      $0.pendingUnblock = flagTarget
    }
    await store.receive(\.async.unblock)
    await store.receive(\.inner.unblocked) {
      $0.pendingUnblock = nil
      $0.load = .loaded(.init(
        flags: [],
        crewMembers: [member]
      ))
    }
    await store.receive(.delegate(.blocksChanged(unblockedCrewMemberID: nil)))

    await store.send(.view(.unblockTapped(memberTarget))) {
      $0.confirmationTarget = memberTarget
      $0.confirmation = .alert(
        title: "민지 차단을 풀까요?",
        message: "크루에서 이 크루원의 상태와 모이기 응답이 다시 보여요.",
        confirmTitle: "차단 해제"
      )
    }
    await store.send(.confirmation(.presented(.confirmTapped))) {
      $0.confirmation = nil
      $0.confirmationTarget = nil
      $0.pendingUnblock = memberTarget
    }
    await store.receive(\.async.unblock)
    await store.receive(\.inner.unblocked) {
      $0.pendingUnblock = nil
      $0.load = .loaded(.init(
        flags: [],
        crewMembers: []
      ))
    }
    await store.receive(.delegate(.blocksChanged(unblockedCrewMemberID: member.userID)))
    #expect(requests.value == ["flag:flag-a", "crew:crew-a"])
  }

  @Test("해제 실패 후 목록을 유지하고 다시 시도할 수 있다")
  func keepsEntryWhenUnblockFails() async {
    let flag = FestivalBlockedFlag(
      flagID: "flag-a",
      name: "호락호락"
    )
    let target = BlockedListFeature.Target.flag(flag)
    var state = BlockedListFeature.State()
    state.load = .loaded(.init(
      flags: [flag],
      crewMembers: []
    ))
    state.confirmationTarget = target
    state.confirmation = .alert(title: "호락호락 차단을 풀까요?")
    let store = TestStore(initialState: state) {
      BlockedListFeature()
    } withDependencies: {
      $0.analyticsUseCase.track = { _ in }
      $0.festivalFlagDetailUseCase = MockFestivalFlagDetailUseCase(
        unblockFlag: { _ throws(FestivalFlagBlockError) in throw .unavailable }
      )
    }

    await store.send(.confirmation(.presented(.confirmTapped))) {
      $0.confirmation = nil
      $0.confirmationTarget = nil
      $0.pendingUnblock = target
    }
    await store.receive(\.async.unblock)
    await store.receive(\.inner.unblockFailed) {
      $0.pendingUnblock = nil
      $0.showsUnblockFailure = true
    }
    #expect(store.state.load == state.load)
  }
}
