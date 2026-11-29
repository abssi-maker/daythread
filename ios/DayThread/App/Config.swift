import Foundation

enum Config {
  /// Cloud model used when Apple's system model is unavailable and for every image.
  static let cloudModel = "gemini-3.1-flash-lite"
  /// Public receiving page (Firebase Hosting). Set after `firebase deploy`.
  static let webBaseURL = "https://YOUR-PROJECT.web.app/"
  static let defaultRecordId = "bay-b-tuesday"
  static let recordTitle = "Bay B — Tuesday"
  static let legacyLine = "Delivery delayed — supplier caused it"
}
