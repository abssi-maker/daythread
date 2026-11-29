import type { NoteSource, PhotoSource } from "../src/rules";

// Demo data: fictional job and people, staged photo.
export const N1: NoteSource = { id: "N1", kind: "note", time: "14:10", text: "crew waiting for delivery at Bay B" };
export const N2: NoteSource = { id: "N2", kind: "note", time: "14:35", text: "unloading began at Bay B" };
export const N3: NoteSource = { id: "N3", kind: "note", time: "15:00", text: "crew resumed framing" };
export const N4: NoteSource = { id: "N4", kind: "note", time: "13:50", text: "supplier called: truck held at their yard" };
export const P1: PhotoSource = {
  id: "P1",
  kind: "photo",
  boardText: "Bay B — delivery pending",
  dateVisible: null,
  route: "fixture",
};

// Recorded shapes of model output used to test the parser and checks (not live model results).
export const DRAFT_REV1 = `ENTRY|14:10|Crew waiting for delivery|N1
ENTRY|14:35|Unloading began|N2
ENTRY|15:00|Framing resumed|N3`;

export const DRAFT_WITH_BOGUS_ID = `${DRAFT_REV1}
ENTRY|14:50|Supplier delay confirmed|N9`;

export const DRAFT_REV2 = `${DRAFT_REV1}
REPORTED|Truck held at the supplier's yard|N4`;

export const ANSWER = `SUPPORTED|Delivery timing: crew waited from 14:10 and unloading began at 14:35|N1,N2,P1
UNKNOWN|Why the delivery was late`;
