import DayThreadCore
import SwiftUI

/// Route badge. Its text comes from response.rawResponse.modelVersion, never from a setting.
struct RouteBadge: View {
  let result: AIResult
  @State private var expanded = false

  var body: some View {
    Button { expanded.toggle() } label: {
      VStack(alignment: .leading, spacing: 4) {
        HStack(spacing: 8) {
          Image(systemName: result.onDevice ? "iphone" : "cloud")
          Text(result.onDevice ? "On device" : "Cloud").fontWeight(.semibold)
          Text(result.onDevice ? "Apple model via Firebase AI Logic" : "Gemini via Firebase AI Logic")
            .foregroundStyle(Theme.ink2).font(.subheadline)
          Spacer()
          Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.caption)
        }
        if expanded {
          Text(result.modelVersion).font(.system(.caption, design: .monospaced))
        }
      }
      .padding(.horizontal, 14).padding(.vertical, 10)
      .foregroundStyle(result.onDevice ? Theme.device : Theme.accent)
      .background(result.onDevice ? Theme.deviceBg : Theme.accentSoft, in: RoundedRectangle(cornerRadius: 14))
    }
    .buttonStyle(.plain)
  }
}

struct SourceChip: View {
  let id: String
  var undated = false
  let open: (String) -> Void

  var body: some View {
    Button { open(id) } label: {
      HStack(spacing: 4) {
        Text(id).fontWeight(.semibold)
        if undated { Text("· undated") }
        Image(systemName: "arrow.up.right.square").font(.caption)
      }
      .font(.subheadline)
      .padding(.horizontal, 10).padding(.vertical, 5)
      .foregroundStyle(Theme.accent)
      .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 10))
    }
    .buttonStyle(.plain)
  }
}

struct TimePill: View {
  let time: String
  var body: some View {
    Text(time).font(.body.monospacedDigit()).fontWeight(.semibold)
      .padding(.horizontal, 10).padding(.vertical, 4)
      .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 10))
  }
}

struct CauseCard: View {
  let state: CauseState
  let text: String
  let reported: [Reported]
  let open: (String) -> Void

  var body: some View {
    Card(fill: state == .unknown ? Theme.unknownBg : state == .not_verified ? Theme.reportedBg : Theme.deviceBg,
         border: false) {
      HStack(alignment: .top, spacing: 12) {
        Image(systemName: state == .confirmed ? "checkmark.seal" : "exclamationmark.triangle")
          .font(.title2)
        VStack(alignment: .leading, spacing: 8) {
          Text(text).font(.title3.bold())
          ForEach(reported, id: \.self) { r in
            HStack(alignment: .firstTextBaseline) {
              Text("**Supplier reported:** \(r.text)")
              SourceChip(id: r.source, open: open)
            }
          }
        }
      }
      .foregroundStyle(state == .unknown ? Theme.unknown : state == .not_verified ? Theme.reported : Theme.device)
    }
  }
}

struct DemoPill: View {
  var body: some View {
    Text("Fictional demo data").font(.footnote)
      .padding(.horizontal, 12).padding(.vertical, 4)
      .background(Theme.demoBg, in: Capsule())
  }
}
