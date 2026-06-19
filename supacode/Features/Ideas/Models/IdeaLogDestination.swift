import Foundation
import SupacodeSettingsShared

struct IdeaLogDestination: Equatable, Hashable, Identifiable, Sendable {
  enum Kind: Equatable, Hashable, Sendable {
    case global
    case repository(rootURL: URL)
  }

  let id: String
  let label: String
  let subtitle: String?
  let kind: Kind

  static let global = IdeaLogDestination(
    id: "global",
    label: "Global Ideas",
    subtitle: nil,
    kind: .global
  )

  static func repository(
    id: Repository.ID,
    rootURL: URL,
    name: String,
    isGitRepository: Bool
  ) -> IdeaLogDestination {
    IdeaLogDestination(
      id: "repository:\(id)",
      label: name,
      subtitle: isGitRepository ? "Repository" : "Folder",
      kind: .repository(rootURL: rootURL.standardizedFileURL)
    )
  }

  nonisolated var logURL: URL {
    switch kind {
    case .global:
      SupacodePaths.globalIdeasURL
    case .repository(let rootURL):
      SupacodePaths.repositoryIdeasURL(for: rootURL)
    }
  }

  nonisolated var logTitle: String {
    switch kind {
    case .global:
      "Supacode Global Ideas"
    case .repository:
      "\(label) Ideas"
    }
  }
}
