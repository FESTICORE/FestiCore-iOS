import ComposableArchitecture
import Foundation

@Reducer
public struct FestivalSwitcherFeature {
  public init() {}

  @ObservableState
  public struct State: Equatable {
    public struct Item: Equatable, Identifiable {
      public let id: String
      public let name: String
      public let subtitle: String
      public let thumbnailURL: URL?

      public init(
        id: String,
        name: String,
        subtitle: String,
        thumbnailURL: URL?
      ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.thumbnailURL = thumbnailURL
      }
    }

    public var festivals: [Item]
    public var selectedFestivalID: String?
    /// 밀어서 삭제한 뒤 2초 동안 안내를 보인다.
    public var showsRemovedToast = false

    public init(
      festivals: [Item],
      selectedFestivalID: String?
    ) {
      self.festivals = festivals
      self.selectedFestivalID = selectedFestivalID
    }
  }

  @CasePathable
  public enum Action: ViewAction, Equatable {
    case view(View)
    case inner(InnerAction)
    case delegate(Delegate)
  }

  // MARK: - View

  @CasePathable
  public enum View: Equatable {
    case festivalTapped(String)
    case allFestivalsTapped
    case removeTapped(String)
  }

  @CasePathable
  public enum InnerAction: Equatable {
    case toastExpired
  }

  // MARK: - Delegate

  @CasePathable
  public enum Delegate: Equatable {
    case festivalSelected(String)
    case seeAllFestivals
    case festivalRemoved(String)
  }

  private enum CancelID { case toast }

  @Dependency(\.continuousClock) private var clock

  public var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case let .view(viewAction):
        return handleViewAction(
          state: &state,
          action: viewAction
        )
      case .inner(.toastExpired):
        state.showsRemovedToast = false
        return .none
      case .delegate:
        return .none
      }
    }
  }
}

private extension FestivalSwitcherFeature {
  func handleViewAction(
    state: inout State,
    action: View
  ) -> Effect<Action> {
    switch action {
    case let .festivalTapped(id):
      guard state.festivals.contains(where: { $0.id == id }) else { return .none }
      return .send(.delegate(.festivalSelected(id)))
    case .allFestivalsTapped:
      return .send(.delegate(.seeAllFestivals))
    case let .removeTapped(id):
      // 지금 보고 있는 페스티벌은 뺄 수 없다.
      guard id != state.selectedFestivalID, state.festivals.contains(where: { $0.id == id }) else { return .none }
      state.festivals.removeAll { $0.id == id }
      state.showsRemovedToast = true
      return .merge(
        .send(.delegate(.festivalRemoved(id))),
        .run { send in
          try await clock.sleep(for: .seconds(2))
          await send(.inner(.toastExpired))
        }
        .cancellable(
          id: CancelID.toast,
          cancelInFlight: true
        )
      )
    }
  }
}
