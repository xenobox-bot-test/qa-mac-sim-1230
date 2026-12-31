import Foundation
import Network

final class LanProbe {
    private var connection: NWConnection?

    func connect(host: String, port: UInt16, report: @escaping (String, Bool) -> Void) {
        let connection = NWConnection(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: port)!, using: .tcp)
        self.connection = connection
        connection.stateUpdateHandler = { state in
            let reason = connection.currentPath.map { "\($0.unsatisfiedReason)" } ?? "no path"
            switch state {
            case .ready: report("ready", true)
            case .failed(let error): report("failed \(error) \(reason)", true)
            case .waiting(let error): report("waiting \(error) \(reason)", false)
            default: report("\(state)", false)
            }
        }
        connection.start(queue: .main)
    }
}
