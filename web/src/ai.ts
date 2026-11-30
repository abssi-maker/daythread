import { getAI, getGenerativeModel, GoogleAIBackend, InferenceMode, type InferenceSource } from "firebase/ai";
import { cloudModelName, logRoute } from "./config";
import { firebaseApp } from "./firebase";
import { ownerUpdatePrompt, parseAnswer, questionPrompt, type Answer, type Entry, type Reported, type Source } from "./rules";

const ai = getAI(firebaseApp, { backend: new GoogleAIBackend() });
// Questions about the open record: this browser's model first (Chrome's Gemini Nano), Gemini when there is none.
// Same code on every device; on a phone without a local model it returns inferenceSource "in_cloud".
// The owner update: polished writing for someone outside the site goes to Gemini on purpose.
// The cloud model's name comes from Remote Config.
let models: Promise<{ localFirst: ReturnType<typeof getGenerativeModel>; cloudOnly: ReturnType<typeof getGenerativeModel> }> | null = null;
function getModels() {
  models ??= cloudModelName().then((model) => ({
    localFirst: getGenerativeModel(ai, { mode: InferenceMode.PREFER_ON_DEVICE, inCloudParams: { model } }),
    cloudOnly: getGenerativeModel(ai, { mode: InferenceMode.ONLY_IN_CLOUD, inCloudParams: { model } }),
  }));
  return models;
}

let deviceInit: Promise<void> | null = null;

/** Where a result ran (read from the response) and why that route was the right one. */
export interface Route {
  source: InferenceSource | "unknown";
  reason: string;
  ms: number;
}

export interface AskResult {
  question: string;
  answer: Answer;
  route: Route;
  inferenceSource: InferenceSource | "unknown"; // read from the response, never from the mode setting
  unresolved: string[];
  retried: boolean;
}

export interface UpdateResult {
  text: string;
  route: Route;
}

function askReason(source: string, localAvailable: boolean): string {
  if (source === "on_device") return "Ran in this browser · this question stayed on this device";
  if (!localAvailable) return "Sent to Gemini · no local model on this device";
  return "Sent to Gemini · the local model couldn't take this one";
}

export async function askQuestion(
  question: string,
  entries: Entry[],
  reported: Reported[],
  causeText: string,
  sources: Source[],
  localAvailable: boolean,
): Promise<AskResult> {
  // Must follow a user gesture; falls back to the cloud when no local model exists.
  const { localFirst } = await getModels();
  deviceInit ??= localFirst.initializeDeviceModel().catch(() => undefined);
  await deviceInit;

  const t0 = performance.now();
  const ids = new Set(sources.map((s) => s.id));
  const prompt = questionPrompt(entries, reported, causeText, sources, question);
  let result = await localFirst.generateContent(prompt);
  let parsed = parseAnswer(result.response.text(), ids);
  let retried = false;
  if (parsed.unresolved.length > 0) {
    // Code checks every source ID: one re-ask, then unresolved lines stay dropped.
    retried = true;
    result = await localFirst.generateContent(`${prompt}\n\nOnly these IDs exist: ${[...ids].join(", ")}.`);
    parsed = parseAnswer(result.response.text(), ids);
  }
  const source = result.response.inferenceSource ?? "unknown";
  logRoute("question", source, performance.now() - t0);
  if (!/confirmed/.test(causeText) && parsed.answer.unknown.length === 0) {
    // The record itself says the cause has no source: code states it even if the model didn't.
    parsed.answer.unknown.push("Why the crew waited: no note records a cause");
  }
  return {
    question,
    answer: parsed.answer,
    route: { source, reason: askReason(source, localAvailable), ms: performance.now() - t0 },
    inferenceSource: source,
    unresolved: parsed.unresolved,
    retried,
  };
}

export async function ownerUpdate(entries: Entry[], reported: Reported[], causeText: string, sources: Source[]): Promise<UpdateResult> {
  const t0 = performance.now();
  const { cloudOnly } = await getModels();
  const result = await cloudOnly.generateContent(ownerUpdatePrompt(entries, reported, causeText, sources));
  logRoute("owner_update", result.response.inferenceSource ?? "in_cloud", performance.now() - t0);
  return {
    text: result.response.text().trim(),
    route: {
      source: result.response.inferenceSource ?? "in_cloud",
      reason: "Sent to Gemini · polished writing for the owner; only the approved record leaves this device",
      ms: performance.now() - t0,
    },
  };
}
