import DayThreadCore
import SwiftUI

/// The original note or photo, unchanged.
struct SourceSheet: View {
  @EnvironmentObject private var store: RecordStore
  @Environment(\.dismiss) private var dismiss
  let sourceId: String

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      if let s = store.source(sourceId) {
        SectionLabel(text: s.kind == .note ? "Original note · \(s.id)" : "Original photo · \(s.id)")
        if s.kind == .note {
          Text("\(s.time ?? "") \(s.text ?? "")").font(.title2.bold())
          Text("Unchanged, as typed.").foregroundStyle(Theme.ink2)
        } else {
          if let img = store.photoImage {
            Image(uiImage: img).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 12))
          }
          Text("“\(s.boardText ?? "")”").font(.title3.bold())
          Text(s.dateVisible.map { "Date visible: \($0)" } ?? "Undated: records the board's wording, not when it applied.")
            .foregroundStyle(Theme.ink2)
          Text("Read by \(s.route ?? "")").font(.system(.caption, design: .monospaced)).foregroundStyle(Theme.ink2)
        }
      }
      Spacer()
      PrimaryButton(title: "Close") { dismiss() }
    }
    .padding(20)
    .background(Theme.bg)
    .presentationDetents([.medium, .large])
  }
}
