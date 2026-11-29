# DayThread

Close the daily record. Keep the sources.

A superintendent types short field notes on an iPhone and attaches one site-board photo. DayThread drafts the daily log on the iPhone, links every entry to the note it came from, reads the photo with Gemini in the cloud, and keeps any cause nobody observed as **Unknown**. The project manager opens the approved revision on any phone and asks what supports it.

Demo data is fictional; the board photo is staged.

## Verify it in two minutes

| Claim | Where to check |
|---|---|
| Firebase AI Logic is called on iOS with a hybrid model (Apple system model first, Gemini second) | [`ios/DayThread/AI/AIService.swift#L21-L25`](ios/DayThread/AI/AIService.swift#L21-L25) |
| The photo goes to Gemini (the iPhone's on-device path is text only); direct cloud call if the hybrid path rejects it | [`AIService.swift#L44-L52`](ios/DayThread/AI/AIService.swift#L44-L52) |
| The web page uses `PREFER_ON_DEVICE` and reports `inferenceSource` | [`web/src/ai.ts#L10`](web/src/ai.ts#L10), [`#L41`](web/src/ai.ts#L41) |
| Route badges come from the response (`rawResponse.modelVersion`, `inferenceSource`), not a setting | [`ios/DayThread/UI/Components.swift`](ios/DayThread/UI/Components.swift), [`web/src/main.ts`](web/src/main.ts) |
| Unknown source IDs are rejected; a cause with no source stays Unknown; approval is blocked until a person reviews an attached source | [`ios/DayThreadCore/Sources/DayThreadCore/Rules.swift#L79`](ios/DayThreadCore/Sources/DayThreadCore/Rules.swift#L79), [`#L157`](ios/DayThreadCore/Sources/DayThreadCore/Rules.swift#L157), [`#L172`](ios/DayThreadCore/Sources/DayThreadCore/Rules.swift#L172); same rules in [`web/src/rules.ts`](web/src/rules.ts) |
| Tests on the demo log | [`web/test/rules.test.ts`](web/test/rules.test.ts) (13 passing), [`ios/DayThreadCore/Tests`](ios/DayThreadCore/Tests/DayThreadCoreTests/RulesTests.swift) |
| Demo video | TODO YouTube link |
| Live receiving page | TODO Firebase Hosting URL |

## How it works

- **iOS app (SwiftUI)** keeps the working record on the phone: notes, the photo, draft entries. A `HybridModel` lists Apple's system model first and Gemini second, so drafting and the question run on device when Apple's model is ready, offline included. A photo taken offline waits and is read when the phone reconnects.
- **Firestore** stores approved revisions only, append-only. The photo is stored inline, downscaled.
- **Web receiving page** (Firebase Hosting) opens an approved revision and asks the fixed question with `InferenceMode.PREFER_ON_DEVICE`. On a phone with no on-device model the response reports `in_cloud`.

**The model drafts. Code checks every source ID. A person decides what's true.**
- Source IDs (`N1`…, `P1`) are assigned by app code, never by the model.
- Models reply in a fixed line format; code rejects any ID not in the record and re-asks once.
- The cause belongs to code: Unknown with no source, "not verified" for a reported explanation, confirmed only when a person marks an attached source "Supports".

## Results on the demo log

Measured by the tests on the fixture (three notes, one photo, one added note). Live device results are added after the device runs.

| Check | Target | Result |
|---|---|---|
| Notes linked, revision 1 | 3 / 3 | 3 / 3 (fixture test) |
| Notes linked, revision 2 | 4 / 4 | 4 / 4 (fixture test) |
| Photo opens from the record | 1 / 1 | 1 / 1 (fixture test) |
| A made-up ID (`N9`) from the model | dropped | dropped (fixture test) |
| Real but irrelevant note (`N3`) attached to the cause | passes the ID check, blocked until review | blocked; "Doesn't support" returns Unknown (fixture test) |
| iPhone draft route (offline) | `apple-foundation-models-system-language-model` | TODO (device run) |
| OPPO question route | `in_cloud` | TODO (device run) |

## Run it

See [docs/SETUP.md](docs/SETUP.md).
- iOS: Xcode 26.2+, Firebase Apple SDK 12.19.x (12.13+ has the hybrid API; 13.0 removed it), iPhone with Apple Intelligence on. Add your own `GoogleService-Info.plist` (not committed). App Check debug token for local runs.
- Web: `cd web && npm install && npm test && npm run dev`; Firebase JS SDK 13.4; config via `web/.env.local` (not committed).
- Load the demo log: Settings → "Load demo log".

## Limits

- Apple's on-device path through Firebase is text only and capped at 4,096 tokens; images always go to the cloud.
- The source check proves a link exists, not that the note supports the claim. The superintendent's review, with each source opened beside its entry, decides support.
- The photo shows what's written on the board, not when or why.
- Firebase hybrid inference is experimental on Apple and web.

## Built during the hackathon

All code in this repository was written during the BuildHybridAI 2026 submission period, with an AI coding assistant. No pre-existing project code.

## License

Apache 2.0, see [LICENSE](LICENSE).
