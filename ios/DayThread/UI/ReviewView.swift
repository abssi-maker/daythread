import DayThreadCore
import SwiftUI

/// A person checks each line against what was actually seen, decides the cause, then publishes a numbered revision.
struct ReviewView: View {
  @EnvironmentObject private var store: RecordStore
  @State private var claim = "supplier"
  @State private var opened: OpenedSource?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        VStack(alignment: .leading, spacing: 4) {
          SectionLabel(text: "\(Config.area) · \(Config.day) · before close-out")
          Text("Every line beside what was seen").font(.title2.bold()).foregroundStyle(Theme.ink)
        }

        VStack(spacing: 10) {
          ForEach(store.entries, id: \.self) { e in
            HStack(alignment: .top, spacing: 12) {
              VStack(alignment: .leading, spacing: 4) {
                TimePill(time: e.time)
                Text(e.text).font(.headline).foregroundStyle(Theme.ink)
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              Image(systemName: "arrow.left.and.right").font(.caption.weight(.bold)).foregroundStyle(Theme.ink2)
                .padding(.top, 22)
              VStack(alignment: .leading, spacing: 6) {
                ForEach(e.sources, id: \.self) { id in sourceExcerpt(id) }
              }
              .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line))
          }
          if let p = store.photo { sourceExcerpt(p.id) }
        }

        causeReview

        if let blocker = store.blocker {
          Label(blocker, systemImage: "hand.raised.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.gap)
        }
        if store.approved {
          PrimaryButton(title: "Publish revision \((store.revisions.last?.number ?? 0) + 1)", systemImage: "paperplane.fill",
                        disabled: store.busy != nil) { Task { await store.publish() } }
            .accessibilityIdentifier("publish-button")
        } else {
          PrimaryButton(title: "Approve", systemImage: "checkmark", disabled: store.blocker != nil) { store.approve() }
            .accessibilityIdentifier("approve-button")
        }
        if let last = store.revisions.last, !store.approved {
          HStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill").font(.title).foregroundStyle(Theme.device)
            VStack(alignment: .leading, spacing: 2) {
              Text("Published · revision \(last.number)").font(.headline).foregroundStyle(Theme.ink)
              Text("\(Config.manager) can open it now").font(.subheadline).foregroundStyle(Theme.ink2)
            }
          }
          .padding(14)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background(Theme.deviceBg, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
          .accessibilityElement(children: .combine)
          .accessibilityIdentifier("published-label")
          .transition(.scale(scale: 0.95).combined(with: .opacity))
        }
      }
      .padding(18)
      .animation(.snappy, value: store.revisions.count)
      .animation(.snappy, value: store.approved)
    }
    .background(Theme.bg)
    .navigationTitle("Review")
    .navigationBarTitleDisplayMode(.inline)
    .sheet(item: $opened) { SourceSheet(sourceId: $0.id) }
    .overlay(alignment: .bottom) { if let busy = store.busy { BusyOverlay(text: busy).padding(.bottom, 24) } }
    .sensoryFeedback(.success, trigger: store.revisions.count)
    .sensoryFeedback(.selection, trigger: store.approved)
  }

  /// The original, opened inline so support can be judged without leaving the screen.
  @ViewBuilder private func sourceExcerpt(_ id: String) -> some View {
    if let s = store.source(id) {
      Button { opened = OpenedSource(id: id) } label: {
        VStack(alignment: .leading, spacing: 4) {
          Text(s.kind == .note ? "\(id) · note" : "\(id) · board photo")
            .font(.system(.caption2, design: .monospaced).weight(.bold)).foregroundStyle(Theme.ink2)
          if s.kind == .note {
            Text("\(s.time ?? "") \(s.text ?? "")").font(.subheadline)
          } else {
            HStack(alignment: .top) {
              if let img = store.photoImage {
                Image(uiImage: img).resizable().scaledToFill().frame(width: 56, height: 56)
                  .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
              }
              Text("“\(s.boardText ?? "")” · \(s.dateVisible ?? "undated")").font(.subheadline)
            }
          }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.sunken, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
      }
      .buttonStyle(.plain)
      .foregroundStyle(Theme.ink)
      .accessibilityIdentifier("excerpt-\(id)")
    }
  }

  private var causeReview: some View {
    VStack(alignment: .leading, spacing: 12) {
      SectionLabel(text: "Open question")
      CauseCard(state: store.causeStatus, text: store.causeText, reported: store.reported, sources: store.sources, rejected: store.rejected) {
        opened = OpenedSource(id: $0)
      }
      if let req = store.openRequest {
        Label("\(Config.manager) asked for \(req.ask)", systemImage: "envelope.badge.fill")
          .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.cloud)
      }

      if let id = store.cause.source, let claimText = store.cause.claim, store.cause.review == .none {
        // A valid ID is not support: the source opens beside the claim and a person decides.
        VStack(alignment: .leading, spacing: 10) {
          Text("Does this source support the claim?").font(.headline)
          HStack(alignment: .top, spacing: 10) {
            Card(padding: 12) {
              SectionLabel(text: "Claim")
              Text("Cause: \(claimText)").font(.headline)
            }
            Card(padding: 12) {
              SectionLabel(text: "Attached source")
              sourceExcerpt(id)
            }
          }
          HStack(spacing: 10) {
            SecondaryButton(title: "Supports", systemImage: "checkmark") { store.review(.supports) }
              .accessibilityIdentifier("supports-button")
            PrimaryButton(title: "Doesn't support", systemImage: "xmark", tint: Theme.gap) { store.review(.doesNotSupport) }
              .accessibilityIdentifier("not-supports-button")
          }
        }
      } else if store.causeStatus != .confirmed {
        HStack(spacing: 10) {
          TextField("Cause", text: $claim)
            .padding(.horizontal, 12).frame(minHeight: 40)
            .background(Theme.surface, in: Capsule())
            .overlay(Capsule().stroke(Theme.line))
            .accessibilityIdentifier("cause-claim-field")
          Menu {
            ForEach(store.sources) { s in
              Button("\(s.id): \(s.kind == .note ? (s.text ?? "") : (s.boardText ?? ""))") {
                store.attachCauseSource(claim: claim, source: s.id)
              }
              .accessibilityIdentifier("attach-\(s.id)")
            }
          } label: {
            Label("Attach source", systemImage: "link").font(.subheadline.weight(.semibold))
          }
          .buttonStyle(.glass)
          .disabled(claim.isEmpty)
          .accessibilityIdentifier("attach-source-menu")
        }
      }
    }
  }
}
