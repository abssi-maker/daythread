import DayThreadCore
import SwiftUI

/// What changed between revisions, the measured link checks, and the route each AI call actually took.
struct HistoryView: View {
  @EnvironmentObject private var store: RecordStore

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        VStack(alignment: .leading, spacing: 4) {
          SectionLabel(text: Config.project)
          Text("\(Config.area) · \(Config.day)").font(.title.bold()).foregroundStyle(Theme.ink)
          Text("Record history").font(.subheadline).foregroundStyle(Theme.ink2)
        }
        if !store.routes.isEmpty {
          let local = store.routes.filter { isOnDevice(modelVersion: $0.model) }.count
          Card {
            SectionLabel(text: "Where the AI ran today")
            HStack(spacing: 10) {
              tally(local, "on this iPhone", "iphone", Theme.device, Theme.deviceBg)
              tally(store.routes.count - local, "via Gemini", "cloud", Theme.cloud, Theme.cloudBg)
            }
          }
          .accessibilityIdentifier("routes-today")
        }
        if store.revisions.isEmpty {
          ContentUnavailableView("No revision yet", systemImage: "clock.arrow.circlepath",
                                 description: Text("Published revisions appear here with their checks and routes."))
        }
        ForEach(store.revisions.reversed()) { rev in
          Card {
            HStack {
              Text("Revision \(rev.number)").font(.title3.bold())
              Spacer()
              if rev.answeredRequest {
                Label("Answers \(Config.manager)", systemImage: "envelope.open.fill")
                  .font(.caption.weight(.semibold)).foregroundStyle(Theme.cloud)
              }
            }
            check("\(rev.checks.notesLinked) / \(rev.checks.notesTotal) notes open from the record",
                  ok: rev.checks.notesLinked == rev.checks.notesTotal)
            if rev.checks.photosTotal > 0 { check("Board photo opens · undated", ok: true) }
            check("\(rev.checks.unresolvedIds) source IDs that didn't resolve", ok: rev.checks.unresolvedIds == 0)
            ForEach(rev.reported, id: \.self) { r in check("Supplier report attributed to \(r.source)", ok: true) }
            Text(rev.causeText.contains("confirmed") ? rev.causeText
                 : (rev.reported.isEmpty ? "Open question: why the delivery ran late" : "Open question · supplier's word recorded, not verified"))
              .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
            Divider().padding(.vertical, 2)
            SectionLabel(text: "Routes, read from each response")
            ForEach(Array(rev.routes.enumerated()), id: \.offset) { _, route in
              let local = isOnDevice(modelVersion: route.model)
              HStack(spacing: 8) {
                Text(route.task.capitalized).font(.subheadline).frame(width: 74, alignment: .leading)
                Label(local ? "iPhone" : "Gemini", systemImage: local ? "iphone" : "cloud")
                  .font(.caption.weight(.semibold))
                  .padding(.horizontal, 8).padding(.vertical, 3)
                  .foregroundStyle(local ? Theme.device : Theme.cloud)
                  .background(local ? Theme.deviceBg : Theme.cloudBg, in: Capsule())
                Text(route.model).font(.system(.caption2, design: .monospaced)).foregroundStyle(Theme.ink2).lineLimit(1)
              }
            }
          }
          .accessibilityIdentifier("revision-\(rev.number)")
        }
      }
      .padding(18)
    }
    .background(Theme.bg)
    .navigationTitle("History")
    .navigationBarTitleDisplayMode(.inline)
  }

  private func tally(_ n: Int, _ label: String, _ icon: String, _ fg: Color, _ bg: Color) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text("\(n)").font(.system(.title, design: .rounded).weight(.bold)).contentTransition(.numericText())
      Label(label, systemImage: icon).font(.caption.weight(.semibold))
    }
    .foregroundStyle(fg)
    .padding(12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(bg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
  }

  private func check(_ text: String, ok: Bool) -> some View {
    Label { Text(text).font(.subheadline) } icon: {
      Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
        .foregroundStyle(ok ? Theme.device : Theme.gap)
    }
  }
}
