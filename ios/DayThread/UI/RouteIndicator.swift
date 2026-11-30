import DayThreadCore
import SwiftUI

/// Where the last AI result ran, read from the response. Shown the way iOS shows the camera and mic in use:
/// a small dot, green on device, blue for Gemini. Tap it for the details.
struct RouteDot: View {
  let last: AIResult?
  let latency: Double?
  let reason: String?
  let online: Bool
  let busy: Bool
  @State private var showing = false

  private var color: Color {
    guard let last else { return Theme.ink2.opacity(0.35) }
    return last.onDevice ? Theme.device : Theme.cloud
  }

  var body: some View {
    Button { showing = true } label: {
      Circle()
        .fill(color)
        .frame(width: 8, height: 8)
        .overlay(Circle().stroke(color.opacity(0.35), lineWidth: busy ? 6 : 0).scaleEffect(busy ? 1.6 : 1))
        .padding(10)
        .contentShape(Rectangle())
        .animation(.easeInOut(duration: 0.6), value: last?.modelVersion)
        .animation(busy ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true) : .default, value: busy)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(last == nil ? "No AI result yet" : (last!.onDevice ? "Last result ran on this iPhone" : "Last result ran on Gemini"))
    .accessibilityIdentifier("route-dot")
    .popover(isPresented: $showing) {
      RouteDetails(last: last, latency: latency, reason: reason, online: online)
        .presentationCompactAdaptation(.popover)
    }
  }
}

struct RouteDetails: View {
  let last: AIResult?
  let latency: Double?
  let reason: String?
  let online: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if let last {
        Label(last.onDevice ? "Ran on this iPhone" : "Ran on Gemini", systemImage: last.onDevice ? "iphone" : "cloud")
          .font(.headline)
          .foregroundStyle(last.onDevice ? Theme.device : Theme.cloud)
        if let reason { Text(reason).font(.subheadline).foregroundStyle(Theme.ink) }
        VStack(alignment: .leading, spacing: 2) {
          Text("From the response").font(.caption2.weight(.semibold)).foregroundStyle(Theme.ink2)
          Text(last.modelVersion).font(.system(.caption, design: .monospaced)).foregroundStyle(Theme.ink)
          if let latency { Text(String(format: "%.1f s", latency)).font(.system(.caption, design: .monospaced)).foregroundStyle(Theme.ink2) }
        }
      } else {
        Text("No AI result yet").font(.headline)
        Text("Text runs on Apple's model on this iPhone first; photos go to Gemini.").font(.subheadline).foregroundStyle(Theme.ink2)
      }
      Divider()
      Label(online ? "Online" : "Offline · AI stays on this iPhone", systemImage: online ? "wifi" : "airplane")
        .font(.caption).foregroundStyle(Theme.ink2)
    }
    .padding(16)
    .frame(width: 280, alignment: .leading)
    .accessibilityIdentifier("route-details")
  }
}

/// A soft halo behind content an AI just wrote, in the colour of the route that wrote it, fading out.
struct ResultHalo: ViewModifier {
  let trigger: String?
  let onDevice: Bool
  @State private var glow = 0.0

  func body(content: Content) -> some View {
    content
      .background {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
          .fill((onDevice ? Theme.device : Theme.cloud).opacity(glow))
          .blur(radius: 22)
          .padding(-6)
          .allowsHitTesting(false)
      }
      .onChange(of: trigger) { _, new in
        guard new != nil else { return }
        glow = 0.32
        withAnimation(.easeOut(duration: 1.6)) { glow = 0 }
      }
  }
}

extension View {
  func resultHalo(_ result: AIResult?) -> some View {
    modifier(ResultHalo(trigger: result?.id.uuidString, onDevice: result?.onDevice ?? true))
  }
}

struct BusyOverlay: View {
  let text: String
  var body: some View {
    HStack(spacing: 10) {
      ProgressView()
      Text(text).font(.headline)
    }
    .padding(.horizontal, 20).padding(.vertical, 12)
    .glassEffect(.regular, in: .capsule)
  }
}
