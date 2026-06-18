import SwiftUI

struct WorktreeListView: View {
  let client: SupacodeClient

  @State private var worktrees: [Worktree] = []
  @State private var loading = false
  @State private var error: String?

  var body: some View {
    List {
      if worktrees.isEmpty, !loading {
        ContentUnavailableView(
          "No Worktrees",
          systemImage: "rectangle.dashed",
          description: Text("Pull to refresh, or open a repo in Supacode on the Mac.")
        )
      }
      ForEach(worktrees) { worktree in
        NavigationLink(value: worktree) {
          HStack {
            Image(systemName: worktree.focused ? "largecircle.fill.circle" : "circle")
              .foregroundStyle(worktree.focused ? Color.accentColor : .secondary)
            Text(worktree.id)
              .font(.system(.body, design: .monospaced))
              .lineLimit(1)
              .truncationMode(.middle)
          }
        }
      }
    }
    .navigationTitle("Worktrees")
    .navigationDestination(for: Worktree.self) { worktree in
      WorktreeDetailView(client: client, worktree: worktree)
    }
    .overlay { if loading && worktrees.isEmpty { ProgressView() } }
    .refreshable { await load() }
    .task { await load() }
    .errorAlert($error)
  }

  private func load() async {
    loading = true
    defer { loading = false }
    do {
      worktrees = try await client.listWorktrees()
    } catch {
      self.error = (error as? RemoteError)?.errorDescription ?? error.localizedDescription
    }
  }
}
