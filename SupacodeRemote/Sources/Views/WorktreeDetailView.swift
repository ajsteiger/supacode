import SwiftUI

struct WorktreeDetailView: View {
  let client: SupacodeClient
  let worktree: Worktree

  @State private var scripts: [Script] = []
  @State private var error: String?
  @State private var confirmingDelete = false
  @State private var busy = false

  var body: some View {
    List {
      Section("Worktree") {
        Text(worktree.displayName)
        Text(worktree.fullPath)
          .font(.system(.footnote, design: .monospaced))
          .foregroundStyle(.secondary)
          .textSelection(.enabled)
      }

      Section("Actions") {
        button("Focus", systemImage: "scope") { try await client.focusWorktree(worktree.id) }
        button("Run Primary Script", systemImage: "play.fill") { try await client.runScript(worktree: worktree.id) }
        button("Stop Scripts", systemImage: "stop.fill") { try await client.stopScript(worktree: worktree.id) }
        button("Pin", systemImage: "pin") { try await client.pinWorktree(worktree.id) }
        button("Unpin", systemImage: "pin.slash") { try await client.unpinWorktree(worktree.id) }
        button("Archive", systemImage: "archivebox") { try await client.archiveWorktree(worktree.id) }
        button("Unarchive", systemImage: "tray.and.arrow.up") { try await client.unarchiveWorktree(worktree.id) }
      }

      Section("Terminals") {
        NavigationLink {
          TabListView(client: client, worktree: worktree)
        } label: {
          Label("Tabs & Surfaces", systemImage: "rectangle.split.2x1")
        }
      }

      Section("Scripts") {
        if scripts.isEmpty {
          Text("No scripts configured.").foregroundStyle(.secondary)
        }
        ForEach(scripts) { script in
          HStack {
            VStack(alignment: .leading) {
              Text(script.name.isEmpty ? script.id : script.name)
              Text(script.kind).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if script.running {
              Button {
                performing($error) { try await client.stopScript(worktree: worktree.id, script: script.id) }
              } label: { Image(systemName: "stop.circle") }
            } else {
              Button {
                performing($error) { try await client.runScript(worktree: worktree.id, script: script.id) }
              } label: { Image(systemName: "play.circle") }
            }
          }
          .buttonStyle(.borderless)
        }
      }

      Section {
        Button("Delete Worktree", role: .destructive) { confirmingDelete = true }
      }
    }
    .navigationTitle(worktree.displayName)
    .navigationBarTitleDisplayMode(.inline)
    .disabled(busy)
    .refreshable { await loadScripts() }
    .task { await loadScripts() }
    .errorAlert($error)
    .confirmationDialog(
      "Delete this worktree?",
      isPresented: $confirmingDelete,
      titleVisibility: .visible
    ) {
      Button("Delete", role: .destructive) {
        performing($error) { try await client.deleteWorktree(worktree.id) }
      }
      Button("Cancel", role: .cancel) {}
    }
  }

  private func button(
    _ title: String,
    systemImage: String,
    action: @escaping () async throws -> Void
  ) -> some View {
    Button {
      performing($error, action)
    } label: {
      Label(title, systemImage: systemImage)
    }
  }

  private func loadScripts() async {
    do {
      scripts = try await client.listScripts(worktree: worktree.id)
    } catch {
      self.error = (error as? RemoteError)?.errorDescription ?? error.localizedDescription
    }
  }
}
