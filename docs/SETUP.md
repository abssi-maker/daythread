# Setup

About 15 minutes plus downloads. You need a Firebase project, Xcode 26, Node 20+, and for the on-device path an iPhone with Apple Intelligence (iPhone 15 Pro or later) and Chrome with Gemini Nano.

## 1. Firebase console

1. **Register the iOS app**: Project settings → General → *Your apps* → **Add app** → **Apple**. Bundle ID `app.daythread.ios`. Download `GoogleService-Info.plist` into `ios/DayThread/` (it is git-ignored).
2. **Register the web app**: **Add app** → **Web**. Copy `web/.env.example` to `web/.env.local` and paste the `firebaseConfig` values.
3. **AI Logic** → Get started → **Gemini Developer API**.
4. **Firestore Database** → Create database (production mode). The rules ship in `firestore.rules`.
5. **Authentication** → Sign-in method → **Anonymous** → Enable.
6. **App Check**: register both apps. For development, add debug tokens (Apps → ⋮ → *Manage debug tokens*):
   - web: put the token in `VITE_APPCHECK_DEBUG_TOKEN` in `web/.env.local`;
   - iOS: run the app once from Xcode and copy the token printed in the console.

## 2. Web

```bash
cd web
npm install
npm test                 # source-rule tests
npm run dev              # http://localhost:5173/?r=bay-b-tuesday
npm run build
npx firebase-tools deploy --only hosting,firestore:rules
```

`firebase.json` deploys to the Hosting site `daythread-app`; change `hosting.site` to your own site, and `Config.webBaseURL` in `ios/DayThread/App/Config.swift` to match.

Gemini Nano in Chrome: when `LanguageModel.availability()` returns `available` in the page's console, questions run in the browser (`inferenceSource: on_device`); otherwise they go to Gemini (`in_cloud`).

## 3. iOS

1. Open `ios/DayThread.xcodeproj`, select the **DayThread** scheme, set your team under *Signing & Capabilities*.
2. Run on an iPhone with Apple Intelligence on. Settings → *Apple Intelligence & Siri* must show the model as ready; the app's route details say so too.
3. In the app: type a few notes starting with a time (`14:10 crew waiting for delivery at Bay B`), tap **Draft today's log**, then **Review & publish**. Open `https://<your-site>.web.app/?r=bay-b-tuesday` to see the revision arrive.

## 4. One-command check

```bash
bash scripts/verify.sh            # tests, web build, iOS build; logs in .logs/
bash scripts/verify.sh --deploy   # same, then deploys hosting and rules
```

## Notes

- Nothing secret is committed: `GoogleService-Info.plist`, `web/.env*` and `.firebase/` are git-ignored.
- Firebase console monitoring doesn't list on-device calls; the app reads the route from each response instead.
