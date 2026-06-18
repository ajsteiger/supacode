import SwiftUI

/// Switches between the connection form and the connected tab layout.
struct RootView: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    if model.isConnected, let client = model.client {
      ConnectedView(client: client)
    } else {
      ConnectionView()
    }
  }
}

/// Tabbed control surface shown once connected.
private struct ConnectedView: View {
  let client: SupacodeClient
  @Environment(AppModel.self) private var model

  var body: some View {
    TabView {
      NavigationStack {
        WorktreeListView(client: client)
      }
      .tabItem { Label("Worktrees", systemImage: "rectangle.split.3x1") }

      NavigationStack {
        RepoListView(client: client)
      }
      .tabItem { Label("Repos", systemImage: "folder") }

      NavigationStack {
        StatusView()
      }
      .tabItem { Label("Connection", systemImage: "antenna.radiowaves.left.and.right") }
    }
  }
}

/// Connection status + disconnect, shown in the third tab.
private struct StatusView: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    List {
      Section("Host") {
        LabeledContent("Address", value: "\(model.config.username)@\(model.config.host):\(model.config.port)")
        LabeledContent("Auth", value: model.config.authKind == .password ? "Password" : "RSA key")
        LabeledContent("CLI", value: model.config.cliPath)
      }
      Section {
        Button("Bring Supacode to Front") {
          Task { try? await model.client?.bringToFront() }
        }
        Button("Disconnect", role: .destructive) {
          Task { await model.disconnect() }
        }
      }
    }
    .navigationTitle("Connection")
  }
}
