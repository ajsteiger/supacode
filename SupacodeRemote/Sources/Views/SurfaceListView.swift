import SwiftUI

struct SurfaceListView: View {
  let client: SupacodeClient
  let worktree: Worktree
  let tab: Tab

  @State private var surfaces: [Surface] = []
  @State private var loading = false
  @State private var error: String?

  var body: some View {
    List {
      ForEach(surfaces) { surface in
        NavigationLink {
          SurfaceControlView(client: client, worktree: worktree, tab: tab, surface: surface)
        } label: {
          HStack {
            Image(systemName: surface.focused ? "largecircle.fill.circle" : "circle")
              .foregroundStyle(surface.focused ? Color.accentColor : .secondary)
            Text(surface.id)
              .font(.system(.body, design: .monospaced))
              .lineLimit(1)
              .truncationMode(.middle)
          }
        }
        .swipeActions {
          Button("Close", role: .destructive) {
            performing($error) {
              try await client.closeSurface(worktree: worktree.id, tab: tab.id, surface: surface.id)
              await reload()
            }
          }
        }
      }
      if surfaces.isEmpty, !loading {
        Text("No surfaces.").foregroundStyle(.secondary)
      }
    }
    .navigationTitle("Surfaces")
    .navigationBarTitleDisplayMode(.inline)
    .overlay { if loading && surfaces.isEmpty { ProgressView() } }
    .refreshable { await reload() }
    .task { await reload() }
    .errorAlert($error)
  }

  private func reload() async {
    loading = true
    defer { loading = false }
    do {
      surfaces = try await client.listSurfaces(worktree: worktree.id, tab: tab.id)
    } catch {
      self.error = (error as? RemoteError)?.errorDescription ?? error.localizedDescription
    }
  }
}
