import DayThreadCore
import SwiftUI

/// The route of one result, on the result itself: a small glyph in the route's colour. Tap shows the model id.
struct RouteMark: View {
  let result: AIResult
  @State private var expanded = false

  var body: some View {
    Button { withAnimation(.snappy) { expanded.toggle() } } label: {
      HStack(spacing: 5) {
        Image(systemName: result.onDevice ? "iphone" : "cloud").font(.caption2.weight(.semibold))
        if expanded {
          Text(result.modelVersion).font(.system(.caption2, design: .monospaced)).lineLimit(1)
        }
      }
      .foregroundStyle(result.onDevice ? Theme.device : Theme.cloud)
      .padding(6)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(result.onDevice ? "Written on this iPhone" : "Written by Gemini")
    .accessibilityIdentifier(result.onDevice ? "route-device" : "route-cloud")
  }
}

/// Older name kept for call sites.
typealias RouteBadge = RouteMark

// MARK: - Sources

/// A bead on the thread: the source's id and the first words of what was actually seen.
struct SourceChip: View {
  let id: String
  var source: Source?
  var undated = false
  let open: (String) -> Void

  var body: some View {
    Button { open(id) } label: {
      HStack(spacing: 6) {
        Text(id).font(.system(.caption, design: .monospaced).weight(.bold))
          .padding(.horizontal, 5).padding(.vertical, 1)
          .background(Theme.ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
        if let snippet { Text(snippet).font(.caption).lineLimit(1) }
        if undated { Text("undated").font(.caption.italic()).foregroundStyle(Theme.ink2) }
        Image(systemName: "arrow.up.forward").font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.ink2)
      }
      .padding(.horizontal, 8).padding(.vertical, 5)
      .foregroundStyle(Theme.ink)
      .background(Theme.sunken, in: Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("chip-\(id)")
  }

  private var snippet: String? {
    guard let s = source else { return nil }
    switch s.kind {
    case .note: return s.text.map { String($0.prefix(26)) }
    case .photo: return "board photo"
    }
  }
}

struct TimePill: View {
  let time: String
  var body: some View {
    Text(time).font(.system(.subheadline, design: .monospaced).weight(.semibold)).foregroundStyle(Theme.ink2)
  }
}

// MARK: - The thread

/// One event on the day's thread: solid line, a knot, the entry, its sources.
struct ThreadRow<Trailing: View>: View {
  let time: String
  let text: String
  var first = false
  var last = false
  var dashedBelow = false
  @ViewBuilder var trailing: Trailing

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      ZStack(alignment: .top) {
        VStack(spacing: 0) {
          VLine().stroke(Theme.ink.opacity(first ? 0 : 0.85), lineWidth: 2).frame(height: 10)
          VLine()
            .stroke(Theme.ink.opacity(last ? 0 : 0.85),
                    style: StrokeStyle(lineWidth: 2, dash: dashedBelow ? [3, 4] : []))
        }
        Circle().fill(Theme.surface).frame(width: 12, height: 12)
          .overlay(Circle().stroke(Theme.ink, lineWidth: 2.5))
          .padding(.top, 5)
      }
      .frame(width: 14)
      VStack(alignment: .leading, spacing: 6) {
        TimePill(time: time)
        Text(text).font(.headline).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
        trailing
      }
      .padding(.bottom, last ? 0 : 18)
      Spacer(minLength: 0)
    }
    .fixedSize(horizontal: false, vertical: true)
  }
}

/// Where the thread breaks: the cause nobody saw. Unknown is a deliberate state, not an error.
struct GapRow: View {
  let state: CauseState
  let text: String
  let reported: [Reported]
  let sources: [Source]
  var request: String?
  var rejected: [String] = []
  let open: (String) -> Void

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      VStack(spacing: 0) {
        VLine().stroke(color, style: StrokeStyle(lineWidth: 2, dash: [3, 4])).frame(height: 10)
        Image(systemName: state == .confirmed ? "checkmark.circle.fill" : "questionmark.circle.fill")
          .font(.system(size: 16, weight: .bold)).foregroundStyle(color)
      }
      .frame(width: 14)
      VStack(alignment: .leading, spacing: 8) {
        SectionLabel(text: "Why the crew waited", color: color)
        Text(headline).font(.title2.bold()).foregroundStyle(color)
          .contentTransition(.opacity)
        Text(detail).font(.subheadline).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true)
        ForEach(reported, id: \.self) { r in
          VStack(alignment: .leading, spacing: 6) {
            Text("**Supplier reported:** \(r.text)").font(.subheadline).foregroundStyle(Theme.ink)
            SourceChip(id: r.source, source: sources.first { $0.id == r.source }, open: open)
          }
          .padding(10)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(Theme.reportedBg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        ForEach(rejected, id: \.self) { id in
          HStack(spacing: 6) {
            Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.ink2)
            Text("\(id) checked at review: doesn't support the cause").font(.footnote.weight(.semibold))
              .foregroundStyle(Theme.ink2)
          }
          .accessibilityIdentifier("rejected-\(id)")
        }
        if let request {
          Label("Sam Okafor asked for \(request)", systemImage: "envelope.badge.fill")
            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.cloud)
            .accessibilityIdentifier("request-banner")
        }
      }
      .padding(14)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(bg, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
    .accessibilityIdentifier("cause-row")
  }

  private var color: Color { state == .unknown ? Theme.gap : state == .not_verified ? Theme.reported : Theme.device }
  private var bg: Color { state == .unknown ? Theme.gapBg : state == .not_verified ? Theme.reportedBg.opacity(0.5) : Theme.deviceBg }
  private var headline: String {
    switch state {
    case .unknown: return "Unknown"
    case .not_verified: return "Not verified"
    case .confirmed: return text
    }
  }
  private var detail: String {
    switch state {
    case .unknown: return "No note or photo says why. It stays Unknown until a source does."
    case .not_verified: return "What the supplier said is sourced. Why the crew waited is not: nobody on site saw it."
    case .confirmed: return "Confirmed against its source at review."
    }
  }
}

/// Kept for the review screen.
struct CauseCard: View {
  let state: CauseState
  let text: String
  let reported: [Reported]
  var sources: [Source] = []
  var rejected: [String] = []
  let open: (String) -> Void

  var body: some View {
    UnknownRow(state: state, text: text, reported: reported, sources: sources, rejected: rejected, request: nil, open: open)
  }
}
