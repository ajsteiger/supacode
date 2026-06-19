import Foundation
import OrderedCollections

extension AppFeature.State {
  var ideaCaptureDestinations: [IdeaLogDestination] {
    [.global]
      + repositories.repositories.map { repository in
        let customName = repositories.sidebar.sections[repository.id]?.title
        let name = Repository.sidebarDisplayName(custom: customName, fallback: repository.name)
        return IdeaLogDestination.repository(
          id: repository.id,
          rootURL: repository.rootURL,
          name: name,
          isGitRepository: repository.isGitRepository
        )
      }
  }
}
