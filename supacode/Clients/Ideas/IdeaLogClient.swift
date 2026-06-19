import ComposableArchitecture
import Foundation

struct IdeaLogAppendRequest: Equatable, Sendable {
  let note: String
  let destination: IdeaLogDestination
  let date: Date
}

struct IdeaLogClient: Sendable {
  var append: @Sendable (IdeaLogAppendRequest) async throws -> URL
}

extension IdeaLogClient: DependencyKey {
  static let liveValue = IdeaLogClient { request in
    try IdeaLogFileWriter.append(request)
  }

  static let testValue = IdeaLogClient(
    append: unimplemented("IdeaLogClient.append")
  )
}

extension DependencyValues {
  var ideaLogClient: IdeaLogClient {
    get { self[IdeaLogClient.self] }
    set { self[IdeaLogClient.self] = newValue }
  }
}

private nonisolated enum IdeaLogFileWriter {
  static func append(_ request: IdeaLogAppendRequest) throws -> URL {
    let url = request.destination.logURL
    let fileManager = FileManager.default
    try fileManager.createDirectory(
      at: url.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )
    if !fileManager.fileExists(atPath: url.path(percentEncoded: false)) {
      let header = IdeaLogEntryFormatter.header(title: request.destination.logTitle)
      try Data(header.utf8).write(to: url, options: [.atomic])
    }

    let entry = IdeaLogEntryFormatter.entry(note: request.note, date: request.date)
    let handle = try FileHandle(forWritingTo: url)
    defer {
      try? handle.close()
    }
    try handle.seekToEnd()
    try handle.write(contentsOf: Data(entry.utf8))
    return url
  }
}
