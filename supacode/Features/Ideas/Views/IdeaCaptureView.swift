import ComposableArchitecture
import SwiftUI

struct IdeaCaptureView: View {
  @Bindable var store: StoreOf<IdeaCaptureFeature>
  @FocusState private var isNoteFocused: Bool

  var body: some View {
    Form {
      Section {
        Picker("Queue", selection: $store.selectedDestinationID) {
          ForEach(store.destinations) { destination in
            Text(destination.label).tag(destination.id)
          }
        }
        TextEditor(text: $store.note)
          .frame(minHeight: 120)
          .focused($isNoteFocused)
          .disabled(store.isSubmitting)
          .accessibilityLabel("Idea")
      } header: {
        Text("Capture Idea")
      } footer: {
        if let errorMessage = store.errorMessage {
          Text(errorMessage)
            .foregroundStyle(.red)
        }
      }
      .headerProminence(.increased)
    }
    .formStyle(.grouped)
    .scrollBounceBehavior(.basedOnSize)
    .safeAreaInset(edge: .bottom, spacing: 0) {
      HStack {
        if store.isSubmitting {
          ProgressView()
            .controlSize(.small)
        }
        Spacer()
        Button("Cancel") {
          store.send(.cancelButtonTapped)
        }
        .keyboardShortcut(.cancelAction)
        .disabled(store.isSubmitting)
        .help("Cancel (Esc)")
        Button("Add Idea") {
          submit()
        }
        .keyboardShortcut(.defaultAction)
        .disabled(!store.canSubmit)
        .help("Add Idea (↩)")
      }
      .padding(.horizontal, 20)
      .padding(.bottom, 20)
    }
    .frame(minWidth: 440)
    .task { isNoteFocused = true }
  }

  private func submit() {
    guard store.canSubmit else { return }
    store.send(.submitButtonTapped)
  }
}
