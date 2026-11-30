import { initializeApp } from "firebase/app";
import { initializeAppCheck, ReCaptchaV3Provider } from "firebase/app-check";
import { getAuth, signInAnonymously } from "firebase/auth";
import { getFirestore } from "firebase/firestore";

const env = import.meta.env;

export const firebaseApp = initializeApp({
  apiKey: env.VITE_FIREBASE_API_KEY,
  authDomain: env.VITE_FIREBASE_AUTH_DOMAIN,
  projectId: env.VITE_FIREBASE_PROJECT_ID,
  storageBucket: env.VITE_FIREBASE_STORAGE_BUCKET,
  messagingSenderId: env.VITE_FIREBASE_MESSAGING_SENDER_ID,
  appId: env.VITE_FIREBASE_APP_ID,
  measurementId: env.VITE_FIREBASE_MEASUREMENT_ID || undefined,
});

// Firebase AI Logic requires App Check. A registered debug token is accepted by the event rules;
// with a reCAPTCHA v3 site key the page attests normally.
if (env.VITE_APPCHECK_DEBUG_TOKEN) {
  (self as unknown as { FIREBASE_APPCHECK_DEBUG_TOKEN: string | boolean }).FIREBASE_APPCHECK_DEBUG_TOKEN =
    env.VITE_APPCHECK_DEBUG_TOKEN === "true" ? true : env.VITE_APPCHECK_DEBUG_TOKEN;
}
initializeAppCheck(firebaseApp, {
  provider: new ReCaptchaV3Provider(env.VITE_RECAPTCHA_SITE_KEY || "debug-only"),
  isTokenAutoRefreshEnabled: true,
});

export const db = getFirestore(firebaseApp);
export const auth = getAuth(firebaseApp);
export const signedIn = signInAnonymously(auth);
