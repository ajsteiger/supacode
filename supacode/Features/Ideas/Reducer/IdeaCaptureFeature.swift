import ComposableArchitecture
import Foundation

@Reducer
struct IdeaCaptureFeature {
  @ObservableState
  struct State: Equatable, Identifiable {
    let id = UUID()
    var destinations: [IdeaLogDestination]
    var selectedDestinationID: IdeaLogDestination.ID
    var note = ""
    var isSubmitting = false
    var errorMessage: String?

    init(destinations: [IdeaLogDestination]) {
      let resolvedDestinations = destinations.isEmpty ? [.global] : destinations
      self.destinations = resolvedDestinations
      selectedDestinationID = resolvedDestinations.first?.id ?? IdeaLogDestination.global.id
    }

    var trimmedNote: String {
      note.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var selectedDestination: IdeaLogDestination {
      destinations.first { $0.id == selectedDestinationID } ?? .global
    }

    var canSubmit: Bool {
      !isSubmitting && !trimmedNote.isEmpty
    }
  }

  enum Action: BindableAction, Equatable {
    case binding(BindingAction<State>)
    case cancelButtonTapped
    case submitButtonTapped
    case appendSucceeded(URL)
    case appendFailed(String)
    case delegate(Delegate)
  }

  @CasePathable
  enum Delegate: Equatable {
    case cancel
    case saved(URL)
  }

  @Dependency(IdeaLogClient.self) private var ideaLogClient

  var body: some Reducer<State, Action> {
    BindingReducer()
    Reduce { state, action in
      switch action {
      case .binding(\.note), .binding(\.selectedDestinationID):
        state.errorMessage = nil
        return .none

      case .binding:
        return .none

      case .cancelButtonTapped:
        return .send(.delegate(.cancel))

      case .submitButtonTapped:
        guard state.canSubmit else { return .none }
        let request = IdeaLogAppendRequest(
          note: state.trimmedNote,
          destination: state.selectedDestination,
          date: Date()
        )
        state.isSubmitting = true
        state.errorMessage = nil
        return .run { send in
          do {
            let url = try await ideaLogClient.append(request)
            await send(.appendSucceeded(url))
          } catch {
            await send(.appendFailed(error.localizedDescription))
          }
        }

      case .appendSucceeded(let url):
        state.isSubmitting = false
        return .send(.delegate(.saved(url)))

      case .appendFailed(let message):
        state.isSubmitting = false
        state.errorMessage = message.isEmpty ? "Unable to save the idea." : message
        return .none

      case .delegate:
        return .none
      }
    }
  }
}
