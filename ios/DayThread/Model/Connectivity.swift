import Combine
import Network

/// Watches the network so a photo taken offline is read as soon as the phone reconnects.
@MainActor
final class Connectivity: ObservableObject {
  @Published private(set) var online = true
  private let monitor = NWPathMonitor()

  init() {
    monitor.pathUpdateHandler = { [weak self] path in
      let online = path.status == .satisfied
      Task { @MainActor in self?.online = online }
    }
    monitor.start(queue: DispatchQueue(label: "daythread.connectivity"))
  }

  deinit { monitor.cancel() }
}
