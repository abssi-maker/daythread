import {
  addDoc,
  collection,
  doc,
  getDoc,
  onSnapshot,
  orderBy,
  query,
  serverTimestamp,
  setDoc,
  type Timestamp,
} from "firebase/firestore";
import { N1, N2, N3, P1, REV1_ENTRIES } from "./demo";
import { db, signedIn } from "./firebase";
import { computeChecks, type Cause, type Checks, type Entry, type Reported, type Source } from "./rules";

// Firestore shape written by the iOS app at publish (approved revisions only).
export interface RouteLog {
  task: "draft" | "question" | "photo";
  device: string;
  model: string; // response.rawResponse.modelVersion on iOS
}

export interface Revision {
  number: number;
  title: string;
  entries: Entry[];
  reported: Reported[];
  cause: Cause;
  sources: Source[];
  routes: RouteLog[];
  checks: Checks;
  answersRequest?: string | null;
  publishedAt?: Timestamp;
  seeded?: boolean; // test revision written by the browser, not published by the iPhone
}

export interface SourceRequest {
  id: string;
  line: string;
  ask: string;
  status: "open" | "answered";
  answeredInRevision?: number;
}

export function watchRecord(recordId: string, onRevision: (rev: Revision) => void, onError: (e: Error) => void) {
  return onSnapshot(
    doc(db, "records", recordId),
    async (snap) => {
      const latest = snap.data()?.latestRevision as number | undefined;
      if (!latest) return onError(new Error("No published revision yet."));
      const rev = await getDoc(doc(db, "records", recordId, "revisions", String(latest)));
      if (rev.exists()) onRevision(rev.data() as Revision);
    },
    onError,
  );
}

export function watchRequests(recordId: string, onRequests: (reqs: SourceRequest[]) => void) {
  return onSnapshot(query(collection(db, "records", recordId, "requests"), orderBy("createdAt")), (snap) =>
    onRequests(snap.docs.map((d) => ({ id: d.id, ...(d.data() as Omit<SourceRequest, "id">) }))),
  );
}

/** Testing without an iPhone: writes revision 1 of the demo log to a `test-…` record, labelled as seeded. */
export async function seedTestRecord(recordId: string) {
  if (!recordId.startsWith("test-")) throw new Error("Seeding only works on a record ID starting with test-.");
  await signedIn;
  const record = doc(db, "records", recordId);
  const existing = await getDoc(record);
  if (existing.data()?.latestRevision) return;
  const sources = [N1, N2, N3, P1];
  const cause: Cause = { claim: null, source: null, review: "none" };
  const revision: Revision = {
    number: 1,
    title: "Bay B — Tuesday (test seed)",
    entries: REV1_ENTRIES,
    reported: [],
    cause,
    sources,
    routes: [],
    checks: computeChecks(sources, REV1_ENTRIES, [], cause, 0, 0),
    answersRequest: null,
    seeded: true,
  };
  await setDoc(doc(db, "records", recordId, "revisions", "1"), { ...revision, publishedAt: serverTimestamp() });
  await setDoc(record, { title: revision.title, demo: true, latestRevision: 1, updatedAt: serverTimestamp() });
}

export async function askForSource(recordId: string, line: string, ask: string) {
  await signedIn;
  return addDoc(collection(db, "records", recordId, "requests"), {
    line,
    ask,
    status: "open",
    createdAt: serverTimestamp(),
  });
}
