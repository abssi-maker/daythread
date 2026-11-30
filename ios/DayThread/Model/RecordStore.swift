import Combine
import FirebaseAnalytics
import DayThreadCore
import SwiftUI
import UIKit

enum PhotoState: Equatable {
  case none, waiting, reading, read, failed(String)
}

struct PublishedRevision: Identifiable {
  var id: Int { number }
  let number: Int
  let checks: Checks
  let causeText: String
  let reported: [Reported]
  let routes: [RouteLog]
  let answeredRequest: Bool
}

/// The superintendent's working record. Lives on the phone; only approved revisions go to Firestore.
@MainActor
final class RecordStore: ObservableObject {
  // Sources (IDs assigned here, never by the model)
  @Published private(set) var notes: [Source] = []
  @Published private(set) var photo: Source?
  @Published private(set) var photoImage: UIImage?
  @Published private(set) var photoState: PhotoState = .none

  // Draft
  @Published private(set) var entries: [Entry] = []
  @Published private(set) var reported: [Reported] = []
  @Published private(set) var cause = Cause.unknown
  /// Sources opened beside the cause and marked "Doesn't support" (kept so the record shows they were checked).
  @Published private(set) var rejected: [String] = []
  @Published private(set) var draftResult: AIResult?
  @Published private(set) var photoResult: AIResult?
  @Published private(set) var answer: Answer?
  @Published private(set) var answerResult: AIResult?
  @Published private(set) var busy: String?
  /// The last AI result of any kind: drives the route bar.
  @Published private(set) var lastResult: AIResult?
  /// Why the last result took its route, in the user's terms.
  @Published private(set) var lastReason: String?
  @Published private(set) var lastLatency: Double?
  private var callStart = Date()
  @Published var error: String?

  // Review and publish
  @Published private(set) var approved = false
  @Published private(set) var revisions: [PublishedRevision] = []
  @Published private(set) var requests: [SourceRequest] = []
  @Published var recordId = Config.defaultRecordId { didSet { watch() } }
  @Published private(set) var online = true

  private let connectivity = Connectivity()
  private let ai = AIService()
  private let cloud = RecordCloud()
  private(set) var routes: [RouteLog] = []
  private var unresolvedCount = 0
  private var droppedCount = 0
  private var bag = Set<AnyCancellable>()

  init() {
    // A photo saved offline is read by itself once the phone reconnects (app in the foreground).
    connectivity.$online.removeDuplicates().sink { [weak self] online in
      guard let self else { return }
      self.online = online
      guard online, self.photoState == .waiting else { return }
      Task { await self.readPhoto() }
    }.store(in: &bag)
    watch()
  }

  var sources: [Source] { notes + (photo.map { [$0] } ?? []) }
  var knownIds: Set<String> { Set(sources.map(\.id)) }
  var causeText: String { causeLabel(cause, reported: reported) }
  var causeStatus: CauseState { causeState(cause, reported: reported) }
  var openRequest: SourceRequest? { requests.first { $0.status == "open" } }
  var blocker: String? { entries.isEmpty ? "Draft the log first." : approveBlocker(cause) }
  var webLink: String { "\(Config.webBaseURL)?r=\(recordId)" }

  func source(_ id: String) -> Source? { sources.first { $0.id == id } }

  // MARK: Notes

  /// "14:10 crew waiting for delivery at Bay B" → N1 at 14:10 with the rest kept word for word.
  func addNote(_ raw: String) {
    let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return }
    var time = Self.clock.string(from: Date())
    var body = text
    if let r = text.range(of: #"^\d{1,2}:\d{2}\s+"#, options: .regularExpression) {
      time = text[r].trimmingCharacters(in: .whitespaces)
      body = String(text[r.upperBound...])
    }
    notes.append(.note("N\(notes.count + 1)", time: time, text: body))
    approved = false
  }

  func loadDemo() {
    notes = [
      .note("N1", time: "14:10", text: "crew waiting for delivery at Bay B"),
      .note("N2", time: "14:35", text: "unloading began at Bay B"),
      .note("N3", time: "15:00", text: "crew resumed framing"),
    ]
    photo = nil; photoImage = nil; photoState = .none; photoResult = nil
    entries = []; reported = []; cause = .unknown; answer = nil; answerResult = nil; draftResult = nil
    approved = false; routes = []; unresolvedCount = 0; droppedCount = 0; revisions = []; lastResult = nil; lastReason = nil; rejected = []
  }

  // MARK: AI

  func draft() async {
    callStart = Date()
    await run(online ? "Drafting · Apple's model first…" : "Drafting on this iPhone…") {
      let ids = knownIds
      var result = try await ai.draft(notes: notes)
      var parsed = parseDraft(result.text, knownIds: ids, notes: notes)
      if !parsed.entries.unresolved.isEmpty || !parsed.reported.unresolved.isEmpty || parsed.entries.items.isEmpty {
        // Code checks every source ID: one re-ask, then anything unresolved stays dropped.
        result = try await ai.reask(notes: notes, validIds: ids.sorted())
        parsed = parseDraft(result.text, knownIds: ids, notes: notes)
      }
      unresolvedCount = parsed.entries.unresolved.count + parsed.reported.unresolved.count
      droppedCount = parsed.entries.dropped + parsed.reported.dropped
      entries = parsed.entries.items.sorted { $0.time < $1.time }
      reported = parsed.reported.items
      draftResult = result
      answer = nil; answerResult = nil; approved = false
      log("draft", result)
    }
  }

  func askFixedQuestion() async {
    callStart = Date()
    await run(online ? "Asking · Apple's model first…" : "Asking on this iPhone…") {
      let prompt = questionPrompt(entries: entries, reported: reported, causeText: causeText, sources: sources)
      let result = try await ai.ask(prompt)
      var parsed = parseAnswer(result.text, knownIds: knownIds).answer
      if causeStatus != .confirmed && parsed.unknown.isEmpty {
        // The record itself says the cause has no source: code states it even if the model didn't.
        parsed.unknown.append("Why the crew waited: no note records a cause")
      }
      answer = parsed
      answerResult = result
      log("question", result)
    }
  }

  // MARK: Photo

  func attachPhoto(_ image: UIImage) async {
    photoImage = image
    photo = nil; photoResult = nil
    photoState = .waiting
    if online { await readPhoto() }
  }

  func readPhoto() async {
    guard let image = photoImage else { return }
    photoState = .reading
    callStart = Date()
    do {
      let result = try await ai.readPhoto(image)
      guard let read = parsePhoto(result.text) else {
        photoState = .failed("The board text couldn't be read. Try again.")
        return
      }
      photo = .photo("P1", boardText: read.boardText, dateVisible: read.dateVisible, route: result.modelVersion,
                     imageJpegBase64: Self.jpegBase64(image))
      photoResult = result
      photoState = .read
      approved = false
      log("photo", result)
    } catch {
      photoState = online ? .failed(error.localizedDescription) : .waiting
    }
  }

  // MARK: Cause review

  func attachCauseSource(claim: String, source id: String) {
    cause = Cause(claim: claim, source: id, review: .none)
    approved = false
  }

  func review(_ r: CauseReview) {
    if r == .doesNotSupport, let id = cause.source, !rejected.contains(id) { rejected.append(id) }
    cause = reviewCause(cause, r)
    approved = false
  }

  // MARK: Approve and publish

  func approve() { if blocker == nil { approved = true } }

  func publish() async {
    guard approved else { return }
    await run("Publishing…") {
      let number = try await cloud.latestRevision(recordId: recordId) + 1
      let checks = computeChecks(sources: sources, entries: entries, reported: reported, cause: cause,
                                 unresolvedIds: unresolvedCount, droppedLines: droppedCount)
      let answering = requests.filter { $0.status == "open" }
      let revision: [String: Any] = [
        "number": number,
        "title": Config.recordTitle,
        "entries": firestoreValue(entries),
        "reported": firestoreValue(reported),
        "cause": firestoreValue(cause),
        "sources": firestoreValue(sources),
        "routes": firestoreValue(routes),
        "checks": firestoreValue(checks),
        "answersRequest": answering.first?.id ?? NSNull(),
      ]
      try await cloud.publish(recordId: recordId, number: number, revision: revision, answering: answering)
      revisions.append(PublishedRevision(number: number, checks: checks, causeText: causeText, reported: reported,
                                         routes: routes, answeredRequest: !answering.isEmpty))
      approved = false
    }
  }

  // MARK: Helpers

  private func watch() {
    cloud.watchRequests(recordId: recordId) { [weak self] reqs in self?.requests = reqs }
  }

  private func log(_ task: String, _ result: AIResult) {
    routes.append(RouteLog(task: task, device: "iPhone", model: result.modelVersion))
    lastResult = result
    lastLatency = Date().timeIntervalSince(callStart)
    // Analytics: the real local/cloud split, per task (queued offline, sent when back online).
    Analytics.logEvent("ai_route", parameters: [
      "task": task, "source": result.onDevice ? "on_device" : "in_cloud",
      "model": result.modelVersion, "ms": Int((lastLatency ?? 0) * 1000), "platform": "ios",
    ])
    lastReason = Self.reason(task: task, result: result, online: online)
  }

  private func run(_ label: String, _ work: () async throws -> Void) async {
    busy = label
    defer { busy = nil }
    do { try await work() } catch { self.error = error.localizedDescription }
  }

  /// The route's reason, decided from the task, the response's model and the phone's state.
  static func reason(task: String, result: AIResult, online: Bool) -> String {
    if task == "photo" {
      return result.onDevice ? "Photo read on this iPhone" : "Photos need Gemini · Apple's on-device model reads text only"
    }
    if result.onDevice {
      return online ? "This AI request stayed on the iPhone · Apple's model" : "No signal · Apple's model drafted it on this iPhone"
    }
    let availability = AIService.availability()
    return availability.ready ? "Apple's model couldn't take this one → cloud fallback" : "\(availability.reason) → cloud fallback"
  }

  private static let clock: DateFormatter = {
    let f = DateFormatter(); f.dateFormat = "HH:mm"; return f
  }()

  /// Downscaled so the revision stays under Firestore's 1 MiB document limit.
  private static func jpegBase64(_ image: UIImage) -> String? {
    let maxSide: CGFloat = 900
    let scale = min(1, maxSide / max(image.size.width, image.size.height))
    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    let small = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    return small.jpegData(compressionQuality: 0.6)?.base64EncodedString()
  }
}
