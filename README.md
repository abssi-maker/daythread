<p align="center">
  <img src="ios/DayThread/Assets.xcassets/AppIcon.appiconset/icon-1024.png" width="112" alt="DayThread app icon" />
</p>

<h1 align="center">DayThread</h1>

<p align="center">
  <b>Close the daily record. Keep the sources.</b><br/>
  A construction daily log where every line is stitched to what someone actually saw,<br/>
  drafted on the iPhone with no signal and checked in the browser, with Firebase AI Logic hybrid inference<br/>and one record kept in sync between them by Cloud Firestore.
</p>

<p align="center">
  <a href="https://daythread-app.web.app"><b>Live web app</b></a> ·
  <a href="#demo-video"><b>Demo video</b></a> ·
  <a href="#hybrid-inference-each-route-has-a-reason"><b>How the hybrid works</b></a> ·
  <a href="#sync-one-record-iphone--firestore--chrome"><b>How the sync works</b></a> ·
  <a href="#run-it"><b>Run it</b></a>
</p>

<p align="center">
  <img alt="iOS 26" src="https://img.shields.io/badge/iOS-26-000?logo=apple" />
  <img alt="Web: Chrome" src="https://img.shields.io/badge/Web-Chrome%20%2B%20Gemini%20Nano-4285F4?logo=googlechrome&logoColor=white" />
  <img alt="Firebase AI Logic" src="https://img.shields.io/badge/Firebase%20AI%20Logic-hybrid%20inference-FFCA28?logo=firebase&logoColor=black" />
  <img alt="Cloud Firestore: live sync" src="https://img.shields.io/badge/Cloud%20Firestore-live%20sync-FFA000?logo=firebase&logoColor=white" />
  <img alt="License: MIT" src="https://img.shields.io/badge/License-MIT-green" />
</p>

<table>
  <tr>
    <td><img src="docs/screenshots/1-thread.png" width="200" alt="The drafted log, offline: each entry stitched to its note, and an open question where no note says why" /></td>
    <td><img src="docs/screenshots/2-source.png" width="200" alt="Tap a source: the original note, unchanged" /></td>
    <td><img src="docs/screenshots/3-photo.png" width="200" alt="Back online: the board photo goes to Gemini, because Apple's on-device model reads text only" /></td>
    <td><img src="docs/screenshots/4-review.png" width="200" alt="Review: N3 beside the claim; a valid ID that doesn't support it sends the cause back to an open question" /></td>
  </tr>
  <tr>
    <td align="center"><sub>Drafted on the iPhone, offline</sub></td>
    <td align="center"><sub>Every line opens its source</sub></td>
    <td align="center"><sub>The photo waits for Gemini</sub></td>
    <td align="center"><sub>A person decides what's true</sub></td>
  </tr>
</table>

<p align="center"><img src="docs/screenshots/5-web.png" width="820" alt="Sam's page in Chrome: the same record, live, with questions answered by Gemini Nano in the browser or by Gemini" /></p>

---

## The problem

It's 4:50 pm at Bay B. Dana, the superintendent, has to close today's **daily log**, the record everyone pulls out later when a schedule or a claim is disputed. The fastest way is to copy yesterday's and edit. One superintendent reports **20–30 minutes a day** on logs ([r/ConstructionManagers](https://www.reddit.com/r/ConstructionManagers/comments/17w2gsb/how_much_time_do_you_spend_writing_daily_logs/)).

So the log says **"Delivery delayed — supplier caused it."** Nobody saw that. The notes that would back it up, or contradict it, sit in a notes app; the board photo sits in the camera roll. Dana is standing at a trailer door with one bar of signal.

## What DayThread does

| | |
|---|---|
| **Notes → a sourced thread, offline** | Dana types short notes as things happen (`14:10 crew waiting for delivery at Bay B`). Apple's on-device model drafts one entry per note; each entry is stitched to the note that proves it (`N1`–`N3`). |
| **Unknown is a state, not a guess** | Where no note says why something happened, the thread frays: **Why the crew waited: Unknown**. |
| **The photo waits for Gemini** | The board photo `P1` is saved offline and read by Gemini when signal returns: "Bay B — delivery pending", no date, so it records the wording, never the time. |
| **A valid ID is not support** | Attach a note to a claim and it opens beside it. Dana marks it *Supports* or *Doesn't support*; a real but irrelevant note sends the cause back to Unknown. |
| **The manager checks it anywhere** | Sam opens the approved revision in Chrome, asks his own questions (Gemini Nano in the browser when Chrome has it, Gemini otherwise), asks Dana for a missing source, and drafts an owner update that only says what the record supports. |

## Hybrid inference: each route has a reason

Every route is chosen by the work or the device, never by a setting the user flips. And every result shows the route it **actually** took, read from the response.

| Work | Where it runs | Why | Evidence read from |
|---|---|---|---|
| Drafting entries, the question on the iPhone | **Apple Foundation Model**, on device, via `HybridModel` | Short text; it must work at the trailer door with no signal | `response.rawResponse.modelVersion` = `apple-foundation-models-system-language-model` |
| Reading the board photo | **Gemini** | Firebase's on-device path on iPhone takes text only | `response.modelVersion` |
| Sam's questions about the open record | **Gemini Nano in Chrome**, `PREFER_ON_DEVICE` | Instant, free, and a dispute about who caused a delay stays on the laptop | `result.response.inferenceSource` = `on_device` |
| The owner update | **Gemini**, `ONLY_IN_CLOUD` | Polished writing for someone outside the site; only the approved revision is sent | `inferenceSource` = `in_cloud` |
| Anything above where no local model exists | **Gemini** | Same code, automatic fallback (Android phone, iPhone with Apple Intelligence off) | same fields; the app also shows the SDK's availability reason |

<p align="center"><img src="docs/diagrams/routing.png" width="860" alt="Routing: which model runs each task and why" /></p>

## Architecture

```mermaid
flowchart LR
  subgraph PHONE["Dana's iPhone · SwiftUI · iOS 26"]
    direction TB
    N["Field notes N1–N4<br/>board photo P1<br/><i>IDs assigned by code</i>"] --> H{{"HybridModel<br/>1. Apple system model<br/>2. Gemini"}}
    H -->|"text · works offline"| AFM["Apple Foundation Model<br/>on device"]
    H -->|"photo · or no local model"| G1["Gemini<br/>cloud"]
    AFM --> CK["Code checks every source ID<br/>no source ⇒ Unknown"]
    G1 --> CK
    CK --> RV["Dana reviews each line<br/>beside its source"]
  end
  RV -->|"publish approved revision<br/>revisions/n + latestRevision"| FS[("Cloud Firestore<br/>records/{id}<br/>revisions/1, 2, … append-only<br/>requests/ open → answered")]
  subgraph WEB["Sam's browser · Chrome"]
    direction TB
    PG["Record page<br/>live updates"] --> Q{{"PREFER_ON_DEVICE"}}
    Q -->|"Gemini Nano ready"| NANO["Gemini Nano<br/>in Chrome"]
    Q -->|"no local model"| G2["Gemini<br/>cloud"]
    PG --> OU{{"ONLY_IN_CLOUD"}}
    OU --> G3["Gemini<br/>owner update"]
  end
  FS -->|"onSnapshot: new revision<br/>appears live"| PG
  PG -->|"Ask Dana for a source<br/>add requests/{id}"| FS
  FS -.->|"snapshot listener:<br/>request appears on the phone"| RV
  classDef dev fill:#e3f4ec,stroke:#0e7c5a,color:#0b3d2c
  classDef cloud fill:#e8eafd,stroke:#4052d6,color:#1c2470
  classDef store fill:#fff4d6,stroke:#c98a00,color:#3d2a00
  class AFM,NANO dev
  class G1,G2,G3 cloud
  class FS store
```

- **iOS app** (SwiftUI, iOS 26): keeps the working record on the phone (notes, photo, draft). Only approved revisions leave it.
- **Firebase**: AI Logic for every model call, **Cloud Firestore** to sync the approved record and source requests between the two devices, **App Check** on every request, **Remote Config** to pick the cloud model without an app release, anonymous **Auth** for writes, **Hosting** for the web app.
- **Web app** (TypeScript + Vite): opens the latest approved revision live, announces new revisions as they arrive.

## Sync: one record, iPhone ↔ Firestore ↔ Chrome

Hybrid inference decides **where a model runs**. Firestore decides **what crosses between devices**: only what Dana approved, and only what Sam asks for. Nothing is polled and nothing is refreshed by hand; both sides listen.

```mermaid
sequenceDiagram
  autonumber
  participant P as Dana's iPhone<br/>working record (local)
  participant F as Cloud Firestore<br/>records/bay-b-tuesday
  participant W as Sam's Chrome<br/>record page
  Note over P: Notes, photo and draft stay on the phone.<br/>Drafting works with no signal.
  P->>F: Publish: write revisions/1<br/>(entries, sources, cause, routes, checks)
  P->>F: Move the pointer: latestRevision = 1
  F-->>W: onSnapshot(record) fires → read revisions/1
  Note over W: The approved record, live. No refresh.
  W->>F: "Ask Dana for a source" → add requests/{id}<br/>status: open
  F-->>P: Snapshot listener fires → the request<br/>appears on the cause line and in Review
  Note over P: Dana reviews N3 (doesn't support),<br/>adds N4 (supplier reported)
  P->>F: Publish: write revisions/2 · latestRevision = 2
  P->>F: requests/{id}: status answered,<br/>answeredInRevision 2
  F-->>W: Snapshot fires → "Revision 2 just arrived from<br/>Dana's iPhone" · "answers your request"
  Note over F: Security rules: revisions can be created, never<br/>updated or deleted. Writes need sign-in.
```

**What lives where**

| Data | Where | Who writes | Rule |
|---|---|---|---|
| Notes, board photo, working draft, review marks | **On the iPhone only** | Dana | Never synced. Drafting and review work offline. |
| `records/{id}` | Firestore | iPhone at publish | A small header (`title`, `latestRevision`, `updatedAt`); only those keys are allowed. The web page listens to this one document. |
| `records/{id}/revisions/{n}` | Firestore | iPhone at publish | **Append-only**: create allowed, update and delete denied. Holds entries, sources (the photo downscaled to stay under Firestore's 1 MiB document limit), cause state, the routes each AI call took, and the checks. |
| `records/{id}/requests/{id}` | Firestore | Chrome creates, iPhone answers | Created only as `status: open` with a short `ask` (< 200 chars); the phone may change only `status` and `answeredInRevision`. |

**Why it is built this way**

- **A revision never changes.** "What did the log say on Tuesday?" has one answer. A correction is revision 2, and Sam sees both the change and the request it answers.
- **One pointer, one listener.** The iPhone writes the revision first, then moves `latestRevision`. The page listens to the record document and reads the revision it points to, so it never shows a half-published log.
- **The owner update is written only from a synced, approved revision.** The cloud model never sees Dana's working notes.
- **Requests close the loop.** "Ask Dana for a source" appears on the cause line on Dana's phone as soon as its listener fires; the next revision marks it answered and the page says so.
- **Rules, not trust.** Reads are open to anyone with the link (the manager, a judge); every write needs an anonymous Auth session, and App Check attests the app on both devices. See [`firestore.rules`](firestore.rules).

## The model drafts. Code checks every source ID. A person decides what's true.

```mermaid
sequenceDiagram
  autonumber
  participant D as Dana · iPhone
  participant C as App code
  participant M as Model · Apple or Gemini
  participant S as Sam · Chrome
  D->>C: Types N1 14:10, N2 14:35, N3 15:00 (IDs by code)
  C->>M: Draft prompt with the notes
  M-->>C: ENTRY|14:10|Crew waiting for delivery|N1 …
  C->>C: Drop IDs not in the record, re-ask once. No source for the cause ⇒ Unknown
  C-->>D: The thread: each entry stitched to its note
  D->>S: Approves · publishes revision 1 (Firestore, live)
  S->>D: Ask Dana for a source
  D->>C: Attaches N3 to "Cause: supplier"
  C-->>D: Opens N3 beside the claim: "crew resumed framing"
  D->>C: Doesn't support ⇒ cause back to Unknown
  D->>C: N4 13:50 supplier called: truck held at their yard
  C->>S: Revision 2: supplier reported (N4) · cause not verified
```

- Source IDs (`N1`–`N4`, `P1`) are assigned by app code, never by the model.
- The model answers in a fixed line format (`ENTRY|time|text|N1`) parsed by code, so the Apple local path doesn't depend on structured-output support.
- Any ID that isn't in the record is dropped and the model is re-asked once; anything still unresolved stays out.
- A cause with no source is forced to Unknown, and Approve stays blocked until an attached source has been reviewed.
- Source links are built from stored records, never from model output.

## Where Firebase is called

| File | What it does |
|---|---|
| [`ios/DayThread/AI/AIService.swift`](ios/DayThread/AI/AIService.swift) | `HybridModel(primary: SystemLanguageModel.default, secondary: gemini)` for drafts and questions; the photo through the same hybrid session, with a cloud-model fallback; availability reasons from the SDK |
| [`web/src/ai.ts`](web/src/ai.ts) | Two models: `PREFER_ON_DEVICE` for questions, `ONLY_IN_CLOUD` for the owner update; per-call `inferenceSource` and latency |
| [`ios/DayThread/Model/RecordCloud.swift`](ios/DayThread/Model/RecordCloud.swift) | Firestore on the phone: publish a revision, move the pointer, mark requests answered; snapshot listener on `requests` |
| [`web/src/record.ts`](web/src/record.ts) | Firestore in the browser: `onSnapshot` on the record, read the revision it points to, add a source request |
| [`firestore.rules`](firestore.rules) | Append-only revisions, request shape and allowed updates |
| [`ios/DayThread/App/Config.swift`](ios/DayThread/App/Config.swift) · [`web/src/config.ts`](web/src/config.ts) | Remote Config: the cloud model name (`cloud_model`), changed without an app release |
| [`ios/DayThreadCore/Sources/DayThreadCore/Rules.swift`](ios/DayThreadCore/Sources/DayThreadCore/Rules.swift) · [`web/src/rules.ts`](web/src/rules.ts) | The shared source rules: prompts, the line parser, the ID check, cause states, revision checks |

## Run it

**Requirements:** Xcode 26 and an iPhone with Apple Intelligence (iPhone 15 Pro or later) for the on-device path; Node 20+; a Firebase project.

1. **Firebase** (console): register an iOS app (`app.daythread.ios`) and a web app; enable **AI Logic** (Gemini Developer API), **Firestore**, **Anonymous Auth** and **App Check**. Full click path: [`docs/SETUP.md`](docs/SETUP.md).
2. **Config** (never committed):
   - `ios/DayThread/GoogleService-Info.plist` from the console;
   - `web/.env.local` from [`web/.env.example`](web/.env.example).
3. **Web**
   ```bash
   cd web && npm install
   npm test          # source-rule tests
   npm run dev       # local
   npx firebase-tools deploy --only hosting,firestore:rules
   ```
4. **iOS**: open `ios/DayThread.xcodeproj`, pick your team, run on the iPhone. Register the App Check debug token printed in the Xcode console.
5. **One-command check:** `bash scripts/verify.sh` runs the tests, builds web and iOS, and writes logs to `.logs/`.

## Project layout

```
ios/
  DayThread/            SwiftUI app: AI/ (Firebase AI Logic), Model/ (record, cloud, connectivity), UI/
  DayThreadCore/        Swift package: the source rules, with tests
web/
  src/                  record page, hybrid AI, shared rules
  test/                 rule tests (Vitest)
firestore.rules         sync rules: append-only revisions, source requests
docs/                   setup guide, diagrams, screenshots
```

## Design notes

- **Native first.** System colours, SF type, Dynamic Type, Liquid Glass only on controls; the brand lives in the content: the thread.
- **Show the AI the way iOS shows it.** Text the on-device model just wrote carries a soft Apple Intelligence glow; the route sits quietly in the header and opens its evidence on tap.
- **Unknown is calm, not red.** It's the product's promise, not an error.
- **Every async step has a state** (drafting skeleton, "waiting for Gemini"), errors are inline with the next tap, and Reduce Motion is respected.

## Limits

- The job, people and board in the demo are a staged scenario; every AI call shown is real.
- A photo shows what's written on a board, not when it was written or who is at fault.
- Apple's on-device model needs Apple Intelligence enabled and the model downloaded; the app says so and falls back to Gemini.
- Local requests are limited to 4,096 tokens and run in the foreground, so notes stay short and the draft prompt is bounded.

## Demo video

TODO: YouTube link.

## Built for #BuildHybridAI 2026

Built during the submission period (November 2026) for the Firebase AI Logic hybrid inference hackathon.

## License

[MIT](LICENSE)
