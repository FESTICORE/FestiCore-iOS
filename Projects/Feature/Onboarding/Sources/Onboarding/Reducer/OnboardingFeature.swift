import ComposableArchitecture

@Reducer
public struct OnboardingFeature {
  @ObservableState
  public struct State: Equatable {
    public var page = 0

    public init() {}
  }

  public enum Action: ViewAction {
    case view(View)
    case delegate(DelegateAction)
  }

  @CasePathable
  public enum View {
    case pageChanged(Int)
    case nextTapped
    case skipTapped
  }

  @CasePathable
  public enum DelegateAction {
    case completed
  }

  /// 마지막 페이지에 도착한 뒤 로그인으로 넘어가기까지 기다리는 시간.
  static let autoCompleteDelay: Duration = .milliseconds(400)

  enum CancelID: Hashable {
    case autoComplete
  }

  @Dependency(\.continuousClock) private var clock

  public init() {}

  public var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case let .view(viewAction):
        return handleViewAction(state: &state, action: viewAction)
      case .delegate:
        return .none
      }
    }
  }
}

private extension OnboardingFeature {
  func handleViewAction(state: inout State, action: View) -> Effect<Action> {
    switch action {
    case let .pageChanged(page):
      let previous = state.page
      state.page = min(max(page, 0), OnboardingPage.all.count - 1)
      return pageEffect(
        from: previous,
        state: state
      )
    case .nextTapped:
      guard state.page < OnboardingPage.all.count - 1 else {
        return complete()
      }
      state.page += 1
      return pageEffect(
        from: state.page - 1,
        state: state
      )
    case .skipTapped:
      return complete()
    }
  }

  /// 마지막 페이지에 새로 도착하면 잠시 뒤 완료하고, 마지막 페이지를 떠나면 예약을 취소한다.
  func pageEffect(
    from previous: Int,
    state: State
  ) -> Effect<Action> {
    let lastPage = OnboardingPage.all.count - 1
    guard state.page == lastPage else {
      return .cancel(id: CancelID.autoComplete)
    }
    guard previous != lastPage else {
      return .none
    }
    return .run { [clock] send in
      try await clock.sleep(for: Self.autoCompleteDelay)
      await send(.delegate(.completed))
    }
    .cancellable(
      id: CancelID.autoComplete,
      cancelInFlight: true
    )
  }

  func complete() -> Effect<Action> {
    return .concatenate(
      .cancel(id: CancelID.autoComplete),
      .send(.delegate(.completed))
    )
  }
}
