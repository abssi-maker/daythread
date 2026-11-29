import FirebaseCore
import Foundation

enum Config {
  /// Cloud model used when Apple's system model is unavailable and for every image.
  static let cloudModel = "gemini-3.1-flash-lite"
  /// Public receiving page: Firebase Hosting's default address for the project in GoogleService-Info.plist.
  static var webBaseURL: String {
    "https://\(FirebaseApp.app()?.options.projectID ?? "YOUR-PROJECT").web.app/"
  }
  static let defaultRecordId = "bay-b-tuesday"
  static let recordTitle = "Bay B — Tuesday"
  static let legacyLine = "Delivery delayed — supplier caused it"
}
