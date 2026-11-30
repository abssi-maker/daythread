import FirebaseAppCheck
import FirebaseCore
import FirebaseRemoteConfig
import SwiftUI

@main
struct DayThreadApp: App {
  @StateObject private var store = RecordStore()

  init() {
    // Firebase AI Logic requires App Check. The event rules accept debug tokens:
    // copy "App Check debug token" from the Xcode console into Firebase console → App Check → Manage debug tokens.
    AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
    FirebaseApp.configure()
    let rc = RemoteConfig.remoteConfig()
    rc.setDefaults(["cloud_model": Config.defaultCloudModel as NSObject])
    rc.fetchAndActivate { _, _ in } // offline at the site is fine: defaults apply
  }

  var body: some Scene {
    WindowGroup {
      RecordView()
        .environmentObject(store)
        .tint(Theme.accent)
    }
  }
}
