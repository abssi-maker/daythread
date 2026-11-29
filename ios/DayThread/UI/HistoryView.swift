import DayThreadCore
import SwiftUI

/// What changed between revisions, the measured link checks, and the route each AI call actually took.
struct HistoryView: View {
  @EnvironmentObject private var store: RecordStore

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        HStack { SectionLabel(text: "Record history"); Spacer(); DemoPill() }
        Text(Config.recordTitle).font(.title.bold())
        if store.revisions.isEmpty {
          Text("No revision published yet.").foregroundStyle(Theme.ink2)
        }
        ForEach(store.revisions) { rev in
          Card {
            Text("Revision \(rev.number)").font(.headline)
            Text("\(rev.checks.notesLinked) / \(rev.checks.notesTotal) notes open from the record")
            if rev.checks.photosTotal > 0 { Text("Photo opens · undated") }
            Text("Source IDs that didn't resolve: \(rev.checks.unresolvedIds)")
            ForEach(rev.reported, id: \.self) { r in Text("Supplier reported (\(r.source)), attributed") }
            Text(rev.causeText).fontWeight(.semibold)
            if rev.answeredRequest { Text("Manager's request answered").foregroundStyle(Theme.device) }
            Divider()
            SectionLabel(text: "Routes, read from each response")
            ForEach(Array(rev.routes.enumerated()), id: \.offset) { _, route in
              HStack {
                Text(route.task.capitalized).frame(width: 80, alignment: .leading)
                Text(isOnDevice(modelVersion: route.model) ? "On device" : "Cloud")
                  .foregroundStyle(isOnDevice(modelVersion: route.model) ? Theme.device : Theme.accent)
                Text(route.model).font(.system(.caption, design: .monospaced)).foregroundStyle(Theme.ink2)
              }
            }
          }
        }
      }
      .padding(16)
    }
    .background(Theme.bg)
    .navigationTitle("History")
    .navigationBarTitleDisplayMode(.inline)
  }
}
