import SwiftUI

private struct ErrorAlertModifier: ViewModifier {
  @Binding var message: String?

  func body(content: Content) -> some View {
    content.alert(
      "Something went wrong",
      isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } }),
      presenting: message
    ) { _ in
      Button("OK", role: .cancel) { message = nil }
    } message: { text in
      Text(text)
    }
  }
}

extension View {
  /// Presents an alert whenever `message` is non-nil.
  func errorAlert(_ message: Binding<String?>) -> some View {
    modifier(ErrorAlertModifier(message: message))
  }
}

/// Runs an async throwing action, routing any error into a binding for display.
@MainActor
func performing(
  _ errorBinding: Binding<String?>,
  _ action: @escaping () async throws -> Void
) {
  Task {
    do {
      try await action()
    } catch {
      errorBinding.wrappedValue = (error as? RemoteError)?.errorDescription ?? error.localizedDescription
    }
  }
}
