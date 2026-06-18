import SwiftUI

struct TabListView: View {
  let client: SupacodeClient
  let worktree: Worktree

  @State private var tabs: [Tab] = []
  @State private var loading = false
  @State private var error: String?

  var body: some View {
    List {
      ForEach(tabs) { tab in
        NavigationLink {
          SurfaceListView(client: client, worktree: worktree, tab: tab)
        } label: {
          row(for: tab)
        }
        .swipeActions {
          Button("Focus") {
            performing($error) { try await client.focusTab(worktree: worktree.id, tab: tab.id) }
          }
          Button("Close", role: .destructive) {
            performing($error) {
              try await client.closeTab(worktree: worktree.id, tab: tab.id)
              await reload()
            }
          }
        }
      }
      if tabs.isEmpty, !loading {
        Text("No tabs.").foregroundStyle(.secondary)
      }
    }
    .navigationTitle("Tabs")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button {
          performing($error) {
            _ = try await client.newTab(worktree: worktree.id)
            await reload()
          }
        } label: { Image(systemName: "plus") }
      }
    }
    .overlay { if loading && tabs.isEmpty { ProgressView() } }
    .refreshable { await reload() }
    .task { await reload() }
    .errorAlert($error)
  }

  private func row(for tab: Tab) -> some View {
    HStack {
      Image(systemName: tab.focused ? "largecircle.fill.circle" : "circle")
        .foregroundStyle(tab.focused ? Color.accentColor : .secondary)
      Text(tab.id)
        .font(.system(.body, design: .monospaced))
        .lineLimit(1)
        .truncationMode(.middle)
    }
  }

  private func reload() async {
    loading = true
    defer { loading = false }
    do {
      tabs = try await client.listTabs(worktree: worktree.id)
    } catch {
      self.error = (error as? RemoteError)?.errorDescription ?? error.localizedDescription
    }
  }
}
