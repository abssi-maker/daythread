import DayThreadCore
import SwiftUI

/// A person checks each entry against its opened source, reviews any cause, then publishes a numbered revision.
struct ReviewView: View {
  @EnvironmentObject private var store: RecordStore
  @State private var claim = "supplier"
  @State private var opened: OpenedSource?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        HStack { SectionLabel(text: "Review"); Spacer(); DemoPill() }
        Text("Each entry beside its source").font(.title2.bold())

        ForEach(store.entries, id: \.self) { e in
          HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
              TimePill(time: e.time)
              Text(e.text).font(.headline)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
              ForEach(e.sources, id: \.self) { id in sourceExcerpt(id) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          }
          Divider()
        }

        if let p = store.photo { sourceExcerpt(p.id) }

        causeReview

        if let blocker = store.blocker {
          Text(blocker).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.unknown)
        }
        if store.approved {
          PrimaryButton(title: "Publish", disabled: store.busy != nil) { Task { await store.publish() } }
        } else {
          PrimaryButton(title: "Approve", disabled: store.blocker != nil) { store.approve() }
        }
        if let last = store.revisions.last {
          Label("Published · revision \(last.number)", systemImage: "checkmark.circle.fill")
            .font(.headline).foregroundStyle(Theme.device)
        }
      }
      .padding(16)
    }
    .background(Theme.bg)
    .navigationTitle("Review and publish")
    .navigationBarTitleDisplayMode(.inline)
    .sheet(item: $opened) { SourceSheet(sourceId: $0.id) }
    .overlay { if let busy = store.busy { BusyOverlay(text: busy) } }
  }

  /// The original, opened inline so support can be judged without leaving the screen.
  @ViewBuilder private func sourceExcerpt(_ id: String) -> some View {
    if let s = store.source(id) {
      Button { opened = OpenedSource(id: id) } label: {
        VStack(alignment: .leading, spacing: 4) {
          Text(id).font(.caption.bold()).foregroundStyle(Theme.accent)
          if s.kind == .note {
            Text("\(s.time ?? "") \(s.text ?? "")").font(.subheadline)
          } else {
            HStack(alignment: .top) {
              if let img = store.photoImage {
                Image(uiImage: img).resizable().scaledToFill().frame(width: 56, height: 56)
                  .clipShape(RoundedRectangle(cornerRadius: 8))
              }
              Text("“\(s.boardText ?? "")” · \(s.dateVisible ?? "undated")").font(.subheadline)
            }
          }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.line))
      }
      .buttonStyle(.plain)
      .foregroundStyle(Theme.ink)
    }
  }

  private var causeReview: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("The cause").font(.title2.bold())
      if let req = store.openRequest {
        Label("Manager asked for: \(req.ask)", systemImage: "envelope.badge")
          .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
      }
      CauseCard(state: store.causeStatus, text: store.causeText, reported: store.reported) { opened = OpenedSource(id: $0) }

      if let id = store.cause.source, let claimText = store.cause.claim, store.cause.review == .none {
        // A valid ID is not support: the source opens beside the claim and a person decides.
        HStack(alignment: .top, spacing: 12) {
          Card {
            SectionLabel(text: "Claim")
            Text("Cause: \(claimText)").font(.headline)
          }
          Card {
            SectionLabel(text: "Attached source")
            sourceExcerpt(id)
          }
        }
        HStack {
          Button("Supports") { store.review(.supports) }.buttonStyle(.bordered)
          Button("Doesn't support") { store.review(.doesNotSupport) }.buttonStyle(.borderedProminent)
        }
      } else if store.causeStatus != .confirmed {
        HStack {
          TextField("Cause", text: $claim).textFieldStyle(.roundedBorder)
          Menu("Attach a source") {
            ForEach(store.sources) { s in
              Button("\(s.id): \(s.kind == .note ? (s.text ?? "") : (s.boardText ?? ""))") {
                store.attachCauseSource(claim: claim, source: s.id)
              }
            }
          }
          .disabled(claim.isEmpty)
        }
      }
    }
  }
}
