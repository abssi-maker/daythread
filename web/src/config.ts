import { getAnalytics, isSupported, logEvent, type Analytics } from "firebase/analytics";
import { fetchAndActivate, getRemoteConfig, getValue } from "firebase/remote-config";
import { firebaseApp } from "./firebase";

const DEFAULT_MODEL = import.meta.env.VITE_CLOUD_MODEL || "gemini-3.1-flash-lite";

/** Remote Config: the cloud model can change without a new release (default if the fetch is slow or unset). */
let modelName: Promise<string> | null = null;
export function cloudModelName(): Promise<string> {
  modelName ??= (async () => {
    try {
      const rc = getRemoteConfig(firebaseApp);
      rc.settings.minimumFetchIntervalMillis = 60 * 60 * 1000;
      rc.defaultConfig = { cloud_model: DEFAULT_MODEL };
      await Promise.race([fetchAndActivate(rc), new Promise((r) => setTimeout(r, 2500))]);
      return getValue(rc, "cloud_model").asString() || DEFAULT_MODEL;
    } catch {
      return DEFAULT_MODEL;
    }
  })();
  return modelName;
}

/** Analytics: one `ai_route` event per AI call, so the real local/cloud split is measured, not assumed. */
let analytics: Promise<Analytics | null> | null = null;
export function logRoute(task: string, source: string, ms: number) {
  analytics ??= isSupported()
    .then((ok) => (ok && import.meta.env.VITE_FIREBASE_MEASUREMENT_ID ? getAnalytics(firebaseApp) : null))
    .catch(() => null);
  analytics
    .then((a) => a && logEvent(a, "ai_route", { task, source, ms: Math.round(ms), platform: "web" }))
    .catch(() => undefined);
}
