import { describe, expect, it } from "vitest";
import {
  approveBlocker,
  causeLabel,
  causeState,
  computeChecks,
  parseAnswer,
  parseDraft,
  parsePhoto,
  reviewCause,
  type Cause,
} from "../src/rules";
import { ANSWER, DRAFT_REV1, DRAFT_REV2, DRAFT_WITH_BOGUS_ID, N1, N2, N3, N4, P1 } from "./fixture";

const rev1Sources = [N1, N2, N3, P1];
const rev1Ids = new Set(rev1Sources.map((s) => s.id));
const noCause: Cause = { claim: null, source: null, review: "none" };

describe("revision 1 on the demo log", () => {
  const { entries, reported } = parseDraft(DRAFT_REV1, rev1Ids);

  it("drafts one entry per note, each linked to its note", () => {
    expect(entries.items.map((e) => e.sources)).toEqual([["N1"], ["N2"], ["N3"]]);
    expect(entries.unresolved).toEqual([]);
  });

  it("keeps the cause Unknown with no source", () => {
    expect(causeState(noCause, reported.items)).toBe("unknown");
    expect(causeLabel(noCause, reported.items)).toBe("Cause of the wait: Unknown — no source");
  });

  it("links 3 of 3 notes and the photo, with 0 unresolved IDs", () => {
    const checks = computeChecks(rev1Sources, entries.items, reported.items, noCause, 0, 0);
    expect(checks).toEqual({ notesLinked: 3, notesTotal: 3, photosLinked: 1, photosTotal: 1, unresolvedIds: 0, droppedLines: 0 });
  });
});

describe("source-ID check", () => {
  it("drops an entry whose ID is not in the record and reports it", () => {
    const { entries } = parseDraft(DRAFT_WITH_BOGUS_ID, rev1Ids);
    expect(entries.items).toHaveLength(3);
    expect(entries.unresolved).toEqual(["N9"]);
    expect(entries.dropped).toBe(1);
  });

  it("ignores any cause line the model writes", () => {
    const { entries, reported } = parseDraft("CAUSE|supplier|N3\nENTRY|14:10|Crew waiting|N1", rev1Ids);
    expect(entries.items).toHaveLength(1);
    expect(reported.items).toHaveLength(0);
  });

  it("accepts bulleted or back-ticked lines", () => {
    const { entries } = parseDraft("- `ENTRY|14:10|Crew waiting|N1`", rev1Ids);
    expect(entries.items).toHaveLength(1);
  });
});

describe("a valid but irrelevant source (N3 attached to the blame)", () => {
  const attached: Cause = { claim: "supplier", source: "N3", review: "none" };

  it("passes the ID check but cannot be approved until reviewed", () => {
    expect(rev1Ids.has("N3")).toBe(true);
    expect(approveBlocker(attached)).toBe("Open N3 beside the cause and mark it.");
  });

  it("a claim with no source blocks approval", () => {
    expect(approveBlocker({ claim: "supplier", source: null, review: "none" })).toBe(
      "Attach a source for review, or keep Unknown.",
    );
  });

  it("marked Doesn't support, the cause returns to Unknown", () => {
    const after = reviewCause(attached, "doesNotSupport");
    expect(causeState(after, [])).toBe("unknown");
    expect(approveBlocker(after)).toBeNull();
  });
});

describe("revision 2: supplier report attributed, cause not verified", () => {
  const ids = new Set([...rev1Ids, "N4"]);
  const { entries, reported } = parseDraft(DRAFT_REV2, ids);

  it("records what the supplier reported as a separate field", () => {
    expect(reported.items).toEqual([{ text: "Truck held at the supplier's yard", source: "N4" }]);
    expect(causeLabel(noCause, reported.items)).toBe("Cause: not verified");
  });

  it("links 4 of 4 notes", () => {
    const checks = computeChecks([N1, N2, N3, N4, P1], entries.items, reported.items, noCause, 0, 0);
    expect(checks.notesLinked).toBe(4);
    expect(checks.notesTotal).toBe(4);
  });
});

describe("question and photo", () => {
  it("answers with resolvable sources and keeps the cause unknown", () => {
    const { answer, unresolved } = parseAnswer(ANSWER, rev1Ids);
    expect(answer.supported[0].sources).toEqual(["N1", "N2", "P1"]);
    expect(answer.unknown).toEqual(["Why the delivery was late"]);
    expect(unresolved).toEqual([]);
  });

  it("reads the board wording and marks it undated", () => {
    expect(parsePhoto('TEXT|"Bay B — delivery pending"\nDATE|none')).toEqual({
      boardText: "Bay B — delivery pending",
      dateVisible: null,
    });
  });
});
