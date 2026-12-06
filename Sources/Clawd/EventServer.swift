import Foundation
import Network

/// Tiny localhost-only HTTP endpoint so Claude Code hooks can tell Clawd what's happening.
///   POST http://127.0.0.1:47823/event/<name>   (body: the hook's JSON from stdin, optional)
/// Names: start, prompt, tool, stop, notify
final class EventServer {
    static let port: UInt16 = 47823
    var onEvent: ((String, [String: Any]) -> Void)?
    private var listener: NWListener?

    func start() {
        let params = NWParameters.tcp
        params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1",
                                                 port: NWEndpoint.Port(rawValue: Self.port)!)
        params.allowLocalEndpointReuse = true
        guard let l = try? NWListener(using: params) else {
            NSLog("Clawd: could not open event port \(Self.port)")
            return
        }
        l.newConnectionHandler = { [weak self] c in
            c.start(queue: .main)
            self?.receive(c, Data())
        }
        l.start(queue: .main)
        listener = l
    }

    private func receive(_ c: NWConnection, _ buffer: Data) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] data, _, done, err in
            var buf = buffer
            if let data { buf.append(data) }
            if let (name, body) = Self.parse(buf) {
                let resp = "HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok"
                c.send(content: Data(resp.utf8), completion: .contentProcessed { _ in c.cancel() })
                self?.onEvent?(name, body)
            } else if done || err != nil || buf.count > 2_000_000 {
                c.cancel()
            } else {
                self?.receive(c, buf)
            }
        }
    }

    /// Returns nil until the full request (headers + Content-Length body) has arrived.
    private static func parse(_ buf: Data) -> (String, [String: Any])? {
        guard let sep = buf.range(of: Data("\r\n\r\n".utf8)),
              let head = String(data: buf[..<sep.lowerBound], encoding: .utf8) else { return nil }
        let lines = head.components(separatedBy: "\r\n")
        let parts = lines.first?.split(separator: " ") ?? []
        guard parts.count >= 2 else { return ("", [:]) }
        var length = 0
        for l in lines.dropFirst() where l.lowercased().hasPrefix("content-length:") {
            length = Int(l.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)) ?? 0
        }
        let bodyData = buf[sep.upperBound...]
        guard bodyData.count >= length else { return nil }
        let path = String(parts[1]).split(separator: "?").first.map(String.init) ?? ""
        let name = path.hasPrefix("/event/") ? String(path.dropFirst("/event/".count)).lowercased() : ""
        let body = (try? JSONSerialization.jsonObject(with: Data(bodyData.prefix(length)))) as? [String: Any] ?? [:]
        return (name, body)
    }
}
