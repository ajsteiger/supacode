import SwiftUI

/// The remote-control surface: type a command and send it into the terminal
/// running on the Mac (this is what drives the coding agent).
struct SurfaceControlView: View {
  let client: SupacodeClient
  let worktree: Worktree
  let tab: Tab
  let surface: Surface

  @State private var input = ""
  @State private var appendReturn = true
  @State private var error: String?
  @State private var lastSent: String?
  @FocusState private var fieldFocused: Bool

  private let quickKeys: [(label: String, value: String)] = [
    ("Enter", "\r"),
    ("Ctrl-C", "\u{03}"),
    ("Esc", "\u{1B}"),
    ("↑", "\u{1B}[A"),
    ("↓", "\u{1B}[B"),
    ("y", "y\r"),
    ("n", "n\r"),
  ]

  var body: some View {
    Form {
      Section("Send Input") {
        TextField("Type a command…", text: $input, axis: .vertical)
          .font(.system(.body, design: .monospaced))
          .lineLimit(1...6)
          .autocorrectionDisabled()
          .textInputAutocapitalization(.never)
          .focused($fieldFocused)
        Toggle("Append Return", isOn: $appendReturn)
        Button {
          send(input + (appendReturn ? "\r" : ""))
          input = ""
        } label: {
          Label("Send", systemImage: "paperplane.fill").frame(maxWidth: .infinity)
        }
        .disabled(input.isEmpty)
      }

      Section("Quick Keys") {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack {
            ForEach(quickKeys, id: \.label) { key in
              Button(key.label) { send(key.value) }
                .buttonStyle(.bordered)
                .font(.system(.callout, design: .monospaced))
            }
          }
        }
      }

      Section("Surface") {
        Button {
          performing($error) {
            try await client.focusSurface(worktree: worktree.id, tab: tab.id, surface: surface.id)
          }
        } label: { Label("Focus", systemImage: "scope") }

        Button {
          performing($error) {
            _ = try await client.splitSurface(
              worktree: worktree.id, tab: tab.id, surface: surface.id, direction: .vertical)
          }
        } label: { Label("Split Vertical", systemImage: "rectangle.split.2x1") }

        Button {
          performing($error) {
            _ = try await client.splitSurface(
              worktree: worktree.id, tab: tab.id, surface: surface.id, direction: .horizontal)
          }
        } label: { Label("Split Horizontal", systemImage: "rectangle.split.1x2") }

        Text(surface.id)
          .font(.system(.caption2, design: .monospaced))
          .foregroundStyle(.secondary)
          .textSelection(.enabled)
      }

      if let lastSent {
        Section("Last Sent") {
          Text(lastSent.debugDescription)
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(.secondary)
        }
      }
    }
    .navigationTitle("Control")
    .navigationBarTitleDisplayMode(.inline)
    .errorAlert($error)
  }

  private func send(_ text: String) {
    guard !text.isEmpty else { return }
    lastSent = text
    performing($error) {
      try await client.sendInput(worktree: worktree.id, tab: tab.id, surface: surface.id, input: text)
    }
  }
}
