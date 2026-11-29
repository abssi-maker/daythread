# Setup

Everything here needs your own Firebase project. No keys or config files are committed.

## 1. Firebase project (console, about 10 minutes)
1. Create a project. Build → **Firebase AI Logic** → Get started → **Gemini Developer API**.
2. Build → **Firestore Database** → create (production mode).
3. Build → **Authentication** → Sign-in method → enable **Anonymous**.
4. Add an **iOS app** with bundle ID `app.daythread.ios` (or change `PRODUCT_BUNDLE_IDENTIFIER` in Xcode to yours). Download `GoogleService-Info.plist` into `ios/DayThread/` (git-ignored).
5. Add a **Web app**. Copy its config into `web/.env.local` (see `web/.env.example`).
6. **App Check**: register both apps. iOS uses the debug provider: run once, copy `App Check debug token` from the Xcode console, add it under App Check → Apps → Manage debug tokens. For the web page either add a reCAPTCHA v3 site key, or register a debug token and put it in `VITE_APPCHECK_DEBUG_TOKEN` (the event rules accept debug tokens).

## 2. Firestore rules and hosting
```sh
npm install -g firebase-tools
firebase login
firebase use --add            # pick your project
cd web && npm install && npm test && npm run build && cd ..
firebase deploy --only firestore:rules,hosting
```
Put the Hosting URL into `ios/DayThread/App/Config.swift` → `webBaseURL`.

## 3. iOS app
- Xcode 26.2 or later (the Firebase hybrid API needs Swift 6.2.3+), iPhone with Apple Intelligence on, iOS 26.
- Open `ios/DayThread.xcodeproj`, choose your team under Signing, run on the device.
- Firebase is pinned to **12.19.3 up to (not including) 13.0.0**: 13.0 removed `HybridModel` / `GenerativeModelSession`.
- Rules tests: `cd ios/DayThreadCore && swift test`.

## 4. Demo run
1. Settings → **Load demo log** (N1–N3). Set a fresh Record ID for each take; the web link updates.
2. Airplane mode on → **Draft log** → badge should read `apple-foundation-models-system-language-model`.
3. Attach the board photo (offline: pending dot) → airplane mode off → the photo is read by Gemini.
4. Review and publish → revision 1. Open the web link on the OPPO → **Ask** → badge `inferenceSource: in_cloud` → **Ask for a source**.
5. On the iPhone: Review → attach N3 to "supplier" → **Doesn't support** → add `13:50 supplier called: truck held at their yard` → Re-draft → Approve → Publish → revision 2.
6. Fallback take (last): turn Apple Intelligence off → the reason shows above Draft log → Draft → Cloud badge.
