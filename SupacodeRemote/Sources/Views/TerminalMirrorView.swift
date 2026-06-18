import SwiftUI

/// Read-only render of a mirrored terminal grid. Plain monospaced text (the Mac
/// sends the already-rendered screen, sans color), horizontally and vertically
/// scrollable, auto-pinned to the last line as new output streams in.
struct TerminalMirrorView: View {
  let mirror: SurfaceMirror

  var body: some View {
    ScrollViewReader { proxy in
      ScrollView([.vertical, .horizontal]) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(mirror.lines.enumerated()), id: \.offset) { index, line in
            // A space keeps empty rows from collapsing so the grid stays stable.
            Text(line.isEmpty ? " " : line)
              .fixedSize(horizontal: true, vertical: false)
              .id(index)
          }
        }
        .font(.system(.caption2, design: .monospaced))
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
      }
      .background(Color(.secondarySystemBackground))
      .clipShape(RoundedRectangle(cornerRadius: 8))
      .overlay {
        if mirror.lines.isEmpty {
          statusOverlay
        }
      }
      .onChange(of: mirror.lines.count) {
        withAnimation(.linear(duration: 0.1)) {
          proxy.scrollTo(mirror.lines.count - 1, anchor: .bottom)
        }
      }
    }
  }

  @ViewBuilder
  private var statusOverlay: some View {
    switch mirror.status {
    case .connecting, .idle:
      ProgressView("Connecting…")
    case .live:
      Text("Waiting for output…").foregroundStyle(.secondary)
    case .ended:
      Text("Mirror ended.").foregroundStyle(.secondary)
    case .failed(let message):
      ContentUnavailableView("Mirror Failed", systemImage: "xmark.octagon", description: Text(message))
    }
  }
}
