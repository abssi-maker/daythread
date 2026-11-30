import DayThreadCore
import PhotosUI
import SwiftUI

struct OpenedSource: Identifiable {
  let id: String
}

/// Today's log. Native iOS first; the brand is the thread that stitches each entry to its proof.
struct RecordView: View {
  @EnvironmentObject private var store: RecordStore
  @State private var noteText = ""
  @State private var pickedPhoto: PhotosPickerItem?
  @State private var opened: OpenedSource?
  @State private var composing = false
  @State private var scroll = ScrollPosition(edge: .top)
  @FocusState private var typing: Bool

  private var showComposer: Bool { store.entries.isEmpty || composing }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 22) {
          header
          if let error = store.error { errorCard(error) }
          if store.entries.isEmpty {
            if store.busy?.hasPrefix("Drafting") == true { SkeletonThread() } else { yesterdayCard }
            notesList
          } else {
            SectionLabel(text: "Daily log")
            ThreadView(entries: store.entries, sources: store.sources, cause: store.causeStatus, causeText: store.causeText,
                       reported: store.reported, rejected: store.rejected, request: store.openRequest?.ask,
                       result: store.draftResult, open: open)
          }
          photoSection
          if !store.entries.isEmpty { askCard }
          if !store.entries.isEmpty { notesDisclosure }
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 24)
        .animation(.snappy, value: store.notes.count)
        .animation(.snappy, value: store.entries.isEmpty)
      }
      .scrollPosition($scroll)
      // A new note, or the keyboard opening, keeps the latest note in view above the composer.
      .onChange(of: store.notes.count) { _, _ in revealLatestNote() }
      .onChange(of: typing) { _, isTyping in if isTyping { revealLatestNote() } }
      .scrollDismissesKeyboard(.interactively)
      .background(Theme.bg)
      .safeAreaInset(edge: .bottom) { bottomBar }
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          NavigationLink { HistoryView() } label: { Image(systemName: "clock.arrow.circlepath") }
            .accessibilityLabel("Record history")
            .accessibilityIdentifier("history-button")
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
          if !store.entries.isEmpty {
            Button { withAnimation(.snappy) { composing.toggle() }; typing = composing } label: {
              Image(systemName: composing ? "xmark" : "square.and.pencil")
            }
            .accessibilityLabel(composing ? "Close note" : "Add a note")
            .accessibilityIdentifier("compose-button")
          }
          NavigationLink { SettingsView() } label: { Image(systemName: "ellipsis") }
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("settings-button")
        }
      }
      .navigationBarTitleDisplayMode(.inline)
      .sheet(item: $opened) { SourceSheet(sourceId: $0.id) }
      .sensoryFeedback(.success, trigger: store.entries.count) { old, new in new > 0 && old != new }
      .sensoryFeedback(.success, trigger: store.answer)
      .sensoryFeedback(.impact(weight: .light), trigger: store.notes.count)
      .onChange(of: pickedPhoto) { _, item in
        guard let item else { return }
        Task {
          if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
            await store.attachPhoto(image)
          }
          pickedPhoto = nil
          composing = false
        }
      }
    }
  }

  private func open(_ id: String) { opened = OpenedSource(id: id) }

  // MARK: Header

  private var header: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("\(Config.area) · \(Config.day)").font(.largeTitle.weight(.bold)).foregroundStyle(Theme.ink)
      Text(Config.project).font(.title3).foregroundStyle(Theme.ink2)
      HStack {
        if store.online {
          Label(store.revisions.isEmpty ? "Draft" : "Revision \(store.revisions.last!.number)",
                systemImage: store.revisions.isEmpty ? "pencil" : "checkmark.seal")
        } else {
          Label("Offline", systemImage: "airplane")
        }
        Spacer()
        RouteBadge2(last: store.lastResult, latency: store.lastLatency, reason: store.lastReason, online: store.online)
      }
      .font(.subheadline)
      .foregroundStyle(Theme.ink2)
      .padding(.top, 4)
    }
  }

  // MARK: Before the draft

  private var yesterdayCard: some View {
    VStack(alignment: .leading, spacing: 8) {
      SectionLabel(text: "Copied from yesterday")
      Text("“\(Config.legacyLine)”").font(.title3.weight(.semibold)).foregroundStyle(Theme.ink)
        .strikethrough(!store.notes.isEmpty, color: Theme.ink2)
      Label("No note, no photo. Nobody saw it.", systemImage: "questionmark.circle")
        .font(.subheadline).foregroundStyle(Theme.ink2)
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    .accessibilityIdentifier("yesterday-card")
  }

  private var notesList: some View {
    VStack(alignment: .leading, spacing: 10) {
      SectionLabel(text: store.notes.isEmpty ? "Field notes" : "Field notes · \(store.notes.count)")
      if store.notes.isEmpty {
        Text("Type what you see as it happens, starting with the time.")
          .font(.subheadline).foregroundStyle(Theme.ink2)
      }
      ForEach(store.notes) { n in noteRow(n) }
    }
  }

  private var notesDisclosure: some View {
    DisclosureGroup {
      VStack(alignment: .leading, spacing: 10) { ForEach(store.notes) { n in noteRow(n) } }
        .padding(.top, 8)
    } label: {
      SectionLabel(text: "Field notes · \(store.notes.count)")
    }
    .tint(Theme.ink2)
  }

  private func noteRow(_ n: Source) -> some View {
    Button { open(n.id) } label: {
      HStack(alignment: .firstTextBaseline, spacing: 10) {
        Text(n.id).font(.footnote.weight(.semibold).monospaced())
          .padding(.horizontal, 7).padding(.vertical, 2)
          .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.ink2.opacity(0.6), lineWidth: 1))
        Text(n.time ?? "").font(.subheadline.monospacedDigit()).foregroundStyle(Theme.ink2)
        Text(n.text ?? "").font(.subheadline)
        Spacer(minLength: 0)
      }
      .foregroundStyle(Theme.ink)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .id("note-\(n.id)")
    .accessibilityIdentifier("note-\(n.id)")
    .transition(.opacity.combined(with: .move(edge: .bottom)))
  }

  // MARK: Ask the record

  private var askCard: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        SectionLabel(text: "Ask the record")
        Spacer()
        if let r = store.answerResult, store.answer != nil { RouteMark(result: r) }
      }
      Text(fixedQuestion).font(.headline).foregroundStyle(Theme.ink)
      if store.busy?.hasPrefix("Asking") == true {
        ThinkingLines(label: "Checking the record…").transition(.opacity)
      } else if let answer = store.answer {
        VStack(alignment: .leading, spacing: 10) {
          ForEach(answer.supported, id: \.self) { s in
            VStack(alignment: .leading, spacing: 6) {
              Label { Text(s.text) } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.device) }
                .font(.subheadline)
              ForEach(s.sources, id: \.self) { id in NoteLink(id: id, source: store.source(id), open: open) }
                .padding(.leading, 28)
            }
          }
          ForEach(answer.unknown, id: \.self) { u in
            Label { Text("Unknown: \(u)") } icon: { Image(systemName: "questionmark.circle.fill") }
              .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink2)
          }
        }
        .resultHalo(store.answerResult)
        .accessibilityIdentifier("answer")
        .transition(.opacity)
      }
      SecondaryButton(title: store.answer == nil ? "Ask" : "Ask again", systemImage: "questionmark.bubble") {
        Task { await store.askFixedQuestion() }
      }
      .disabled(store.busy != nil)
      .accessibilityIdentifier("ask-button")
    }
    .padding(16)
    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
  }

  // MARK: Photo

  @ViewBuilder private var photoSection: some View {
    switch store.photoState {
    case .none:
      EmptyView()
    case .waiting, .reading:
      photoRow(title: "Board photo", subtitle: store.photoState == .reading ? "Reading with Gemini…" : "No date · Waiting for Gemini",
               icon: store.photoState == .reading ? "cloud" : "clock")
        .overlay { if store.photoState == .reading { RoundedRectangle(cornerRadius: 18).fill(.clear).shimmerTinted() } }
        .accessibilityIdentifier("photo-waiting")
    case let .failed(message):
      VStack(alignment: .leading, spacing: 8) {
        photoRow(title: "Board photo", subtitle: message, icon: "exclamationmark.circle")
        SecondaryButton(title: "Read photo now", systemImage: "arrow.clockwise") { Task { await store.readPhoto() } }
          .accessibilityIdentifier("read-photo-button")
      }
    case .read:
      if let p = store.photo {
        Button { open(p.id) } label: {
          photoRow(title: "“\(p.boardText ?? "")”", subtitle: p.dateVisible.map { "Date visible: \($0)" } ?? "No date on the board · Read by Gemini",
                   icon: "cloud")
        }
        .buttonStyle(.plain)
        .resultHalo(store.photoResult)
        .accessibilityIdentifier("photo-read")
      }
    }
  }

  private func photoRow(title: String, subtitle: String, icon: String) -> some View {
    HStack(spacing: 14) {
      if let img = store.photoImage {
        Image(uiImage: img).resizable().scaledToFill().frame(width: 96, height: 72)
          .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
      }
      VStack(alignment: .leading, spacing: 4) {
        HStack(spacing: 8) {
          Text("P1").font(.footnote.weight(.semibold).monospaced())
            .padding(.horizontal, 7).padding(.vertical, 2)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.ink2.opacity(0.6), lineWidth: 1))
          Text(title).font(.headline).foregroundStyle(Theme.ink).lineLimit(2)
        }
        Label(subtitle, systemImage: icon).font(.subheadline).foregroundStyle(Theme.ink2)
      }
      Spacer(minLength: 0)
    }
    .padding(12)
    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
  }

  // MARK: Bottom bar

  @ViewBuilder private var bottomBar: some View {
    VStack(spacing: 10) {
      if store.entries.isEmpty && !store.notes.isEmpty {
        PrimaryButton(title: "Draft today's log", systemImage: "apple.intelligence", disabled: store.busy != nil) {
          typing = false
          Task { await store.draft() }
        }
        .accessibilityIdentifier("draft-button")
      }
      if !store.entries.isEmpty && !composing {
        NavigationLink { ReviewView() } label: {
          Label("Review & publish", systemImage: "arrow.right")
            .labelStyle(TrailingIconLabel())
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.glassProminent)
        .tint(Theme.brand)
        .accessibilityIdentifier("review-link")
        Label(store.online ? "Saved on this iPhone" : "Saved on this iPhone · offline", systemImage: "checkmark")
          .font(.footnote).foregroundStyle(Theme.ink2)
      }
      if showComposer { composer }
    }
    .padding(.horizontal, 16)
    .padding(.top, 18)
    .padding(.bottom, 4)
    .background {
      // content fades out under the bar instead of colliding with it
      LinearGradient(stops: [.init(color: Theme.bg.opacity(0), location: 0), .init(color: Theme.bg, location: 0.35)],
                     startPoint: .top, endPoint: .bottom)
        .ignoresSafeArea(edges: .bottom)
    }
  }

  private var composer: some View {
    HStack(spacing: 10) {
      PhotosPicker(selection: $pickedPhoto, matching: .images) {
        Image(systemName: "camera").font(.system(size: 17, weight: .medium))
          .frame(width: 40, height: 40)
          .foregroundStyle(Theme.ink)
      }
      .accessibilityLabel("Attach board photo")
      .accessibilityIdentifier("photo-attach")
      TextField("14:10 crew waiting for delivery…", text: $noteText)
        .focused($typing)
        .submitLabel(.send)
        .onSubmit(addNote)
        .padding(.horizontal, 14).frame(minHeight: 40)
        .accessibilityIdentifier("note-field")
      Button(action: addNote) {
        Image(systemName: "arrow.up").font(.system(size: 15, weight: .bold))
          .frame(width: 34, height: 34)
          .foregroundStyle(.white)
          .background(noteText.isEmpty ? Theme.ink2.opacity(0.4) : Theme.brand, in: Circle())
      }
      .disabled(noteText.isEmpty)
      .accessibilityLabel("Add note")
      .accessibilityIdentifier("note-send")
    }
    .padding(6)
    .glassEffect(.regular, in: .capsule)
  }

  /// The unhappy path, inline: what failed, that nothing was lost, and the next tap.
  private func errorCard(_ message: String) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Label("That didn't go through", systemImage: "exclamationmark.triangle.fill")
        .font(.headline).foregroundStyle(Theme.reported)
      Text("Your notes are safe on this iPhone. \(message)").font(.subheadline).foregroundStyle(Theme.ink)
      Button("Dismiss") { store.error = nil }.font(.subheadline.weight(.semibold))
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Theme.reportedBg, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    .accessibilityIdentifier("error-card")
  }

  private func revealLatestNote() {
    guard store.entries.isEmpty, let last = store.notes.last else { return }
    Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(120))
      withAnimation(.snappy) { scroll.scrollTo(id: "note-\(last.id)", anchor: .bottom) }
    }
  }

  private func addNote() {
    store.addNote(noteText)
    noteText = ""
    if !store.entries.isEmpty { composing = false; typing = false }
  }
}

struct TrailingIconLabel: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 8) { configuration.title; configuration.icon }
  }
}

/// Placeholder rows while the model drafts: the screen never freezes or goes blank.
struct SkeletonThread: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      Label("Drafting from your notes…", systemImage: "apple.intelligence")
        .font(.subheadline.weight(.medium))
        .foregroundStyle(AngularGradient(colors: Theme.glow, center: .center))
        .symbolEffect(.breathe, options: .repeating)
      VStack(alignment: .leading, spacing: 20) {
        ForEach(0..<3, id: \.self) { i in
          VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: 6).fill(Theme.sunken).frame(width: [240, 190, 220][i], height: 18)
            RoundedRectangle(cornerRadius: 4).fill(Theme.sunken).frame(width: 90, height: 12)
          }
        }
      }
      .shimmer()
    }
    .accessibilityLabel("Drafting")
    .accessibilityIdentifier("skeleton")
  }
}
