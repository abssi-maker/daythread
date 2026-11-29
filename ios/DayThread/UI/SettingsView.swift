import SwiftUI

struct SettingsView: View {
  @EnvironmentObject private var store: RecordStore
  @State private var availability = AIService.availability()

  var body: some View {
    Form {
      Section("Demo") {
        Button("Load demo log") { store.loadDemo() }
        TextField("Record ID", text: $store.recordId)
          .textInputAutocapitalization(.never).autocorrectionDisabled()
        Text(store.webLink).font(.system(.footnote, design: .monospaced)).textSelection(.enabled)
      }
      Section("On-device model") {
        Label(availability.reason, systemImage: availability.ready ? "iphone" : "cloud")
        if !availability.ready {
          Text("Drafting and questions will run on Gemini in the cloud. The badge on each result shows the model that answered.")
            .font(.footnote).foregroundStyle(Theme.ink2)
        }
        Button("Check again") { availability = AIService.availability() }
      }
      Section {
        Text("Demo data: fictional job and people, staged photo.").font(.footnote)
      }
    }
    .navigationTitle("Settings")
  }
}
