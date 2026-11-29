import DayThreadCore
import PhotosUI
import SwiftUI

struct OpenedSource: Identifiable {
  let id: String
}

/// The daily record: field notes, the board photo, the sourced draft and the fixed question.
struct RecordView: View {
  @EnvironmentObject private var store: RecordStore
  @State private var noteText = ""
  @State private var pickedPhoto: PhotosPickerItem?
  @State private var opened: OpenedSource?

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          header
          if !store.online { offlineBanner }
          if store.entries.isEmpty { painCard } else { draftSection }
          notesSection
          photoSection
          if !store.entries.isEmpty { questionSection }
          NavigationLink { ReviewView() } label: {
            Text("Review and publish").font(.headline).frame(maxWidth: .infinity, minHeight: 52)
              .foregroundStyle(Theme.accent)
              .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.accent))
          }
          .disabled(store.entries.isEmpty)
          Text("Demo data: fictional job and people, staged photo.").font(.footnote).foregroundStyle(Theme.ink2)
        }
        .padding(16)
      }
      .background(Theme.bg)
      .navigationTitle("Daily Record")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          NavigationLink { HistoryView() } label: { Image(systemName: "clock.arrow.circlepath") }
        }
        ToolbarItem(placement: .topBarTrailing) {
          NavigationLink { SettingsView() } label: { Image(systemName: "ellipsis.circle") }
        }
      }
      .sheet(item: $opened) { SourceSheet(sourceId: $0.id) }
      .overlay { if let busy = store.busy { BusyOverlay(text: busy) } }
      .alert("Something went wrong", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
        Button("OK", role: .cancel) {}
      } message: { Text(store.error ?? "") }
      .onChange(of: pickedPhoto) { _, item in
        guard let item else { return }
        Task {
          if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
            await store.attachPhoto(image)
          }
          pickedPhoto = nil
        }
      }
    }
  }

  private func open(_ id: String) { opened = OpenedSource(id: id) }

  // MARK: Sections

  private var header: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .top) {
        SectionLabel(text: "Daily draft")
        Spacer()
        DemoPill()
      }
      Text(Config.recordTitle).font(.largeTitle.bold())
      Text("Sourced from your notes · review before close-out").foregroundStyle(Theme.ink2)
    }
  }

  private var offlineBanner: some View {
    Label("Offline · text drafts stay on this iPhone", systemImage: "airplane")
      .font(.subheadline.weight(.semibold))
      .foregroundStyle(Theme.ink2)
  }

  private var painCard: some View {
    Card {
      SectionLabel(text: "Copied from yesterday")
      Text(Config.legacyLine).font(.title3.bold())
      Label("No source", systemImage: "exclamationmark.triangle").foregroundStyle(Theme.unknown)
    }
  }

  private var draftSection: some View {
    VStack(alignment: .leading, spacing: 16) {
      if let r = store.draftResult { RouteBadge(result: r) }
      CauseCard(state: store.causeStatus, text: store.causeText, reported: store.reported, open: open)
      if let req = store.openRequest {
        Label("Manager asked for: \(req.ask)", systemImage: "envelope.badge")
          .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
      }
      HStack {
        Text("Timeline").font(.title2.bold())
        Spacer()
        Text("\(store.entries.count) events").foregroundStyle(Theme.ink2)
      }
      ForEach(store.entries, id: \.self) { e in
        HStack(alignment: .top, spacing: 12) {
          Circle().fill(Theme.accent).frame(width: 12, height: 12).padding(.top, 8)
          TimePill(time: e.time)
          VStack(alignment: .leading, spacing: 6) {
            Text(e.text).font(.headline)
            HStack { ForEach(e.sources, id: \.self) { SourceChip(id: $0, open: open) } }
          }
        }
        Divider()
      }
    }
  }

  private var notesSection: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("Field notes").font(.title2.bold())
      ForEach(store.notes) { n in
        HStack(alignment: .firstTextBaseline, spacing: 10) {
          Text(n.id).font(.subheadline.bold()).foregroundStyle(Theme.accent)
          Text("\(n.time ?? "") \(n.text ?? "")")
        }
      }
      HStack {
        TextField("14:10 crew waiting for delivery at Bay B", text: $noteText)
          .textFieldStyle(.roundedBorder)
          .onSubmit(addNote)
        Button("Add", action: addNote).disabled(noteText.isEmpty)
      }
      let availability = AIService.availability()
      if !availability.ready {
        // The reason comes from the SDK; drafting will fall back to Gemini.
        Label("\(availability.reason) → drafting goes to Gemini", systemImage: "cloud")
          .font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink2)
      }
      PrimaryButton(title: store.entries.isEmpty ? "Draft log" : "Re-draft", disabled: store.notes.isEmpty || store.busy != nil) {
        Task { await store.draft() }
      }
    }
  }

  private var photoSection: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("Board photo").font(.title2.bold())
      switch store.photoState {
      case .none:
        EmptyView()
      case .waiting:
        HStack(spacing: 8) {
          Circle().fill(Theme.reported).frame(width: 10, height: 10)
          Text("P1 saved · waiting for a connection").font(.subheadline.weight(.semibold))
        }
        Button("Read photo now") { Task { await store.readPhoto() } }.disabled(!store.online)
      case .reading:
        Text("Sending the photo to Gemini…").foregroundStyle(Theme.ink2)
      case let .failed(message):
        Text(message).foregroundStyle(Theme.unknown)
        Button("Read photo now") { Task { await store.readPhoto() } }
      case .read:
        if let p = store.photo {
          Card {
            HStack(alignment: .top, spacing: 12) {
              if let img = store.photoImage {
                Image(uiImage: img).resizable().scaledToFill().frame(width: 84, height: 84)
                  .clipShape(RoundedRectangle(cornerRadius: 10))
              }
              VStack(alignment: .leading, spacing: 6) {
                Text("Board reads: “\(p.boardText ?? "")”").font(.headline)
                Text(p.dateVisible.map { "Date visible: \($0)" } ?? "No date or time visible.")
                  .foregroundStyle(Theme.ink2)
                SourceChip(id: p.id, undated: p.dateVisible == nil, open: open)
              }
            }
            if p.dateVisible == nil {
              Text("Undated: records the board's wording, not when it applied.").font(.footnote).foregroundStyle(Theme.ink2)
            }
            if let r = store.photoResult { RouteBadge(result: r) }
          }
        }
      }
      PhotosPicker(selection: $pickedPhoto, matching: .images) {
        Label(store.photoImage == nil ? "Attach board photo" : "Replace photo", systemImage: "photo")
      }
    }
  }

  private var questionSection: some View {
    Card {
      SectionLabel(text: "Ask the record")
      Text(fixedQuestion).font(.headline)
      if let answer = store.answer, let r = store.answerResult {
        RouteBadge(result: r)
        ForEach(answer.supported, id: \.self) { s in
          Text("**Supported:** \(s.text)")
          HStack { ForEach(s.sources, id: \.self) { id in SourceChip(id: id, undated: store.source(id)?.kind == .photo && store.source(id)?.dateVisible == nil, open: open) } }
        }
        ForEach(answer.unknown, id: \.self) { u in
          Text("**Unknown:** \(u)").foregroundStyle(Theme.unknown)
        }
      }
      PrimaryButton(title: store.answer == nil ? "Ask" : "Ask again", disabled: store.busy != nil) {
        Task { await store.askFixedQuestion() }
      }
    }
  }

  private func addNote() {
    store.addNote(noteText)
    noteText = ""
  }
}

struct BusyOverlay: View {
  let text: String
  var body: some View {
    Text(text).font(.headline).padding(.horizontal, 20).padding(.vertical, 12)
      .background(.regularMaterial, in: Capsule())
  }
}
