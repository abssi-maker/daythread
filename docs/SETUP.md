# Setup, step by step

You need: your existing Firebase project, this Mac, and the OPPO in Chrome. The iPhone comes later (part E).
Nothing you create here is committed: `GoogleService-Info.plist` and `web/.env.local` are git-ignored.

## A. Firebase console (your existing project, about 10 minutes)
Open https://console.firebase.google.com and pick your project.

**A1. Register the iPhone app**
1. Click the gear ⚙ next to "Project Overview" → **Project settings** → **General** tab → scroll to **Your apps** → **Add app** → **Apple (iOS+)**.
2. Apple bundle ID: `app.daythread.ios` · App nickname: `DayThread iOS` · App Store ID: leave empty → **Register app**.
3. **Download GoogleService-Info.plist** and move it into `repos/daythread/ios/DayThread/` (next to the `App`, `AI`, `UI` folders).
4. Click **Next** through "Add Firebase SDK" and "Add initialization code" (the code already does both) → **Continue to console**.

**A2. Register the web app**
1. Same page (**Your apps**) → **Add app** → **Web** (`</>`). Nickname: `DayThread web`. Hosting checkbox: either is fine → **Register app**.
2. You'll see `const firebaseConfig = { apiKey: "...", ... }`. In Finder or a terminal, copy `web/.env.example` to `web/.env.local` and paste the values:

| firebaseConfig field | line in `web/.env.local` |
|---|---|
| apiKey | `VITE_FIREBASE_API_KEY=` |
| authDomain | `VITE_FIREBASE_AUTH_DOMAIN=` |
| projectId | `VITE_FIREBASE_PROJECT_ID=` |
| storageBucket | `VITE_FIREBASE_STORAGE_BUCKET=` |
| messagingSenderId | `VITE_FIREBASE_MESSAGING_SENDER_ID=` |
| appId | `VITE_FIREBASE_APP_ID=` |

No quotes. `measurementId` isn't needed.

**A3. Turn on Firebase AI Logic**
Left menu → **AI Logic** (under Build or AI) → **Get started** → choose **Gemini Developer API** (no billing needed) → enable. If it offers App Check, continue; A6 covers it.

**A4. Create Firestore**
Left menu → **Firestore Database** → **Create database** → any location near you → **Start in production mode** → **Create**. (Part B deploys the app's rules.)

**A5. Allow anonymous sign-in**
Left menu → **Authentication** → **Get started** → **Sign-in method** → **Anonymous** → **Enable** → **Save**.

**A6. App Check debug token for the web page**
Left menu → **App Check** → **Apps** tab → on `DayThread web`, open the **⋮** menu → **Manage debug tokens** → **Add debug token** → **Generate token** → name it `web` → **Save**. Copy the token into `VITE_APPCHECK_DEBUG_TOKEN=` in `web/.env.local`.
If **Manage debug tokens** isn't in the menu, click **Register** on the web app first and choose reCAPTCHA v3; then the menu item appears.

## B. On this Mac (about 5 minutes plus downloads)
```sh
cd ~/local/Hackhathons/hackskills/repos/daythread
npx firebase-tools login          # browser opens: sign in with the account that owns the project
bash scripts/verify.sh --deploy   # checks config, tests, builds web + iPhone app, deploys rules and the page
```
Each step prints PASS or FAIL, plus your page address (`https://<project-id>.web.app`). Full output goes to `.logs/`, which the next build run reads to fix anything that failed.
The first run downloads Firebase for iOS (a few minutes).

## C. Test on the OPPO today (no iPhone needed)
1. In Chrome on the OPPO, open `https://<project-id>.web.app/?r=test-1&seed=1`.
2. The page shows "Test record: seeded from the browser". That's a setup check, not demo footage.
3. Tap **Ask**. Expect the badge **Cloud · inferenceSource: in_cloud**, a "Supported" line with N1/N2 chips, and "Unknown: why the delivery was late".
4. Tap **Ask for a source**. Expect "Request sent: supplier's confirmation".
5. Tap any chip. The original note opens.

## D. Tell me
In Studio: your project ID, whether `verify.sh` passed (I'll read `.logs/` myself), what the OPPO showed in C3, and whether I may create the public GitHub repo.

## E. Later, with the iPhone
1. Open `ios/DayThread.xcodeproj` in Xcode 26.2 or later.
2. Click the **DayThread** project → **DayThread** target → **Signing & Capabilities** → **Team**: your Apple ID (**Add Account…** if empty).
3. Plug in the iPhone, choose it as the run destination, press ▶. On the phone, allow Developer Mode and trust the developer if asked (Settings → General → VPN & Device Management).
4. In Xcode's console, find `App Check debug token: '…'`. Register it as in A6, but on `DayThread iOS`. This is needed once; the token stays on the phone.
5. Check Settings → On-device model in the app: it should say "Apple on-device model ready". If it says otherwise, keep Apple Intelligence on and the phone charging until the model finishes downloading.
6. Demo run: Settings → **Load demo log**, set a fresh Record ID per take (not starting with `test-`), then: airplane mode on → **Draft log** → attach the board photo → airplane mode off → **Review and publish** → the OPPO opens the link shown in Settings.

Firebase Apple SDK is pinned to 12.19.3 up to (not including) 13.0.0, because 13.0 removed `HybridModel`.
