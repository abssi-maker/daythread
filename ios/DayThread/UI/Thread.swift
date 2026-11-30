import DayThreadCore
import SwiftUI

/// The day's thread: a fine line that stitches each entry to the note that proves it and frays where nothing does.
/// It draws itself when a draft arrives; entries follow it in, one by one.
struct ThreadView: View {
  let entries: [Entry]
  let sources: [Source]
  let cause: CauseState
  let causeText: String
  let reported: [Reported]
  let rejected: [String]
  let request: String?
  let result: AIResult?
  let open: (String) -> Void

  @State private var drawn: CGFloat = 0
  @State private var shown = 0
  @State private var glow = 0.0

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(entries.enumerated()), id: \.element) { i, e in
        EntryRow(entry: e, source: { id in sources.first { $0.id == id } }, glow: glow, onDevice: result?.onDevice ?? true,
                 open: open)
          .opacity(i < shown ? 1 : 0)
          .offset(y: i < shown ? 0 : 10)
      }
      UnknownRow(state: cause, text: causeText, reported: reported, sources: sources, rejected: rejected, request: request,
                 open: open)
        .opacity(shown >= entries.count ? 1 : 0)
    }
    .padding(.leading, 26)
    .background(alignment: .topLeading) { thread }
    .onAppear { play(animated: false) }
    .onChange(of: result?.id) { _, _ in play(animated: true) }
    .accessibilityIdentifier("thread")
  }

  /// The line on the left: solid where sourced, then a frayed tip for the Unknown.
  private var thread: some View {
    GeometryReader { geo in
      let h = geo.size.height
      ZStack(alignment: .topLeading) {
        Path { p in
          p.move(to: CGPoint(x: 7, y: 10))
          p.addLine(to: CGPoint(x: 7, y: max(10, h - 120)))
        }
        .trim(from: 0, to: drawn)
        .stroke(Theme.thread, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        Fray()
          .stroke(Theme.thread.opacity(0.7), style: StrokeStyle(lineWidth: 1, lineCap: .round))
          .frame(width: 22, height: 34)
          .offset(x: -4, y: max(10, h - 120))
          .opacity(drawn >= 0.99 ? 1 : 0)
      }
    }
    .allowsHitTesting(false)
  }

  private func play(animated: Bool) {
    guard animated else { drawn = 1; shown = entries.count + 1; return }
    drawn = 0; shown = 0; glow = 1
    withAnimation(.easeInOut(duration: 0.9)) { drawn = 1 }
    for i in 0...entries.count {
      withAnimation(.spring(response: 0.45, dampingFraction: 0.85).delay(0.15 + Double(i) * 0.18)) { shown = i + 1 }
    }
    withAnimation(.easeOut(duration: 2.6).delay(0.8)) { glow = 0 }
  }
}

/// Loose strands at the end of the thread.
struct Fray: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    let top = CGPoint(x: 14, y: 0)
    for (dx, dy) in [(-12.0, 1.0), (-6.0, 0.92), (0.0, 1.0), (5.0, 0.85), (11.0, 0.95)] {
      p.move(to: top)
      p.addQuadCurve(to: CGPoint(x: 14 + dx, y: r.height * dy), control: CGPoint(x: 14 + dx * 0.2, y: r.height * 0.5))
    }
    return p
  }
}

struct EntryRow: View {
  let entry: Entry
  let source: (String) -> Source?
  let glow: Double
  let onDevice: Bool
  let open: (String) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(entry.text)
        .font(.title3.weight(.bold))
        .foregroundStyle(Theme.ink)
        .background {
          // Apple Intelligence-style glow on what the model just wrote (blue when Gemini wrote it).
          LinearGradient(colors: onDevice ? Theme.glow : [.blue, .cyan, .blue], startPoint: .leading, endPoint: .trailing)
            .blur(radius: 14)
            .opacity(0.55 * glow)
            .padding(-6)
        }
        .fixedSize(horizontal: false, vertical: true)
      Text("\(entry.time) · \(Config.area)").font(.subheadline).foregroundStyle(Theme.ink2)
      ForEach(entry.sources, id: \.self) { id in
        NoteLink(id: id, source: source(id), open: open)
      }
    }
    .padding(.vertical, 12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .overlay(alignment: .topLeading) {
      // the knot on the thread
      Circle().fill(Theme.thread).frame(width: 7, height: 7).offset(x: -22.5, y: 21)
    }
  }
}

/// The stitch from an entry to its proof: an outlined ID and the original note's words.
struct NoteLink: View {
  let id: String
  let source: Source?
  let open: (String) -> Void

  var body: some View {
    Button { open(id) } label: {
      HStack(spacing: 8) {
        Text(id)
          .font(.footnote.weight(.semibold).monospaced())
          .padding(.horizontal, 7).padding(.vertical, 2)
          .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.ink2.opacity(0.6), lineWidth: 1))
        Text(label).font(.subheadline).foregroundStyle(Theme.ink2).lineLimit(1)
      }
      .foregroundStyle(Theme.ink)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .overlay(alignment: .leading) {
      // the stitch: a short curve from the thread to the note
      Path { p in
        p.move(to: CGPoint(x: -26, y: -18))
        p.addQuadCurve(to: CGPoint(x: -3, y: 10), control: CGPoint(x: -24, y: 8))
      }
      .stroke(Theme.thread.opacity(0.7), lineWidth: 1)
      .allowsHitTesting(false)
    }
    .accessibilityIdentifier("chip-\(id)")
  }

  private var label: String {
    guard let s = source else { return "" }
    switch s.kind {
    case .note: return "\(s.time ?? "")  \(s.text ?? "")"
    case .photo: return "Board photo · \(s.dateVisible ?? "no date")"
    }
  }
}

/// Where the thread frays: an open question, not a verdict. Nobody saw why the delivery ran late, so the log
/// doesn't say; it asks for a source instead.
struct UnknownRow: View {
  let state: CauseState
  let text: String
  let reported: [Reported]
  let sources: [Source]
  let rejected: [String]
  let request: String?
  let open: (String) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 8) {
        Image(systemName: state == .confirmed ? "checkmark.circle.fill" : "circle.dashed")
          .foregroundStyle(state == .confirmed ? Theme.device : Theme.ink2)
        Text(state == .confirmed ? "Cause confirmed" : "Open question").font(.subheadline.weight(.semibold))
          .foregroundStyle(Theme.ink2)
      }
      Text(state == .confirmed ? text : "Why did the delivery run late?")
        .font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
        .fixedSize(horizontal: false, vertical: true)
      Text(detail).font(.subheadline).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true)
      ForEach(reported, id: \.self) { r in
        VStack(alignment: .leading, spacing: 6) {
          Text("Supplier reported · not verified").font(.caption.weight(.semibold)).foregroundStyle(Theme.reported)
          Text(r.text).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
          NoteLink(id: r.source, source: sources.first { $0.id == r.source }, open: open)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.reportedBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
      }
      ForEach(rejected, id: \.self) { id in
        Label("\(id) checked at review: doesn't support a cause", systemImage: "xmark.circle")
          .font(.footnote).foregroundStyle(Theme.ink2)
          .accessibilityIdentifier("rejected-\(id)")
      }
      if let request {
        Label("\(Config.manager) asked for \(request)", systemImage: "envelope.badge")
          .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.brand)
          .accessibilityIdentifier("request-banner")
      }
    }
    .padding(.top, 26)
    .padding(.leading, 6)
    .accessibilityIdentifier("cause-row")
  }

  private var detail: String {
    switch state {
    case .unknown: return "No note records why, so the log doesn't say. Add a source when you have one."
    case .not_verified: return "Still open: nobody on site saw why. The supplier's word is recorded below."
    case .confirmed: return "Confirmed against its source at review."
    }
  }
}

/// The route of the last result, in the content where it's relevant: the Apple Intelligence mark for this iPhone,
/// a cloud for Gemini. Tap for the evidence.
struct RouteBadge2: View {
  let last: AIResult?
  let latency: Double?
  let reason: String?
  let online: Bool
  @State private var showing = false

  var body: some View {
    if let last {
      Button { showing = true } label: {
        HStack(spacing: 6) {
          if last.onDevice {
            Image(systemName: "apple.intelligence")
              .foregroundStyle(AngularGradient(colors: Theme.glow, center: .center))
            Text("On iPhone")
          } else {
            Image(systemName: "cloud").foregroundStyle(Theme.cloud)
            Text("Gemini")
          }
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(Theme.ink)
        .contentTransition(.symbolEffect(.replace))
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("route-badge")
      .popover(isPresented: $showing) {
        RouteDetails(last: last, latency: latency, reason: reason, online: online)
          .presentationCompactAdaptation(.popover)
      }
    }
  }
}
