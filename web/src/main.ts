import "./style.css";
import { askQuestion, ownerUpdate, type AskResult, type Route, type UpdateResult } from "./ai";
import { askForSource, seedTestRecord, watchRecord, watchRequests, type Revision, type SourceRequest } from "./record";
import { causeLabel, causeState, FIXED_QUESTION, type Source } from "./rules";

const PROJECT = "Harbor View Residences";
const SUPER = "Dana Ruiz";
const MANAGER = "Sam Okafor";

const recordId = new URLSearchParams(location.search).get("r") || "bay-b-tuesday";
const app = document.querySelector<HTMLDivElement>("#app")!;

let rev: Revision | null = null;
/** Why there is no record to show; kept so a later redraw does not put "Loading" back over it. */
let loadError: string | null = null;
let requests: SourceRequest[] = [];
let ask: { state: "idle" | "asking" | "done" | "error"; result?: AskResult; error?: string; forRevision?: number } = {
  state: "idle",
};
let question = FIXED_QUESTION;
let update: { state: "idle" | "writing" | "done" | "error"; result?: UpdateResult; error?: string; forRevision?: number } = {
  state: "idle",
};
/** Every route this browser took in this visit, read from the responses. */
const browserRoutes: Route[] = [];
/** A new revision arrived while the page was open: highlighted for a few seconds. */
let freshUntil = 0;
/** Private (this device's model answered) or cloud (Gemini answered): the whole page changes look, like Chrome's private window. */
type Mode = "private" | "cloud";
let mode: Mode = "cloud";
let animatedRoutes = 0;
const SUGGESTIONS = [FIXED_QUESTION, "Why did the crew wait?", "What does the board photo say, and when?"];

/** What this browser says about its own model (Chrome's Gemini Nano), before any question. */
let localModel: "available" | "downloadable" | "downloading" | "unavailable" | "checking" = "checking";

const esc = (s: string) =>
  s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);

const icon = {
  lock: `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 2.5 4.5 5.5v6c0 4.6 3.2 8.6 7.5 10 4.3-1.4 7.5-5.4 7.5-10v-6z" fill="currentColor"/><rect x="9" y="10.5" width="6" height="5" rx="1" fill="#000"/><path d="M10 10.5V9a2 2 0 0 1 4 0v1.5" fill="none" stroke="#000" stroke-width="1.6"/></svg>`,
  laptop: `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 6.5A1.5 1.5 0 0 1 5.5 5h13A1.5 1.5 0 0 1 20 6.5V16H4z" fill="none" stroke="currentColor" stroke-width="1.8"/><path d="M2 18h20" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>`,
  cloud: `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M7 18h10.5a4 4 0 0 0 .4-7.98A6 6 0 0 0 6.2 9.6 4.2 4.2 0 0 0 7 18z" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round"/></svg>`,
  check: `<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="10" fill="currentColor"/><path d="m7.5 12.5 3 3 6-6.5" fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>`,
  q: `<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="10" fill="currentColor"/><path d="M9.6 9.3a2.5 2.5 0 1 1 3.4 2.3c-.7.3-1 .8-1 1.5v.4" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round"/><circle cx="12" cy="16.9" r="1.2" fill="#fff"/></svg>`,
};

const chip = (id: string, s?: Source) => {
  const snippet = s?.kind === "note" ? s.text.slice(0, 40) : s?.kind === "photo" ? "board photo" : "";
  const undated = s?.kind === "photo" && !s.dateVisible ? `<em>undated</em>` : "";
  return `<button class="chip" data-source="${esc(id)}"><b>${esc(id)}</b>${snippet ? `<span>${esc(snippet)}</span>` : ""}${undated}<i aria-hidden="true">↗</i></button>`;
};

function routeMark(src: string) {
  const local = src === "on_device";
  return `<span class="mark ${local ? "device" : "cloud"}" title="inferenceSource: ${esc(src)}">${local ? icon.laptop : icon.cloud}${
    local ? "On this device" : "Gemini · cloud"
  }<code>${esc(src)}</code></span>`;
}

function routeMeter(lastRoute?: Route) {
  const last = lastRoute?.source;
  const ready = localModel === "available";
  const localSub =
    localModel === "checking" ? "Checking…" : ready
        ? "Gemini Nano · ready"
        : localModel === "unavailable"
          ? "No local model"
          : localModel === "downloading"
            ? "Gemini Nano · downloading"
            : "Gemini Nano · not downloaded";
  const side = last === "on_device" ? "left" : last ? "right" : "";
  const status = !ready
    ? localModel === "unavailable"
      ? "No model on this device · questions go to Gemini"
      : "Local model not ready yet · questions go to Gemini"
    : "Questions run in this browser first · Gemini when it can't";
  return `<div class="meter" id="route-meter">
    <div class="ep ${last === "on_device" ? "on" : ""} ${ready ? "" : "dim"} device">${icon.laptop}<div><b>This browser</b><small>${localSub}</small></div></div>
    <div class="track">${side ? `<span class="dot ${side} ${browserRoutes.length !== animatedRoutes ? "go" : ""}"></span>` : ""}</div>
    <div class="ep ${last && last !== "on_device" ? "on" : ""} cloud right">${icon.cloud}<div><b>Gemini</b><small>Cloud</small></div></div>
    <p class="meter-status">${
      ask.state === "asking" || update.state === "writing"
        ? `<span class="spin"></span>${ask.state === "asking" ? "Asking…" : "Writing the owner update…"}`
        : esc(lastRoute ? lastRoute.reason : status)
    }</p>
  </div>`;
}

function render() {
  if (!rev) {
    app.innerHTML = `<div class="shell">${topbar()}<main class="empty">
      ${
        loadError && !/no published revision/i.test(loadError)
          ? `<p class="notice err">${esc(loadError)}</p>`
          : `<span class="knot big"></span><h1>Waiting for ${SUPER}'s log</h1>
             <p class="muted">${loadError ? `Today's log for Bay B appears here the moment it's published from the iPhone.` : "Opening the record…"}</p>`
      }</main></div>`;
    return;
  }
  const byId = new Map(rev.sources.map((s) => [s.id, s]));
  const state = causeState(rev.cause, rev.reported);
  const openReq = requests.find((r) => r.status === "open");
  const answeredReq = requests.find((r) => r.status === "answered" && r.answeredInRevision === rev!.number);
  const photo = rev.sources.find((s) => s.kind === "photo");
  const answer = ask.state === "done" && ask.forRevision === rev.number ? ask.result : undefined;
  const ownerDone = update.state === "done" && update.forRevision === rev.number ? update.result : undefined;
  const fresh = Date.now() < freshUntil;
  const hadFocus = document.activeElement?.id === "q";
  const published = rev.publishedAt?.toDate?.();
  const when = published ? published.toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }) : "";

  const gapTitle = state === "unknown" ? "Unknown" : state === "not_verified" ? "Not verified" : esc(causeLabel(rev.cause, rev.reported));
  const gapText =
    state === "unknown"
      ? "No note or photo says why. It stays Unknown until a source does."
      : state === "not_verified"
        ? "Someone reported a reason. Nobody on site saw it, so it isn't the cause of record."
        : "Confirmed against its source at review.";

  app.innerHTML = `
  <div class="shell">
    ${topbar()}
    <main class="layout">
      <article class="doc">
        <p class="eyebrow"><span class="knot"></span>${PROJECT}</p>
        <h1>${esc(rev.title.replace(/\s*\(test seed\)/i, "").replace(" — ", " · "))}</h1>
        <p class="byline">Daily log · revision ${rev.number} · approved by ${SUPER}${when ? ` at ${esc(when)}` : ""}</p>
        ${fresh ? `<div class="notice fresh" id="fresh">${icon.check}<span>Revision ${rev.number} just arrived from ${SUPER}'s iPhone</span></div>` : ""}
        ${answeredReq ? `<div class="notice ok">${icon.check}<span>Revision ${rev.number} answers your request: ${esc(answeredReq.ask)}</span></div>` : ""}

        <section class="thread" aria-label="Today's thread">
          <p class="label">Today's thread · ${rev.entries.length} events</p>
          <ol>
            ${rev.entries
              .map(
                (e, i) => `<li class="${i === rev!.entries.length - 1 ? "into-gap" : ""}"><span class="t">${esc(e.time)}</span>
                <p class="entry">${esc(e.text)}</p>
                <div class="chips">${e.sources.map((id) => chip(id, byId.get(id))).join("")}</div></li>`,
              )
              .join("")}
            <li class="gap ${state}">
              <div class="gap-card">
                <p class="label">Why the crew waited</p>
                <p class="gap-title">${gapTitle}</p>
                <p class="muted">${gapText}</p>
                ${rev.reported
                  .map((r) => `<div class="reported"><p><strong>Supplier reported:</strong> ${esc(r.text)}</p>${chip(r.source, byId.get(r.source))}</div>`)
                  .join("")}
              </div>
            </li>
          </ol>
        </section>

        ${
          photo && photo.kind === "photo"
            ? `<section class="photo">
            ${photo.imageJpegBase64 ? `<button class="ph" data-source="${esc(photo.id)}"><img alt="Site board photo ${esc(photo.id)}" src="data:image/jpeg;base64,${photo.imageJpegBase64}"></button>` : ""}
            <div><p class="label">Board photo · ${esc(photo.id)}</p>
            <p class="entry">“${esc(photo.boardText)}”</p>
            <p class="muted">${photo.dateVisible ? `Date visible: ${esc(photo.dateVisible)}` : "No date on the board: recorded as its wording, not when it applied."}</p></div>
          </section>`
            : ""
        }

        <section class="checks">
          <p class="label">Checks in this revision</p>
          <ul>
            <li>${icon.check}${rev.checks.notesLinked} / ${rev.checks.notesTotal} notes open from the record</li>
            ${rev.checks.photosTotal > 0 ? `<li>${icon.check}Board photo opens · undated</li>` : ""}
            <li>${icon.check}${rev.checks.unresolvedIds} source IDs that didn't resolve</li>
          </ul>
        </section>
      </article>

      <aside class="rail">
        <section class="ask" id="ask-card">
          <p class="label">Ask the record</p>
          <form class="askbox" id="ask-form">
            <input id="q" value="${esc(question)}" autocomplete="off" aria-label="Your question" placeholder="Ask about today's log" />
            <button class="send" id="ask" aria-label="Ask" ${ask.state === "asking" ? "disabled" : ""}>${ask.state === "asking" ? `<span class="spin light"></span>` : "↑"}</button>
          </form>
          <div class="suggest">${SUGGESTIONS.map((q) => `<button class="sug" data-q="${esc(q)}">${esc(q)}</button>`).join("")}</div>
          ${
            answer
              ? `<div class="answer halo-${answer.route.source === "on_device" ? "device" : "cloud"}" id="answer">
                <div class="ask-head"><p class="asked">${esc(answer.question)}</p>${routeLine(answer.route)}</div>
                ${answer.answer.supported
                  .map((s) => `<div class="sup"><p>${icon.check}<span>${esc(s.text)}</span></p><div class="chips">${s.sources.map((id) => chip(id, byId.get(id))).join("")}</div></div>`)
                  .join("")}
                ${answer.answer.unknown
                  .map(
                    (u) => `<div class="unk"><p>${icon.q}<span>Unknown: ${esc(u)}</span></p>
                    ${
                      openReq
                        ? `<p class="sent">Request sent to ${SUPER}: ${esc(openReq.ask)}</p>`
                        : state !== "confirmed"
                          ? `<button class="secondary" id="request">Ask ${SUPER.split(" ")[0]} for a source</button>`
                          : ""
                    }</div>`,
                  )
                  .join("")}
              </div>`
              : ""
          }
          ${ask.state === "asking" ? `<div class="skeleton" aria-label="Asking"><i></i><i></i><i></i></div>` : ""}
          ${ask.state === "error" ? `<p class="notice err">${esc(ask.error || "The question failed.")} Try again.</p>` : ""}
        </section>
        <section class="ask owner" id="owner-card">
          <div class="ask-head"><p class="label">Owner update</p>${ownerDone ? routeLine(ownerDone.route) : ""}</div>
          ${
            ownerDone
              ? `<p class="instead"><span class="label">Instead of yesterday's line</span><s>Delivery delayed — supplier caused it</s></p>
                 <blockquote class="update halo-${ownerDone.route.source === "on_device" ? "device" : "cloud"}" id="owner-text">${linkIds(ownerDone.text, byId)}</blockquote>
                 <button class="ghost" id="copy">Copy for the owner</button>`
              : `<p class="muted small">A short update for the building owner, written from the approved record only.</p>
                 <button class="ghost" id="update" ${update.state === "writing" ? "disabled" : ""}>${update.state === "writing" ? "Writing…" : "Draft owner update"}</button>
                 ${update.state === "error" ? `<p class="notice err">${esc(update.error || "The update failed.")}</p>` : ""}`
          }
        </section>
        ${routesToday(rev)}
        <p class="built">Built with Firebase AI Logic · hybrid inference</p>
      </aside>
    </main>
  </div>
  <dialog id="sheet"></dialog>`;

  const q = app.querySelector<HTMLInputElement>("#q");
  q?.addEventListener("input", () => (question = q.value));
  if (hadFocus && q) {
    q.focus();
    q.setSelectionRange(q.value.length, q.value.length);
  }
  app.querySelector("#ask-form")?.addEventListener("submit", (e) => {
    e.preventDefault();
    onAsk();
  });
  app.querySelectorAll<HTMLButtonElement>("[data-q]").forEach((b) =>
    b.addEventListener("click", () => {
      question = b.dataset.q!;
      onAsk();
    }),
  );
  app.querySelector("#update")?.addEventListener("click", onUpdate);
  animatedRoutes = browserRoutes.length;
  app.querySelector("#copy")?.addEventListener("click", () => {
    if (ownerDone) navigator.clipboard?.writeText(ownerDone.text);
  });
  app.querySelector("#request")?.addEventListener("click", onRequest);
  app.querySelectorAll<HTMLButtonElement>("[data-source]").forEach((b) =>
    b.addEventListener("click", () => openSource(byId.get(b.dataset.source!))),
  );
}

function topbar() {
  return `<header class="topbar">
    <span class="brand"><span class="knot"></span>DayThread</span>
    ${routeDot()}
    <span class="crumb">${PROJECT} <span>/</span> Bay B</span>
    <span class="who"><span class="avatar">SO</span><span><b>${MANAGER}</b><small>Project manager</small></span></span>
  </header>`;
}

/** Where the last answer ran, read from the response: a small dot like the camera/mic indicator. Click for details. */
function routeDot() {
  const last = browserRoutes[browserRoutes.length - 1];
  const cls = !last ? "none" : last.source === "on_device" ? "device" : "cloud";
  const ready = localModel === "available";
  const local = localModel === "checking" ? "Checking this browser's model…" : ready ? "Gemini Nano is ready in this browser" : "No local model in this browser";
  return `<span class="rdot-wrap"><button class="rdot ${cls} ${ask.state === "asking" || update.state === "writing" ? "busy" : ""}" id="route-dot" popovertarget="route-details" aria-label="Where the AI ran"></button>
    <div popover id="route-details" class="route-details">
      ${
        last
          ? `<p class="rd-title ${cls}">${last.source === "on_device" ? icon.laptop : icon.cloud}${last.source === "on_device" ? "Ran in this browser" : "Ran on Gemini"}</p>
             <p>${esc(last.reason.replace(/^(Ran in this browser|Sent to Gemini) · /, ""))}</p>
             <p class="rd-label">From the response</p><p class="rd-mono">inferenceSource: ${esc(last.source)} · ${(last.ms / 1000).toFixed(1)} s</p>`
          : `<p class="rd-title">No AI answer yet</p><p>Questions run on this browser's model first, Gemini when there isn't one.</p>`
      }
      <p class="rd-foot">${esc(local)}</p>
    </div></span>`;
}

/** Apply a result and give the content it produced a soft halo in its route's colour. */
function commit(next: Mode, _reason: string, update: () => void) {
  mode = next;
  update();
  render();
  haloTarget = next;
}
let haloTarget: Mode | null = null;

function routeLine(r: Route) {
  const local = r.source === "on_device";
  return `<p class="rglyph ${local ? "device" : "cloud"}" title="inferenceSource: ${esc(r.source)} · ${(r.ms / 1000).toFixed(1)} s">${local ? icon.laptop : icon.cloud}</p>`;
}

/** Source IDs in brackets become chips that open the original. */
function linkIds(text: string, byId: Map<string, Source>) {
  return esc(text).replace(/\[([A-Z]\d+(?:,\s*[A-Z]\d+)*)\]/g, (_, ids: string) =>
    ids
      .split(/,\s*/)
      .map((id) => (byId.has(id) ? chip(id) : `[${id}]`))
      .join(""),
  );
}

/** Where every AI call of the day ran: the iPhone's routes from the revision, this browser's from this visit. */
function routesToday(r: Revision) {
  const phoneLocal = r.routes.filter((x) => x.model === "apple-foundation-models-system-language-model").length;
  const phoneCloud = r.routes.length - phoneLocal;
  const webLocal = browserRoutes.filter((x) => x.source === "on_device").length;
  const webCloud = browserRoutes.length - webLocal;
  const cell = (n: number, label: string, cls: string) => `<div class="cell ${cls}"><b>${n}</b><small>${label}</small></div>`;
  return `<section class="today" id="routes-today">
    <p class="label">Where the AI ran today</p>
    <div class="grid">
      ${cell(phoneLocal, "on Dana's iPhone", "device")}
      ${cell(phoneCloud, "iPhone → Gemini", "cloud")}
      ${cell(webLocal, "in this browser", "device")}
      ${cell(webCloud, "browser → Gemini", "cloud")}
    </div>
  </section>`;
}

async function onUpdate() {
  if (!rev) return;
  update = { state: "writing" };
  render();
  try {
    const result = await ownerUpdate(rev.entries, rev.reported, causeLabel(rev.cause, rev.reported), rev.sources);
    const forRevision = rev.number;
    commit(result.route.source === "on_device" ? "private" : "cloud", result.route.reason.replace(/^(Ran in this browser|Sent to Gemini) · /, ""), () => {
      browserRoutes.push(result.route);
      update = { state: "done", result, forRevision };
    });
    return;
  } catch (e) {
    update = { state: "error", error: e instanceof Error ? e.message : String(e) };
  }
  render();
}

async function onAsk() {
  if (!rev || !question.trim()) return;
  ask = { state: "asking" };
  render();
  try {
    const result = await askQuestion(
      question.trim(),
      rev.entries,
      rev.reported,
      causeLabel(rev.cause, rev.reported),
      rev.sources,
      localModel === "available",
    );
    const forRevision = rev.number;
    commit(result.route.source === "on_device" ? "private" : "cloud", result.route.reason.replace(/^(Ran in this browser|Sent to Gemini) · /, ""), () => {
      browserRoutes.push(result.route);
      ask = { state: "done", result, forRevision };
    });
    return;
  } catch (e) {
    ask = { state: "error", error: e instanceof Error ? e.message : String(e) };
  }
  render();
}

async function onRequest() {
  await askForSource(recordId, "cause", "supplier's confirmation");
}

function openSource(s?: Source) {
  const sheet = app.querySelector<HTMLDialogElement>("#sheet");
  if (!s || !sheet) return;
  const route = s.kind === "photo" && s.route && !/seed/i.test(s.route) ? s.route : "";
  sheet.innerHTML = `
    <p class="label">${s.kind === "note" ? "Original note" : "Original photo"} · ${esc(s.id)}</p>
    ${
      s.kind === "note"
        ? `<p class="t big">${esc(s.time)}</p><p class="original">${esc(s.text)}</p><p class="muted small">Typed by ${SUPER} on site · unchanged</p>`
        : `${s.imageJpegBase64 ? `<img alt="Site board photo" src="data:image/jpeg;base64,${s.imageJpegBase64}">` : ""}
           <p class="original">“${esc(s.boardText)}”</p>
           <p class="muted small">${s.dateVisible ? esc(s.dateVisible) : "No date on the board: recorded as its wording, not when it applied."}${route ? ` Read by <code>${esc(route)}</code>.` : ""}</p>`
    }
    <button class="ghost" id="close">Done</button>`;
  sheet.querySelector("#close")!.addEventListener("click", () => sheet.close());
  sheet.addEventListener("click", (e) => {
    if (e.target === sheet) sheet.close();
  });
  sheet.showModal();
}

async function checkLocalModel() {
  const LM = (globalThis as { LanguageModel?: { availability?: () => Promise<string> } }).LanguageModel;
  try {
    localModel = LM?.availability ? ((await LM.availability()) as typeof localModel) : "unavailable";
  } catch {
    localModel = "unavailable";
  }
  render();
}

if (new URLSearchParams(location.search).get("seed") === "1") {
  seedTestRecord(recordId).catch((e) => {
    loadError = e instanceof Error ? e.message : String(e);
    render();
  });
}

watchRecord(
  recordId,
  (r) => {
    if (rev && r.number > rev.number) {
      freshUntil = Date.now() + 8000;
      setTimeout(render, 8100);
    }
    rev = r;
    loadError = null;
    render();
  },
  (e) => {
    loadError = e.message;
    render();
  },
);
watchRequests(recordId, (r) => {
  requests = r;
  render();
});
render();
checkLocalModel();
