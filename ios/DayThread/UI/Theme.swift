import SwiftUI
import UIKit

/// Native first: system colours and type; the brand lives in the content (the thread). Web mirrors it.
enum Theme {
  // System surfaces and text: the app should feel first-party on iOS 26.
  static let bg = Color(uiColor: .systemBackground)
  static let surface = Color(uiColor: .secondarySystemBackground)
  static let sunken = Color(uiColor: .tertiarySystemFill)
  static let ink = Color(uiColor: .label)
  static let ink2 = Color(uiColor: .secondaryLabel)
  static let line = Color(uiColor: .separator)
  static let brand = Color(uiColor: .systemBlue)
  static let thread = dynamic(0x6E7C91, 0x9AA8BD) // the one branded element: a fine blue-grey thread

  static let device = Color(uiColor: .systemGreen) // Apple's model on this iPhone
  static let deviceBg = Color(uiColor: .systemGreen).opacity(0.12)
  static let cloud = Color(uiColor: .systemBlue) // Gemini in the cloud
  static let cloudBg = Color(uiColor: .systemBlue).opacity(0.12)
  static let gap = Color(uiColor: .secondaryLabel) // Unknown: calm, deliberate, not an alarm
  static let gapBg = Color(uiColor: .tertiarySystemFill)
  static let reported = Color(uiColor: .systemOrange)
  static let reportedBg = Color(uiColor: .systemOrange).opacity(0.12)
  /// Apple Intelligence-style glow colours for text the on-device model just wrote.
  static let glow: [Color] = [.pink, .purple, .blue, .orange, .pink]

  // Kept for older call sites.
  static var accent: Color { brand }
  static var unknown: Color { gap }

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
  var padding: CGFloat = 16
  @ViewBuilder var content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: 10) { content }
      .padding(padding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(fill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(border ? Theme.line : .clear))
  }
}

struct SectionLabel: View {
  let text: String
  var color: Color = Theme.ink2
  var body: some View {
    Text(text.uppercased()).font(.caption.weight(.semibold)).tracking(0.8).foregroundStyle(color)
  }
}

/// One prominent action per screen, Liquid Glass on iOS 26.
struct PrimaryButton: View {
  let title: String
  var systemImage: String?
  var disabled = false
  var tint: Color = Theme.brand
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Label {
        Text(title)
      } icon: {
        if let systemImage { Image(systemName: systemImage) }
      }
      .font(.headline)
      .foregroundStyle(.white)
      .frame(maxWidth: .infinity, minHeight: 34)
    }
    .buttonStyle(.glassProminent)
    .tint(tint)
    .disabled(disabled)
  }
}

struct SecondaryButton: View {
  let title: String
  var systemImage: String?
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Label {
        Text(title)
      } icon: {
        if let systemImage { Image(systemName: systemImage) }
      }
      .font(.headline)
      .frame(maxWidth: .infinity, minHeight: 34)
    }
    .buttonStyle(.glass)
    .tint(Theme.ink)
  }
}

/// A vertical line that can be solid (sourced) or dashed (a gap in the record).
struct VLine: Shape {
  func path(in rect: CGRect) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: rect.midX, y: rect.minY))
    p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
    return p
  }
}
