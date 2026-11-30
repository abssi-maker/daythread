import SwiftUI

struct SettingsView: View {
  @EnvironmentObject private var store: RecordStore
  @State private var availability = AIService.availability()

  var body: some View {
    Form {
      Section("Record") {
        LabeledContent("Project", value: Config.project)
        LabeledContent("Superintendent", value: Config.superintendent)
        LabeledContent("Project manager", value: Config.manager)
        TextField("Record ID", text: $store.recordId)
          .textInputAutocapitalization(.never).autocorrectionDisabled()
          .accessibilityIdentifier("record-id-field")
        Text(store.webLink).font(.system(.footnote, design: .monospaced)).textSelection(.enabled)
      }
      Section("On-device model") {
        Label(availability.reason, systemImage: availability.ready ? "iphone" : "cloud")
        if !availability.ready {
          Text("Drafts and questions go to Gemini in the cloud. Each result shows the model that answered.")
            .font(.footnote).foregroundStyle(Theme.ink2)
        }
        Button("Check again") { availability = AIService.availability() }
      }
      Section {
        Button("Load Tuesday's notes") { store.loadDemo() }
          .accessibilityIdentifier("load-demo")
      }
    }
    .navigationTitle("Settings")
  }
}
