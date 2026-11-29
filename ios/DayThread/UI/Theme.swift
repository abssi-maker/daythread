import SwiftUI
import UIKit

/// Calm editorial tokens: same values as web/src/style.css.
enum Theme {
  static let bg = dynamic(0xFAFAF7, 0x121212)
  static let surface = dynamic(0xFFFFFF, 0x1C1C1E)
  static let ink = dynamic(0x111111, 0xF2F2F2)
  static let ink2 = dynamic(0x5B5B5B, 0xA8A8A8)
  static let line = dynamic(0xE6E4DE, 0x2C2C2E)
  static let accent = dynamic(0x1747A6, 0x7FA6F5)
  static let accentSoft = dynamic(0xE8EEFB, 0x1E2A44)
  static let device = dynamic(0x1E7A3C, 0x6FD08C)
  static let deviceBg = dynamic(0xEAF5EC, 0x17301F)
  static let unknown = dynamic(0xB3261E, 0xF2B8B5)
  static let unknownBg = dynamic(0xFCEBEA, 0x3A1B1A)
  static let reported = dynamic(0x8A5A00, 0xF3C66B)
  static let reportedBg = dynamic(0xFFF4DD, 0x3A2C10)
  static let demoBg = dynamic(0xECEBF5, 0x2A2934)

  private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(UIColor { $0.userInterfaceStyle == .dark ? rgb(dark) : rgb(light) })
  }

  private static func rgb(_ hex: UInt32) -> UIColor {
    UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
  }
}

struct Card<Content: View>: View {
  var fill: Color = Theme.surface
  var border = true
  @ViewBuilder var content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: 10) { content }
      .padding(16)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(fill, in: RoundedRectangle(cornerRadius: 14))
      .overlay(RoundedRectangle(cornerRadius: 14).stroke(border ? Theme.line : .clear))
  }
}

struct SectionLabel: View {
  let text: String
  var body: some View {
    Text(text.uppercased()).font(.footnote).tracking(0.5).foregroundStyle(Theme.ink2)
  }
}

struct PrimaryButton: View {
  let title: String
  var disabled = false
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      Text(title).font(.headline).frame(maxWidth: .infinity, minHeight: 52)
        .foregroundStyle(Theme.bg)
        .background(disabled ? Theme.ink2 : Theme.accent, in: RoundedRectangle(cornerRadius: 14))
    }
    .disabled(disabled)
  }
}
