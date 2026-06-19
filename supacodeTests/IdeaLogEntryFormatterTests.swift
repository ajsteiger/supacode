import Foundation
import Testing

@testable import supacode

struct IdeaLogEntryFormatterTests {
  @Test func formatsSingleLineEntryAsMarkdownListItem() {
    let date = Date(timeIntervalSince1970: 0)

    let entry = IdeaLogEntryFormatter.entry(note: "  Try a project idea queue  ", date: date)

    #expect(entry == "- 1970-01-01T00:00:00Z Try a project idea queue\n")
  }

  @Test func formatsMultilineEntryWithIndentedContinuations() {
    let date = Date(timeIntervalSince1970: 0)

    let entry = IdeaLogEntryFormatter.entry(note: "One\n\nTwo\r\nThree", date: date)

    #expect(entry == "- 1970-01-01T00:00:00Z One\n  Two\n  Three\n")
  }
}
