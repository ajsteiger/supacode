import SwiftUI

struct RepoListView: View {
  let client: SupacodeClient

  @State private var repos: [Repo] = []
  @State private var loading = false
  @State private var error: String?
  @State private var newWorktreeRepo: Repo?

  var body: some View {
    List {
      if repos.isEmpty, !loading {
        ContentUnavailableView(
          "No Repositories",
          systemImage: "folder.badge.questionmark",
          description: Text("Open a repo in Supacode on the Mac, then pull to refresh.")
        )
      }
      ForEach(repos) { repo in
        HStack {
          VStack(alignment: .leading, spacing: 2) {
            Text(repo.displayName)
              .lineLimit(1)
              .truncationMode(.middle)
            Text(repo.fullPath)
              .font(.system(.caption2, design: .monospaced))
              .foregroundStyle(.secondary)
              .lineLimit(1)
              .truncationMode(.head)
          }
          Spacer()
          Button {
            newWorktreeRepo = repo
          } label: {
            Image(systemName: "plus.rectangle.on.folder")
          }
          .buttonStyle(.borderless)
        }
      }
    }
    .navigationTitle("Repos")
    .overlay { if loading && repos.isEmpty { ProgressView() } }
    .refreshable { await reload() }
    .task { await reload() }
    .errorAlert($error)
    .sheet(item: $newWorktreeRepo) { repo in
      NewWorktreeSheet(client: client, repo: repo)
    }
  }

  private func reload() async {
    loading = true
    defer { loading = false }
    do {
      repos = try await client.listRepos()
    } catch {
      self.error = (error as? RemoteError)?.errorDescription ?? error.localizedDescription
    }
  }
}

/// Sheet for `repo worktree-new`.
private struct NewWorktreeSheet: View {
  let client: SupacodeClient
  let repo: Repo

  @Environment(\.dismiss) private var dismiss
  @State private var branch = ""
  @State private var base = ""
  @State private var fetch = false
  @State private var error: String?
  @State private var submitting = false

  var body: some View {
    NavigationStack {
      Form {
        Section("Repository") {
          Text(repo.displayName)
          Text(repo.fullPath)
            .font(.system(.footnote, design: .monospaced))
            .foregroundStyle(.secondary)
        }
        Section("New Worktree") {
          TextField("Branch name", text: $branch)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
          TextField("Base ref (optional)", text: $base)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
          Toggle("Fetch origin first", isOn: $fetch)
        }
      }
      .navigationTitle("New Worktree")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Create") {
            submitting = true
            performing($error) {
              try await client.newWorktree(
                repo: repo.id,
                branch: branch.isEmpty ? nil : branch,
                base: base.isEmpty ? nil : base,
                fetch: fetch
              )
              dismiss()
            }
          }
          .disabled(submitting)
        }
      }
      .errorAlert($error)
    }
  }
}
