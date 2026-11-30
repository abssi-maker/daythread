import XCTest
@testable import DayThreadCore

// Demo data: fictional job and people. Model outputs below are recorded shapes, not live results.
private let n1 = Source.note("N1", time: "14:10", text: "crew waiting for delivery at Bay B")
private let n2 = Source.note("N2", time: "14:35", text: "unloading began at Bay B")
private let n3 = Source.note("N3", time: "15:00", text: "crew resumed framing")
private let n4 = Source.note("N4", time: "13:50", text: "supplier called: truck held at their yard")
private let p1 = Source.photo("P1", boardText: "Bay B — delivery pending", dateVisible: nil, route: "fixture", imageJpegBase64: nil)
private let rev1 = [n1, n2, n3, p1]
private let rev1Ids = Set(rev1.map(\.id))
private let draft1 = "ENTRY|14:10|Crew waiting for delivery|N1\nENTRY|14:35|Unloading began|N2\nENTRY|15:00|Framing resumed|N3"

final class RulesTests: XCTestCase {
  func testRevision1LinksEveryNoteAndKeepsCauseUnknown() {
    let (entries, reported) = parseDraft(draft1, knownIds: rev1Ids)
    XCTAssertEqual(entries.items.map(\.sources), [["N1"], ["N2"], ["N3"]])
    XCTAssertEqual(causeLabel(.unknown, reported: reported.items), "Cause of the wait: Unknown — no source")
    let checks = computeChecks(sources: rev1, entries: entries.items, reported: reported.items, cause: .unknown,
                               unresolvedIds: 0, droppedLines: 0)
    XCTAssertEqual(checks.notesLinked, 3)
    XCTAssertEqual(checks.notesTotal, 3)
    XCTAssertEqual(checks.photosLinked, 1)
  }

  func testUnknownIdIsDropped() {
    let (entries, _) = parseDraft(draft1 + "\nENTRY|14:50|Supplier delay confirmed|N9", knownIds: rev1Ids)
    XCTAssertEqual(entries.items.count, 3)
    XCTAssertEqual(entries.unresolved, ["N9"])
  }

  func testModelCauseLinesAreIgnored() {
    let (entries, reported) = parseDraft("CAUSE|supplier|N3\nENTRY|14:10|Crew waiting|N1", knownIds: rev1Ids)
    XCTAssertEqual(entries.items.count, 1)
    XCTAssertTrue(reported.items.isEmpty)
  }

  func testValidButIrrelevantSourceNeedsReviewThenReturnsUnknown() {
    let attached = Cause(claim: "supplier", source: "N3")
    XCTAssertEqual(approveBlocker(attached), "Open N3 beside the cause and mark it.")
    XCTAssertEqual(approveBlocker(Cause(claim: "supplier")), "Attach a source for review, or keep Unknown.")
    let after = reviewCause(attached, .doesNotSupport)
    XCTAssertEqual(causeState(after, reported: []), .unknown)
    XCTAssertNil(approveBlocker(after))
  }

  func testRevision2SupplierReportIsNotVerified() {
    let ids = rev1Ids.union(["N4"])
    let (entries, reported) = parseDraft(draft1 + "\nREPORTED|Truck held at the supplier's yard|N4", knownIds: ids)
    XCTAssertEqual(reported.items, [Reported(text: "Truck held at the supplier's yard", source: "N4")])
    XCTAssertEqual(causeLabel(.unknown, reported: reported.items), "Cause: not verified")
    let checks = computeChecks(sources: [n1, n2, n3, n4, p1], entries: entries.items, reported: reported.items,
                               cause: .unknown, unresolvedIds: 0, droppedLines: 0)
    XCTAssertEqual(checks.notesLinked, 4)
  }

  func testAnswerAndPhotoParsing() {
    let out = "SUPPORTED|Delivery timing|N1,N2,P1\nUNKNOWN|Why the delivery was late"
    let parsed = parseAnswer(out, knownIds: rev1Ids)
    XCTAssertEqual(parsed.answer.supported.first?.sources, ["N1", "N2", "P1"])
    XCTAssertEqual(parsed.answer.unknown, ["Why the delivery was late"])
    let photo = parsePhoto("TEXT|\"Bay B — delivery pending\"\nDATE|none")
    XCTAssertEqual(photo?.boardText, "Bay B — delivery pending")
    XCTAssertNil(photo?.dateVisible)
  }

  func testRouteBadgeReadsModelVersion() {
    XCTAssertTrue(isOnDevice(modelVersion: "apple-foundation-models-system-language-model"))
    XCTAssertFalse(isOnDevice(modelVersion: "gemini-3.1-flash-lite"))
  }

  func testPlaceholderFormatAndInventedReport() {
    let notes: [Source] = [.note("N1", time: "14:10", text: "crew waiting for delivery at Bay B"),
                           .note("N4", time: "13:50", text: "supplier called: truck held at their yard")]
    let out = """
    ENTRY|14:10|<crew waiting for delivery at Bay B|N1>
    REPORTED|<delivery arrived at Bay B><N1>
    REPORTED|Supplier said the truck was held at their yard|N4
    """
    let r = parseDraft(out, knownIds: ["N1", "N4"], notes: notes)
    XCTAssertEqual(r.entries.items.map(\.text), ["Crew waiting for delivery at Bay B"])
    XCTAssertEqual(r.reported.items.map(\.source), ["N4"])
    XCTAssertEqual(r.reported.dropped, 1)
  }

  func testEntryOnTheWrongNoteIsRelinkedByTime() {
    let notes: [Source] = [.note("N2", time: "14:35", text: "unloading began at Bay B"),
                           .note("N3", time: "15:00", text: "crew resumed framing")]
    let r = parseDraft("ENTRY|15:00|Crew resumed framing|N2", knownIds: ["N2", "N3"], notes: notes)
    XCTAssertEqual(r.entries.items.first?.sources, ["N3"])
  }

  func testColonFormatAndCompleteness() {
    let notes: [Source] = [.note("N1", time: "14:10", text: "crew waiting for delivery at Bay B"),
                           .note("N2", time: "14:35", text: "unloading began at Bay B"),
                           .note("N3", time: "15:00", text: "crew resumed framing")]
    let r = parseDraft("N1: 14:10 crew waiting for delivery at Bay B|N1\nREPORTED|N2|N1", knownIds: ["N1", "N2", "N3"], notes: notes)
    XCTAssertEqual(r.entries.items.map(\.sources), [["N1"], ["N2"], ["N3"]])
    XCTAssertTrue(r.reported.items.isEmpty)
  }
}
