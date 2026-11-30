// DayThread rules. The model drafts; this code checks every source ID; a person decides what's true.
// ios/DayThreadCore/Sources/DayThreadCore/Rules.swift implements the same rules for the iPhone.

export type SourceKind = "note" | "photo";

export interface NoteSource {
  id: string; // N1, N2 … assigned by the app, never by the model
  kind: "note";
  time: string; // HH:MM as typed
  text: string; // original wording, never edited
}

export interface PhotoSource {
  id: string; // P1 …
  kind: "photo";
  boardText: string; // verbatim wording read from the board
  dateVisible: string | null; // null = undated
  route: string; // model id that read it
  imageJpegBase64?: string;
}

export type Source = NoteSource | PhotoSource;

export interface Entry {
  time: string;
  text: string;
  sources: string[];
}

export interface Reported {
  text: string;
  source: string;
}

export type CauseReview = "none" | "supports" | "doesNotSupport";

export interface Cause {
  claim: string | null; // e.g. "supplier"
  source: string | null; // attached source ID
  review: CauseReview;
}

export type CauseState = "unknown" | "not_verified" | "confirmed";

export interface ParseResult<T> {
  items: T[];
  unresolved: string[]; // IDs the model returned that are not in the record
  dropped: number; // lines that could not be parsed or referenced unknown IDs
}

const TIME = /^\d{1,2}:\d{2}$/;

function splitIds(raw: string): string[] {
  return raw
    .split(/[,\s]+/)
    .map((s) => s.trim().toUpperCase())
    .filter(Boolean);
}

function cleanLine(line: string): string {
  return line.trim().replace(/^[-*•]\s*/, "").replace(/^`+|`+$/g, "");
}

/** Draft lines: `ENTRY|HH:MM|text|N1` and `REPORTED|text|N4`. Cause lines are ignored: code owns the cause. */
export function parseDraft(
  output: string,
  knownIds: Set<string>,
): { entries: ParseResult<Entry>; reported: ParseResult<Reported> } {
  const entries: ParseResult<Entry> = { items: [], unresolved: [], dropped: 0 };
  const reported: ParseResult<Reported> = { items: [], unresolved: [], dropped: 0 };
  for (const raw of output.split("\n")) {
    const line = cleanLine(raw);
    if (!line) continue;
    const parts = line.split("|").map((p) => p.trim());
    const tag = parts[0]?.toUpperCase();
    if (tag === "ENTRY" && parts.length >= 4 && TIME.test(parts[1]) && parts[2]) {
      const ids = splitIds(parts[3]);
      const bad = ids.filter((id) => !knownIds.has(id));
      if (ids.length === 0 || bad.length > 0) {
        entries.unresolved.push(...bad);
        entries.dropped++;
        continue;
      }
      entries.items.push({ time: parts[1], text: parts[2], sources: ids });
    } else if (tag === "REPORTED" && parts.length >= 3 && parts[1]) {
      const id = splitIds(parts[2])[0];
      if (!id || !knownIds.has(id)) {
        if (id) reported.unresolved.push(id);
        reported.dropped++;
        continue;
      }
      reported.items.push({ text: parts[1], source: id });
    } else if (tag === "ENTRY" || tag === "REPORTED") {
      (tag === "ENTRY" ? entries : reported).dropped++;
    }
  }
  return { entries, reported };
}

export interface Answer {
  supported: { text: string; sources: string[] }[];
  unknown: string[];
}

/** Question lines: `SUPPORTED|text|N1,N2,P1` and `UNKNOWN|text`. */
/** Text a small model may copy from the format instead of answering; never shown. */
const FORMAT_ECHOES = ["a fact the sources show", "something no source shows", "what the sources support", "what no source establishes", "concrete truck arrived", "why the pour started late"];

export function parseAnswer(output: string, knownIds: Set<string>): ParseResult<Answer> & { answer: Answer } {
  const answer: Answer = { supported: [], unknown: [] };
  const unresolved: string[] = [];
  let dropped = 0;
  for (const raw of output.split("\n")) {
    const line = cleanLine(raw);
    if (!line) continue;
    const parts = line.replace(/></g, "|").replace(/[<>]/g, "").split("|").map((p) => p.trim());
    const tag = parts[0]?.toUpperCase();
    if (parts[1] && FORMAT_ECHOES.some((e) => parts[1].toLowerCase().includes(e))) {
      dropped++;
      continue;
    }
    if (tag === "SUPPORTED" && parts.length >= 3 && parts[1] && !answer.supported.some((x) => x.text === parts[1])) {
      const ids = splitIds(parts[2]);
      const bad = ids.filter((id) => !knownIds.has(id));
      if (ids.length === 0 || bad.length > 0) {
        unresolved.push(...bad);
        dropped++;
        continue;
      }
      answer.supported.push({ text: parts[1], sources: ids });
    } else if (tag === "UNKNOWN" && parts[1] && !answer.unknown.includes(parts[1])) {
      answer.unknown.push(parts[1]);
    }
  }
  return { items: [answer], answer, unresolved, dropped };
}

/** Photo lines: `TEXT|verbatim` and `DATE|none` (or what is visible). */
export function parsePhoto(output: string): { boardText: string; dateVisible: string | null } | null {
  let boardText: string | null = null;
  let dateVisible: string | null = null;
  for (const raw of output.split("\n")) {
    const line = cleanLine(raw);
    const idx = line.indexOf("|");
    if (idx < 0) continue;
    const tag = line.slice(0, idx).trim().toUpperCase();
    const value = line.slice(idx + 1).trim().replace(/^["'“]|["'”]$/g, "");
    if (tag === "TEXT" && value) boardText = value;
    if (tag === "DATE") dateVisible = /^(none|no|n\/a|not visible)\b/i.test(value) || !value ? null : value;
  }
  return boardText ? { boardText, dateVisible } : null;
}

/** Code owns the cause. Only a person's "Supports" review on an attached source confirms it. */
export function causeState(cause: Cause, reported: Reported[]): CauseState {
  if (cause.claim && cause.source && cause.review === "supports") return "confirmed";
  if (reported.length > 0 || cause.claim) return "not_verified";
  return "unknown";
}

export function causeLabel(cause: Cause, reported: Reported[]): string {
  switch (causeState(cause, reported)) {
    case "confirmed":
      return `Cause: ${cause.claim} (${cause.source}, confirmed at review)`;
    case "not_verified":
      return "Cause: not verified";
    default:
      return "Cause of the wait: Unknown — no source";
  }
}

/** Approve is blocked while a cause claim has no source attached, or its source has not been reviewed. */
export function approveBlocker(cause: Cause): string | null {
  if (cause.claim && !cause.source) return "Attach a source for review, or keep Unknown.";
  if (cause.claim && cause.source && cause.review === "none") return `Open ${cause.source} beside the cause and mark it.`;
  return null;
}

/** A source marked "Doesn't support" sends the cause back to Unknown. */
export function reviewCause(cause: Cause, review: CauseReview): Cause {
  if (review === "doesNotSupport") return { claim: null, source: null, review: "none" };
  return { ...cause, review };
}

export interface Checks {
  notesLinked: number;
  notesTotal: number;
  photosLinked: number;
  photosTotal: number;
  unresolvedIds: number;
  droppedLines: number;
}

/** Measured at publish and stored with the revision: the proof the record's links resolve. */
export function computeChecks(
  sources: Source[],
  entries: Entry[],
  reported: Reported[],
  cause: Cause,
  unresolvedIds: number,
  droppedLines: number,
): Checks {
  const ids = new Set(sources.map((s) => s.id));
  const linked = new Set<string>();
  for (const e of entries) e.sources.forEach((s) => ids.has(s) && linked.add(s));
  for (const r of reported) ids.has(r.source) && linked.add(r.source);
  if (cause.source && ids.has(cause.source)) linked.add(cause.source);
  const notes = sources.filter((s) => s.kind === "note");
  const photos = sources.filter((s) => s.kind === "photo");
  return {
    notesLinked: notes.filter((n) => linked.has(n.id)).length,
    notesTotal: notes.length,
    // A photo is linked when it is attached to the record and opens from it; undated photos are never used for timing.
    photosLinked: photos.length,
    photosTotal: photos.length,
    unresolvedIds,
    droppedLines,
  };
}

export const FIXED_QUESTION = "What supports the delivery entry, and what remains unknown?";

export function sourceListForPrompt(sources: Source[]): string {
  return sources
    .map((s) =>
      s.kind === "note"
        ? `${s.id} (note): ${s.time} ${s.text}`
        : `${s.id} (photo of a board): reads "${s.boardText}". ${s.dateVisible ? `Date visible: ${s.dateVisible}.` : "No date or time visible, so it cannot support timing."}`,
    )
    .join("\n");
}

export function questionPrompt(
  entries: Entry[],
  reported: Reported[],
  causeText: string,
  sources: Source[],
  question: string = FIXED_QUESTION,
): string {
  const entryLines = entries.map((e) => `${e.time} ${e.text} [${e.sources.join(",")}]`).join("\n");
  const reportedLines = reported.map((r) => `Reported: ${r.text} [${r.source}]`).join("\n");
  return [
    "You answer questions about a construction daily log using only the listed sources.",
    "Reply with lines only, no other text, in exactly this form:",
    "SUPPORTED|a fact the sources show|source IDs, comma separated",
    "UNKNOWN|something no source shows",
    "Use only the source IDs listed below. A report of what someone said is not a verified cause.",
    "Format example only (not today's record, never copy it):",
    "SUPPORTED|Concrete truck arrived at 09:05|X1",
    "UNKNOWN|Why the pour started late",
    "",
    "Sources:",
    sourceListForPrompt(sources),
    "",
    "Log entries:",
    entryLines,
    reportedLines,
    causeText,
    "",
    `Question: ${question}`,
  ]
    .filter((l) => l !== undefined)
    .join("\n");
}

/** The owner update: polished prose for someone outside the site, written only from the approved revision. */
export function ownerUpdatePrompt(entries: Entry[], reported: Reported[], causeText: string, sources: Source[]): string {
  const entryLines = entries.map((e) => `${e.time} ${e.text} [${e.sources.join(",")}]`).join("\n");
  const reportedLines = reported.map((r) => `Reported (not verified): ${r.text} [${r.source}]`).join("\n");
  return [
    "Write a short update (3 to 4 sentences) to the building owner from this approved construction daily log.",
    "Notes (N…) are what the superintendent saw on site: state them as plain facts. A photo is what the board says, not when.",
    "Only lines marked 'Reported' are second-hand: attribute them and say they are not verified. Keep anything unknown as unknown.",
    "Put the source ID in square brackets after each fact, like [N2]. No greeting, no sign-off.",
    "",
    "Sources:",
    sourceListForPrompt(sources),
    "",
    "Approved log:",
    entryLines,
    reportedLines,
    causeText,
  ].join("\n");
}
