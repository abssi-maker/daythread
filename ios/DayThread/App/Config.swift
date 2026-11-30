import FirebaseCore
import Foundation

enum Config {
  /// Cloud model used when Apple's system model is unavailable and for every image.
  static let cloudModel = "gemini-3.1-flash-lite"
  /// Public receiving page: the project's second Hosting site (firebase.json → hosting.site). The project's default
  /// address (<project-id>.web.app) is flagged by Chrome Safe Browsing because the lab project ID starts with "fb-".
  static let webBaseURL = "https://daythread-app.web.app/"
  static let defaultRecordId = "bay-b-tuesday"
  static let recordTitle = "Bay B — Tuesday"
  static let legacyLine = "Delivery delayed — supplier caused it"
  static let project = "Harbor View Residences"
  static let area = "Bay B"
  static let day = "Tuesday"
  static let superintendent = "Dana Ruiz"
  static let manager = "Sam Okafor"
}
