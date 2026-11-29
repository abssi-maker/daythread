import type { PhotoSource } from "../src/rules";
import { N1, N2, N3, N4, P1 as SEED_P1 } from "../src/demo";

export { N1, N2, N3, N4 };
export const P1: PhotoSource = { ...SEED_P1, route: "fixture" };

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
