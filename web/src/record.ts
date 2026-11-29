import {
  addDoc,
  collection,
  doc,
  getDoc,
  onSnapshot,
  orderBy,
  query,
  serverTimestamp,
  type Timestamp,
} from "firebase/firestore";
import { db, signedIn } from "./firebase";
import type { Cause, Checks, Entry, Reported, Source } from "./rules";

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

export async function askForSource(recordId: string, line: string, ask: string) {
  await signedIn;
  return addDoc(collection(db, "records", recordId, "requests"), {
    line,
    ask,
    status: "open",
    createdAt: serverTimestamp(),
  });
}
