import type { Entry, NoteSource, PhotoSource } from "./rules";

// Fixture for the browser test seed (?r=test-…&seed=1): the Bay B notes and board photo.
export const N1: NoteSource = { id: "N1", kind: "note", time: "14:10", text: "crew waiting for delivery at Bay B" };
export const N2: NoteSource = { id: "N2", kind: "note", time: "14:35", text: "unloading began at Bay B" };
export const N3: NoteSource = { id: "N3", kind: "note", time: "15:00", text: "crew resumed framing" };
export const N4: NoteSource = { id: "N4", kind: "note", time: "13:50", text: "supplier called: truck held at their yard" };
export const P1: PhotoSource = {
  id: "P1",
  kind: "photo",
  boardText: "Bay B — delivery pending",
  dateVisible: null,
  route: "test seed (not read by a model)",
};

export const REV1_ENTRIES: Entry[] = [
  { time: "14:10", text: "Crew waiting for delivery", sources: ["N1"] },
  { time: "14:35", text: "Unloading began", sources: ["N2"] },
  { time: "15:00", text: "Framing resumed", sources: ["N3"] },
];
