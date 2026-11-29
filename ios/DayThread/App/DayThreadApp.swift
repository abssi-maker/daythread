import FirebaseAppCheck
import FirebaseCore
import SwiftUI

@main
struct DayThreadApp: App {
  @StateObject private var store = RecordStore()

  init() {
    // Firebase AI Logic requires App Check. The event rules accept debug tokens:
    // copy "App Check debug token" from the Xcode console into Firebase console → App Check → Manage debug tokens.
    AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
    FirebaseApp.configure()
  }

  var body: some Scene {
    WindowGroup {
      RecordView()
        .environmentObject(store)
        .tint(Theme.accent)
    }
  }
}
