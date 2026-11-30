import DayThreadCore
import SwiftUI

/// The original note or photo, unchanged.
struct SourceSheet: View {
  @EnvironmentObject private var store: RecordStore
  @Environment(\.dismiss) private var dismiss
  let sourceId: String

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      if let s = store.source(sourceId) {
        SectionLabel(text: s.kind == .note ? "Original note · \(s.id)" : "Original photo · \(s.id)")
        if s.kind == .note {
          Text(s.time ?? "").font(.system(.title3, design: .monospaced).weight(.semibold)).foregroundStyle(Theme.ink2)
          Text(s.text ?? "").font(.title.bold()).foregroundStyle(Theme.ink)
          Label("Typed by \(Config.superintendent) · unchanged", systemImage: "lock.fill")
            .font(.subheadline).foregroundStyle(Theme.ink2)
        } else {
          if let img = store.photoImage {
            Image(uiImage: img).resizable().scaledToFit()
              .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
          }
          Text("“\(s.boardText ?? "")”").font(.title3.bold())
          Text(s.dateVisible.map { "Date visible: \($0)" } ?? "No date on the board: recorded as its wording, not when it applied.")
            .font(.subheadline).foregroundStyle(Theme.ink2)
          if let route = s.route {
            Label("Read by \(route)", systemImage: "cloud").font(.system(.caption, design: .monospaced))
              .foregroundStyle(Theme.cloud)
          }
        }
      }
      Spacer()
      SecondaryButton(title: "Done") { dismiss() }
        .accessibilityIdentifier("source-close")
    }
    .padding(22)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Theme.bg)
    .presentationDetents([.medium, .large])
    .presentationDragIndicator(.visible)
  }
}
