import { getAI, getGenerativeModel, GoogleAIBackend, InferenceMode, type InferenceSource } from "firebase/ai";
import { firebaseApp } from "./firebase";
import { parseAnswer, questionPrompt, type Answer, type Entry, type Reported, type Source } from "./rules";

const ai = getAI(firebaseApp, { backend: new GoogleAIBackend() });

// Same code on every phone: on-device when the browser has a local model, otherwise the cloud.
// On the OPPO CPH2219 (no on-device model) this returns inferenceSource "in_cloud".
const model = getGenerativeModel(ai, {
  mode: InferenceMode.PREFER_ON_DEVICE,
  inCloudParams: { model: import.meta.env.VITE_CLOUD_MODEL || "gemini-3.1-flash-lite" },
});

let deviceInit: Promise<void> | null = null;

export interface AskResult {
  answer: Answer;
  inferenceSource: InferenceSource | "unknown"; // read from the response, never from the mode setting
  unresolved: string[];
  retried: boolean;
}

export async function askQuestion(entries: Entry[], reported: Reported[], causeText: string, sources: Source[]): Promise<AskResult> {
  // Must follow a user gesture; falls back to the cloud when no local model exists.
  deviceInit ??= model.initializeDeviceModel().catch(() => undefined);
  await deviceInit;

  const ids = new Set(sources.map((s) => s.id));
  const prompt = questionPrompt(entries, reported, causeText, sources);
  let result = await model.generateContent(prompt);
  let parsed = parseAnswer(result.response.text(), ids);
  let retried = false;
  if (parsed.unresolved.length > 0) {
    // Code checks every source ID: one re-ask, then unresolved lines stay dropped.
    retried = true;
    result = await model.generateContent(`${prompt}\n\nOnly these IDs exist: ${[...ids].join(", ")}.`);
    parsed = parseAnswer(result.response.text(), ids);
  }
  return {
    answer: parsed.answer,
    inferenceSource: result.response.inferenceSource ?? "unknown",
    unresolved: parsed.unresolved,
    retried,
  };
}
