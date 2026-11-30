// DayThread rules. The model drafts; this code checks every source ID; a person decides what's true.
// web/src/rules.ts implements the same rules for the receiving page.
import Foundation

public enum SourceKind: String, Codable, Sendable { case note, photo }

/// A note or photo. IDs (N1…, P1…) are assigned by the app, never by the model.
public struct Source: Codable, Equatable, Identifiable, Sendable {
  public var id: String
  public var kind: SourceKind
  // note
  public var time: String?
  public var text: String?
  // photo
  public var boardText: String?
  public var dateVisible: String?
  public var route: String?
  public var imageJpegBase64: String?

  public static func note(_ id: String, time: String, text: String) -> Source {
    Source(id: id, kind: .note, time: time, text: text)
  }

  public static func photo(_ id: String, boardText: String, dateVisible: String?, route: String, imageJpegBase64: String?) -> Source {
    Source(id: id, kind: .photo, boardText: boardText, dateVisible: dateVisible, route: route, imageJpegBase64: imageJpegBase64)
  }
}

public struct Entry: Codable, Equatable, Hashable, Sendable {
  public var time: String
  public var text: String
  public var sources: [String]
  public init(time: String, text: String, sources: [String]) {
    self.time = time; self.text = text; self.sources = sources
  }
}

public struct Reported: Codable, Equatable, Hashable, Sendable {
  public var text: String
  public var source: String
  public init(text: String, source: String) { self.text = text; self.source = source }
}

public enum CauseReview: String, Codable, Sendable { case none, supports, doesNotSupport }

public struct Cause: Codable, Equatable, Sendable {
  public var claim: String?
  public var source: String?
  public var review: CauseReview
  public init(claim: String? = nil, source: String? = nil, review: CauseReview = .none) {
    self.claim = claim; self.source = source; self.review = review
  }
  public static let unknown = Cause()
}

public enum CauseState: String, Codable, Sendable { case unknown, not_verified, confirmed }

public struct ParseResult<T: Sendable>: Sendable {
  public var items: [T] = []
  public var unresolved: [String] = []
  public var dropped = 0
}

private func splitIds(_ raw: String) -> [String] {
  raw.trimmingCharacters(in: CharacterSet(charactersIn: "[]()<> "))
    .split(whereSeparator: { $0 == "," || $0.isWhitespace }).map { $0.uppercased() }.filter { !$0.isEmpty }
}

/// Words that mark a note as second-hand (someone said it). Only such a note can back a REPORTED line.
private let reportingWords = ["said", "says", "called", "reported", "told", "confirmed", "emailed", "texted", "according", "claims", "claimed"]

private func isReportingNote(_ s: Source?) -> Bool {
  guard let text = s?.text?.lowercased() else { return false }
  return reportingWords.contains { text.contains($0) }
}

private func cleanLine(_ line: Substring) -> String {
  var s = line.trimmingCharacters(in: .whitespaces)
  if let first = s.first, "-*•".contains(first) { s = String(s.dropFirst()).trimmingCharacters(in: .whitespaces) }
  // Small local models sometimes copy the format's placeholders: "<text|N1>" or "<text><N1>".
  s = s.replacingOccurrences(of: "><", with: "|").replacingOccurrences(of: "<", with: "").replacingOccurrences(of: ">", with: "")
  return s.trimmingCharacters(in: CharacterSet(charactersIn: "`*"))
}

private func isTime(_ s: String) -> Bool {
  s.range(of: #"^\d{1,2}:\d{2}$"#, options: .regularExpression) != nil
}

/// Draft lines: `ENTRY|HH:MM|text|N1` and `REPORTED|text|N4`. Cause lines are ignored: code owns the cause.
/// `notes`, when given, lets code refuse a REPORTED line whose note doesn't record anyone saying anything.
public func parseDraft(_ output: String, knownIds: Set<String>, notes: [Source] = []) -> (entries: ParseResult<Entry>, reported: ParseResult<Reported>) {
  var entries = ParseResult<Entry>()
  var reported = ParseResult<Reported>()
  for raw in output.split(separator: "\n") {
    let line = cleanLine(raw)
    if line.isEmpty { continue }
    var parts = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
    // Small local models also answer as "N1: 14:10 crew waiting for delivery|N1": read it as an ENTRY.
    if let m = line.range(of: #"^([A-Za-z]\d+)\s*:\s*(\d{1,2}:\d{2})\s+([^|]+)"#, options: .regularExpression) {
      let head = String(line[m])
      let id = String(head.prefix { $0 != ":" }).trimmingCharacters(in: .whitespaces)
      let rest = head.drop { $0 != ":" }.dropFirst().trimmingCharacters(in: .whitespaces)
      let time = String(rest.prefix { $0 != " " })
      let text = rest.drop { $0 != " " }.trimmingCharacters(in: .whitespaces)
      parts = ["ENTRY", time, text, id]
    }
    let tag = parts.first?.uppercased()
    if tag == "ENTRY", parts.count >= 4, isTime(parts[1]), !parts[2].isEmpty {
      let ids = splitIds(parts[3])
      let bad = ids.filter { !knownIds.contains($0) }
      if ids.isEmpty || !bad.isEmpty {
        entries.unresolved += bad; entries.dropped += 1; continue
      }
      var sources = ids
      if !notes.isEmpty {
        // An entry carries its note's time. If the cited note has another time, code relinks it to the one note
        // with that time, or drops the line: a valid ID on the wrong note is still a wrong source.
        let cited = notes.filter { ids.contains($0.id) }
        if cited.contains(where: { $0.time != nil && $0.time != parts[1] }) {
          let sameTime = notes.filter { $0.kind == .note && $0.time == parts[1] }
          guard sameTime.count == 1 else { entries.dropped += 1; continue }
          sources = [sameTime[0].id]
        }
      }
      let text = parts[2].prefix(1).uppercased() + parts[2].dropFirst()
      entries.items.append(Entry(time: parts[1], text: text, sources: sources))
    } else if tag == "REPORTED", parts.count >= 3, !parts[1].isEmpty {
      guard let id = splitIds(parts[2]).first, knownIds.contains(id) else {
        if let id = splitIds(parts[2]).first { reported.unresolved.append(id) }
        reported.dropped += 1; continue
      }
      if !notes.isEmpty, !isReportingNote(notes.first { $0.id == id }) {
        reported.dropped += 1; continue // the model invented a report: the note is an observation, not a quote
      }
      reported.items.append(Reported(text: parts[1], source: id))
    } else if tag == "ENTRY" {
      entries.dropped += 1
    } else if tag == "REPORTED" {
      reported.dropped += 1
    }
  }
  // Completeness: every observation note ends up in the log. A note no line covers is kept verbatim, still linked.
  if !notes.isEmpty {
    let covered = Set(entries.items.flatMap(\.sources))
    for n in notes where n.kind == .note && !covered.contains(n.id) && !isReportingNote(n) {
      guard let time = n.time, let text = n.text else { continue }
      entries.items.append(Entry(time: time, text: text.prefix(1).uppercased() + text.dropFirst(), sources: [n.id]))
    }
  }
  return (entries, reported)
}

public struct Answer: Codable, Equatable, Sendable {
  public struct Supported: Codable, Equatable, Hashable, Sendable { public var text: String; public var sources: [String] }
  public var supported: [Supported] = []
  public var unknown: [String] = []
}

/// Question lines: `SUPPORTED|text|N1,N2,P1` and `UNKNOWN|text`.
/// Text a small model may copy from the format instead of answering; never shown.
private let formatEchoes = ["a fact the sources show", "something no source shows", "what the sources support",
                            "what no source establishes", "concrete truck arrived", "why the pour started late"]

public func parseAnswer(_ output: String, knownIds: Set<String>) -> (answer: Answer, unresolved: [String], dropped: Int) {
  var answer = Answer()
  var unresolved: [String] = []
  var dropped = 0
  for raw in output.split(separator: "\n") {
    let line = cleanLine(raw)
    let parts = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
    let tag = parts.first?.uppercased()
    if parts.count >= 2, formatEchoes.contains(where: { parts[1].lowercased().contains($0) }) { dropped += 1; continue }
    if tag == "SUPPORTED", parts.count >= 3, !parts[1].isEmpty, !answer.supported.contains(where: { $0.text == parts[1] }) {
      let ids = splitIds(parts[2])
      let bad = ids.filter { !knownIds.contains($0) }
      if ids.isEmpty || !bad.isEmpty { unresolved += bad; dropped += 1; continue }
      answer.supported.append(.init(text: parts[1], sources: ids))
    } else if tag == "UNKNOWN", parts.count >= 2, !parts[1].isEmpty, !answer.unknown.contains(parts[1]) {
      answer.unknown.append(parts[1])
    }
  }
  return (answer, unresolved, dropped)
}

/// Photo lines: `TEXT|verbatim` and `DATE|none` (or what is visible).
public func parsePhoto(_ output: String) -> (boardText: String, dateVisible: String?)? {
  var boardText: String?
  var dateVisible: String?
  for raw in output.split(separator: "\n") {
    let line = cleanLine(raw)
    guard let bar = line.firstIndex(of: "|") else { continue }
    let tag = line[..<bar].trimmingCharacters(in: .whitespaces).uppercased()
    let value = line[line.index(after: bar)...].trimmingCharacters(in: .whitespaces)
      .trimmingCharacters(in: CharacterSet(charactersIn: "\"'“”"))
    if tag == "TEXT", !value.isEmpty { boardText = value }
    if tag == "DATE" {
      let none = value.isEmpty || value.range(of: #"^(none|no|n/a|not visible)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
      dateVisible = none ? nil : value
    }
  }
  guard let boardText else { return nil }
  return (boardText, dateVisible)
}

/// Code owns the cause. Only a person's "Supports" review on an attached source confirms it.
public func causeState(_ cause: Cause, reported: [Reported]) -> CauseState {
  if cause.claim != nil, cause.source != nil, cause.review == .supports { return .confirmed }
  if !reported.isEmpty || cause.claim != nil { return .not_verified }
  return .unknown
}

public func causeLabel(_ cause: Cause, reported: [Reported]) -> String {
  switch causeState(cause, reported: reported) {
  case .confirmed: return "Cause: \(cause.claim ?? "") (\(cause.source ?? ""), confirmed at review)"
  case .not_verified: return "Cause: not verified"
  case .unknown: return "Cause of the wait: Unknown — no source"
  }
}

/// Approve is blocked while a cause claim has no source attached, or its source has not been reviewed.
public func approveBlocker(_ cause: Cause) -> String? {
  if cause.claim != nil, cause.source == nil { return "Attach a source for review, or keep Unknown." }
  if cause.claim != nil, let s = cause.source, cause.review == .none { return "Open \(s) beside the cause and mark it." }
  return nil
}

/// A source marked "Doesn't support" sends the cause back to Unknown.
public func reviewCause(_ cause: Cause, _ review: CauseReview) -> Cause {
  if review == .doesNotSupport { return .unknown }
  var c = cause; c.review = review; return c
}

public struct Checks: Codable, Equatable, Sendable {
  public var notesLinked: Int
  public var notesTotal: Int
  public var photosLinked: Int
  public var photosTotal: Int
  public var unresolvedIds: Int
  public var droppedLines: Int
}

/// Measured at publish and stored with the revision: the proof the record's links resolve.
public func computeChecks(sources: [Source], entries: [Entry], reported: [Reported], cause: Cause,
                          unresolvedIds: Int, droppedLines: Int) -> Checks {
  let ids = Set(sources.map(\.id))
  var linked = Set<String>()
  entries.forEach { $0.sources.filter(ids.contains).forEach { linked.insert($0) } }
  reported.filter { ids.contains($0.source) }.forEach { linked.insert($0.source) }
  if let s = cause.source, ids.contains(s) { linked.insert(s) }
  let notes = sources.filter { $0.kind == .note }
  let photos = sources.filter { $0.kind == .photo }
  return Checks(notesLinked: notes.filter { linked.contains($0.id) }.count, notesTotal: notes.count,
                photosLinked: photos.count, photosTotal: photos.count,
                unresolvedIds: unresolvedIds, droppedLines: droppedLines)
}

public let fixedQuestion = "What supports the delivery entry, and what remains unknown?"

public func sourceListForPrompt(_ sources: [Source]) -> String {
  sources.map { s in
    switch s.kind {
    case .note: return "\(s.id) (note): \(s.time ?? "") \(s.text ?? "")"
    case .photo:
      let date = s.dateVisible.map { "Date visible: \($0)." } ?? "No date or time visible, so it cannot support timing."
      return "\(s.id) (photo of a board): reads \"\(s.boardText ?? "")\". \(date)"
    }
  }.joined(separator: "\n")
}

public let draftInstructions = """
You turn a construction superintendent's field notes into daily log entries.
Reply with lines only, no other text, in exactly this form:
ENTRY|time|what was observed|note ID
REPORTED|what someone said|note ID
Write one ENTRY per note that records something seen, using that note's time. Write a REPORTED line only for a note where someone said, called or reported something; otherwise never write REPORTED.
Never state a cause, a fault or a duration that no note states. Use only the note IDs given.

Format example only (these are not today's notes, never copy them):
X1: 09:05 concrete truck arrived at gate 2
X2: 09:40 inspector said rebar spacing is fine
ENTRY|09:05|Concrete truck arrived at gate 2|X1
REPORTED|Inspector said rebar spacing is fine|X2
"""

public func draftPrompt(notes: [Source]) -> String {
  "Notes:\n" + notes.filter { $0.kind == .note }.map { "\($0.id): \($0.time ?? "") \($0.text ?? "")" }.joined(separator: "\n")
}

public func questionPrompt(entries: [Entry], reported: [Reported], causeText: String, sources: [Source]) -> String {
  let entryLines = entries.map { "\($0.time) \($0.text) [\($0.sources.joined(separator: ","))]" }.joined(separator: "\n")
  let reportedLines = reported.map { "Reported: \($0.text) [\($0.source)]" }.joined(separator: "\n")
  return """
  You answer questions about a construction daily log using only the listed sources.
  Reply with lines only, no other text, in exactly this form:
  SUPPORTED|a fact the sources show|source IDs, comma separated
  UNKNOWN|something no source shows
  Use only the source IDs listed below. A report of what someone said is not a verified cause.
  Format example only (not today's record, never copy it):
  SUPPORTED|Concrete truck arrived at 09:05|X1
  UNKNOWN|Why the pour started late

  Sources:
  \(sourceListForPrompt(sources))

  Log entries:
  \(entryLines)
  \(reportedLines)
  \(causeText)

  Question: \(fixedQuestion)
  """
}

public let photoPrompt = """
This is a photo of a site board. Transcribe only the words written on it, exactly. Then say whether any date or time is visible.
Reply with two lines only:
TEXT|<the exact words on the board>
DATE|none   (or DATE|<the date or time exactly as written>)
Do not guess when it was written or why.
"""

/// The badge text comes from the response's model version, never from a setting.
public let appleSystemModelVersion = "apple-foundation-models-system-language-model"
public func isOnDevice(modelVersion: String) -> Bool { modelVersion == appleSystemModelVersion }
