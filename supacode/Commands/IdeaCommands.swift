import AppKit
import ComposableArchitecture
import SupacodeSettingsFeature
import SupacodeSettingsShared
import SwiftUI

struct SupacodeCommands: Commands {
  @Bindable var store: StoreOf<AppFeature>

  var body: some Commands {
    WorktreeCommands(store: store)
    IdeaCommands(store: store)
  }
}

struct IdeaCommands: Commands {
  @Bindable var store: StoreOf<AppFeature>

  var body: some Commands {
    let captureIdea = AppShortcuts.captureIdea.effective(from: store.settings.shortcutOverrides)
    CommandMenu("Ideas") {
      Button("Capture Idea…", systemImage: "lightbulb") {
        store.send(.presentIdeaCapture)
      }
      .appKeyboardShortcut(captureIdea)
      .help("Capture Idea (\(captureIdea?.display ?? "none"))")
    }
  }
}
