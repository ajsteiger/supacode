import SwiftUI

/// Primary worktree screen: lands you straight on the focused terminal — a live
/// read-only mirror of the surface plus the controls to type into it. Switching
/// tabs/surfaces and the worktree's management actions live in the toolbar, so
/// the common case (watch + send input) is zero extra taps.
struct WorktreeTerminalView: View {
  let client: SupacodeClient
  let worktree: Worktree

  @Environment(AppModel.self) private var model

  @State private var tabs: [Tab] = []
  @State private var surfaces: [Surface] = []
  @State private var selectedTab: Tab?
  @State private var selectedSurface: Surface?
  @State private var mirror = SurfaceMirror()
  @State private var loading = false
  @State private var error: String?

  @State private var input = ""
  @State private var appendReturn = true
  @FocusState private var inputFocused: Bool

  private let quickKeys: [(label: String, value: String)] = [
    ("Enter", "\r"),
    ("Ctrl-C", "\u{03}"),
    ("Esc", "\u{1B}"),
    ("↑", "\u{1B}[A"),
    ("↓", "\u{1B}[B"),
    ("Tab", "\t"),
    ("y", "y\r"),
    ("n", "n\r"),
  ]

  var body: some View {
    VStack(spacing: 8) {
      if selectedSurface == nil, !loading {
        ContentUnavailableView {
          Label("No Terminal", systemImage: "rectangle.dashed")
        } description: {
          Text("This worktree has no open surfaces.")
        } actions: {
          Button("New Tab") { newTab() }
        }
      } else {
        TerminalMirrorView(mirror: mirror)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
        controls
      }
    }
    .padding(.horizontal)
    .padding(.bottom, 8)
    .navigationTitle(worktree.displayName)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar { toolbarContent }
    .overlay { if loading { ProgressView() } }
    .task { await bootstrap() }
    .onDisappear { mirror.stop() }
    .errorAlert($error)
  }

  // MARK: - Subviews.

  @ViewBuilder
  private var controls: some View {
    VStack(spacing: 6) {
      HStack(spacing: 6) {
        TextField("Type a command…", text: $input, axis: .vertical)
          .font(.system(.body, design: .monospaced))
          .lineLimit(1...4)
          .autocorrectionDisabled()
          .textInputAutocapitalization(.never)
          .focused($inputFocused)
          .textFieldStyle(.roundedBorder)
        Button {
          send(input + (appendReturn ? "\r" : ""))
          input = ""
        } label: {
          Image(systemName: "paperplane.fill")
        }
        .buttonStyle(.borderedProminent)
        .disabled(input.isEmpty || selectedSurface == nil)
      }

      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 6) {
          Toggle("⏎", isOn: $appendReturn)
            .toggleStyle(.button)
            .font(.system(.callout, design: .monospaced))
            .help("Append Return when sending")
          Divider().frame(height: 20)
          ForEach(quickKeys, id: \.label) { key in
            Button(key.label) { send(key.value) }
              .buttonStyle(.bordered)
              .font(.system(.callout, design: .monospaced))
              .disabled(selectedSurface == nil)
          }
        }
      }
    }
  }

  @ToolbarContentBuilder
  private var toolbarContent: some ToolbarContent {
    ToolbarItem(placement: .principal) {
      if tabs.count > 1 || surfaces.count > 1 {
        Menu {
          surfacePicker
        } label: {
          Label(targetSummary, systemImage: "rectangle.split.2x1")
            .labelStyle(.titleAndIcon)
        }
      }
    }
    ToolbarItem(placement: .topBarTrailing) {
      Menu {
        Button { newTab() } label: { Label("New Tab", systemImage: "plus.rectangle") }
        Button { Task { await bootstrap() } } label: { Label("Refresh", systemImage: "arrow.clockwise") }
        NavigationLink {
          WorktreeDetailView(client: client, worktree: worktree)
        } label: {
          Label("Worktree Actions…", systemImage: "slider.horizontal.3")
        }
      } label: {
        Image(systemName: "ellipsis.circle")
      }
    }
  }

  @ViewBuilder
  private var surfacePicker: some View {
    ForEach(tabs) { tab in
      Section(tab.focused ? "Tab (focused)" : "Tab") {
        Button {
          Task { await select(tab: tab) }
        } label: {
          Label(shortID(tab.id), systemImage: tab.id == selectedTab?.id ? "checkmark" : "rectangle")
        }
      }
    }
    if surfaces.count > 1 {
      Section("Surfaces in this tab") {
        ForEach(surfaces) { surface in
          Button {
            select(surface: surface)
          } label: {
            Label(
              shortID(surface.id),
              systemImage: surface.id == selectedSurface?.id ? "checkmark" : "squareshape.split.2x2"
            )
          }
        }
      }
    }
  }

  private var targetSummary: String {
    guard let selectedSurface else { return "Terminal" }
    return "Surface \(shortID(selectedSurface.id))"
  }

  private func shortID(_ id: String) -> String { String(id.prefix(8)) }

  // MARK: - Actions.

  private func bootstrap() async {
    loading = true
    defer { loading = false }
    do {
      tabs = try await client.listTabs(worktree: worktree.id)
      let tab = tabs.first(where: \.focused) ?? tabs.first
      selectedTab = tab
      await loadSurfaces(for: tab)
    } catch {
      self.error = (error as? RemoteError)?.errorDescription ?? error.localizedDescription
    }
  }

  private func select(tab: Tab) async {
    selectedTab = tab
    await loadSurfaces(for: tab)
  }

  private func loadSurfaces(for tab: Tab?) async {
    guard let tab else {
      surfaces = []
      selectedSurface = nil
      mirror.stop()
      return
    }
    do {
      surfaces = try await client.listSurfaces(worktree: worktree.id, tab: tab.id)
      let surface = surfaces.first(where: \.focused) ?? surfaces.first
      select(surface: surface)
    } catch {
      self.error = (error as? RemoteError)?.errorDescription ?? error.localizedDescription
    }
  }

  private func select(surface: Surface?) {
    selectedSurface = surface
    guard let surface, let streamingClient = model.makeStreamingClient() else {
      mirror.stop()
      return
    }
    mirror.start(client: streamingClient, worktree: worktree.id, surface: surface.id)
  }

  private func newTab() {
    performing($error) {
      _ = try await client.newTab(worktree: worktree.id)
      await bootstrap()
    }
  }

  private func send(_ text: String) {
    guard !text.isEmpty, let tab = selectedTab, let surface = selectedSurface else { return }
    performing($error) {
      try await client.sendInput(worktree: worktree.id, tab: tab.id, surface: surface.id, input: text)
    }
  }
}
