import "./style.css";
import { askQuestion, type AskResult } from "./ai";
import { askForSource, seedTestRecord, watchRecord, watchRequests, type Revision, type SourceRequest } from "./record";
import { causeLabel, causeState, FIXED_QUESTION, type Source } from "./rules";

const recordId = new URLSearchParams(location.search).get("r") || "bay-b-tuesday";
const app = document.querySelector<HTMLDivElement>("#app")!;

let rev: Revision | null = null;
let requests: SourceRequest[] = [];
let ask: { state: "idle" | "asking" | "done" | "error"; result?: AskResult; error?: string; forRevision?: number } = {
  state: "idle",
};

const esc = (s: string) =>
  s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);

const chip = (id: string, s?: Source) =>
  `<button class="chip" data-source="${esc(id)}">${esc(id)}${s?.kind === "photo" && !s.dateVisible ? " · undated" : ""} <span aria-hidden="true">↗</span></button>`;

function badge(src: string) {
  const local = src === "on_device";
  return `<span class="badge ${local ? "device" : "cloud"}">${local ? "On device" : "Cloud"} · <code>inferenceSource: ${esc(src)}</code></span>`;
}

function render() {
  if (!rev) {
    app.innerHTML = `<main class="page"><p class="muted">Loading the record…</p></main>`;
    return;
  }
  const byId = new Map(rev.sources.map((s) => [s.id, s]));
  const state = causeState(rev.cause, rev.reported);
  const openReq = requests.find((r) => r.status === "open");
  const answeredReq = requests.find((r) => r.status === "answered" && r.answeredInRevision === rev!.number);
  const photo = rev.sources.find((s) => s.kind === "photo");
  const answer = ask.state === "done" && ask.forRevision === rev.number ? ask.result : undefined;

  app.innerHTML = `
  <main class="page">
    <header class="top">
      <span class="brand">DayThread</span>
      <span class="pill demo">Fictional demo data</span>
    </header>
    <p class="label">Manager's record</p>
    <h1>${esc(rev.title)}</h1>
    <p class="muted">Revision ${rev.number} · ${rev.seeded ? "test seed written by this browser" : "approved by the superintendent"}</p>
    ${rev.seeded ? `<div class="notice">Test record: seeded from the browser to check the setup, not published by the iPhone.</div>` : ""}

    ${answeredReq ? `<div class="notice ok">Request answered in revision ${rev.number}: ${esc(answeredReq.ask)}</div>` : ""}

    <section class="cause ${state}">
      <p class="cause-title">${esc(causeLabel(rev.cause, rev.reported))}</p>
      ${rev.reported
        .map((r) => `<p class="reported"><strong>Supplier reported:</strong> ${esc(r.text)} ${chip(r.source, byId.get(r.source))}</p>`)
        .join("")}
    </section>

    <section>
      <div class="row-head"><h2>Timeline</h2><span class="muted">${rev.entries.length} events</span></div>
      <ol class="timeline">
        ${rev.entries
          .map(
            (e) => `<li><span class="time">${esc(e.time)}</span><div><p class="entry">${esc(e.text)}</p>
            <div class="chips">${e.sources.map((id) => chip(id, byId.get(id))).join("")}</div></div></li>`,
          )
          .join("")}
      </ol>
    </section>

    ${
      photo && photo.kind === "photo"
        ? `<section class="card photo">
        ${photo.imageJpegBase64 ? `<img alt="Staged site board photo ${esc(photo.id)}" src="data:image/jpeg;base64,${photo.imageJpegBase64}">` : ""}
        <div><p class="entry">Board reads: “${esc(photo.boardText)}”</p>
        <p class="muted">${photo.dateVisible ? `Date visible: ${esc(photo.dateVisible)}` : "No date or time visible. Records the board's wording, not when it applied."}</p>
        ${chip(photo.id, photo)}</div></section>`
        : ""
    }

    <section class="card ask">
      <p class="label">Ask the record</p>
      <p class="question">${esc(FIXED_QUESTION)}</p>
      ${
        answer
          ? `<div class="answer">
            ${badge(answer.inferenceSource)}
            ${answer.answer.supported
              .map((s) => `<p><strong>Supported:</strong> ${esc(s.text)}</p><div class="chips">${s.sources.map((id) => chip(id, byId.get(id))).join("")}</div>`)
              .join("")}
            ${answer.answer.unknown
              .map(
                (u) => `<p class="unknown-line"><strong>Unknown:</strong> ${esc(u)}</p>
                ${
                  openReq
                    ? `<p class="notice">Request sent: ${esc(openReq.ask)}</p>`
                    : state !== "confirmed"
                      ? `<button class="secondary" id="request">Ask for a source</button>`
                      : ""
                }`,
              )
              .join("")}
          </div>`
          : `<button class="primary" id="ask" ${ask.state === "asking" ? "disabled" : ""}>${ask.state === "asking" ? "Asking…" : "Ask"}</button>
             ${ask.state === "error" ? `<p class="notice err">${esc(ask.error || "The question failed.")} Try again.</p>` : ""}`
      }
    </section>

    <footer class="muted small">Demo data: fictional job and people, staged photo. Built with Firebase AI Logic.</footer>
  </main>
  <dialog id="sheet"></dialog>`;

  app.querySelector("#ask")?.addEventListener("click", onAsk);
  app.querySelector("#request")?.addEventListener("click", onRequest);
  app.querySelectorAll<HTMLButtonElement>("[data-source]").forEach((b) =>
    b.addEventListener("click", () => openSource(byId.get(b.dataset.source!))),
  );
}

async function onAsk() {
  if (!rev) return;
  ask = { state: "asking" };
  render();
  try {
    const result = await askQuestion(rev.entries, rev.reported, causeLabel(rev.cause, rev.reported), rev.sources);
    ask = { state: "done", result, forRevision: rev.number };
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
  sheet.innerHTML = `
    <p class="label">${s.kind === "note" ? "Original note" : "Original photo"} · ${esc(s.id)}</p>
    ${
      s.kind === "note"
        ? `<p class="original">${esc(s.time)} ${esc(s.text)}</p><p class="muted small">Unchanged, as typed.</p>`
        : `${s.imageJpegBase64 ? `<img alt="Staged site board photo" src="data:image/jpeg;base64,${s.imageJpegBase64}">` : ""}
           <p class="original">“${esc(s.boardText)}”</p>
           <p class="muted small">${s.dateVisible ? esc(s.dateVisible) : "Undated: records the board's wording, not when it applied."} Read by <code>${esc(s.route)}</code>.</p>`
    }
    <button class="primary" id="close">Close</button>`;
  sheet.querySelector("#close")!.addEventListener("click", () => sheet.close());
  sheet.showModal();
}

if (new URLSearchParams(location.search).get("seed") === "1") {
  seedTestRecord(recordId).catch((e) => {
    app.innerHTML = `<main class="page"><p class="notice err">Seeding failed: ${esc(e instanceof Error ? e.message : String(e))}</p></main>`;
  });
}

watchRecord(
  recordId,
  (r) => {
    rev = r;
    render();
  },
  (e) => {
    app.innerHTML = `<main class="page"><p class="notice err">${esc(e.message)}</p></main>`;
  },
);
watchRequests(recordId, (r) => {
  requests = r;
  render();
});
render();
