import SwiftUI

@main
struct LanApp: App {
    var body: some Scene {
        WindowGroup { LanView() }
    }
}

struct LanView: View {
    @State private var status = "idle"
    private let probe = LanProbe()

    var body: some View {
        Text(status)
            .accessibilityIdentifier("status")
            .frame(width: 600, height: 200)
            .onAppear {
                let environment = ProcessInfo.processInfo.environment
                guard let host = environment["LAN_HOST"], let port = environment["LAN_PORT"].flatMap(UInt16.init) else { return }
                probe.connect(host: host, port: port) { text, _ in status = text }
            }
    }
}
