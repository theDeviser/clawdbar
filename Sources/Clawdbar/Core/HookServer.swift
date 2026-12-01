import Darwin
import Foundation

/// Receives Claude Code hook events over a private Unix-domain socket.
///
/// Design: one background thread blocks in `accept`, reads each client to
/// EOF and hands the bytes to `onEvent`. Hook payloads are tiny and arrive a
/// few per second, so sequential handling is plenty. Hardened for shared Macs:
///   • the socket file is 0600 inside a 0700 directory (owner only)
///   • each client gets 2 s to send, so a stalled one can't wedge the loop
///   • anything over 1 MiB is discarded — real hook events are far smaller
final class HookServer {
    enum Failure: Error, CustomStringConvertible {
        case system(String, Int32)
        case pathTooLong
        var description: String {
            switch self {
            case .system(let call, let code): return "\(call): \(String(cString: strerror(code)))"
            case .pathTooLong: return "socket path is too long"
            }
        }
    }

    static let maxPayload = 1 << 20

    private let socketPath: String
    private let onEvent: (Data) -> Void
    private var serverFD: Int32 = -1

    init(socketPath: String, onEvent: @escaping (Data) -> Void) {
        self.socketPath = socketPath
        self.onEvent = onEvent
    }

    func start() throws {
        unlink(socketPath)
        let fd = Darwin.socket(PF_LOCAL, SOCK_STREAM, 0)
        guard fd >= 0 else { throw Failure.system("socket", errno) }

        var address = sockaddr_un()
        address.sun_family = sa_family_t(PF_LOCAL)
        let capacity = MemoryLayout.size(ofValue: address.sun_path)
        let path = Array(socketPath.utf8CString)
        guard path.count <= capacity else { close(fd); throw Failure.pathTooLong }
        withUnsafeMutableBytes(of: &address.sun_path) { raw in
            path.withUnsafeBytes { raw.copyMemory(from: $0) }
        }

        let length = socklen_t(MemoryLayout<sockaddr_un>.stride)
        let bound = withUnsafePointer(to: &address) {
            Darwin.bind(fd, UnsafeRawPointer($0).assumingMemoryBound(to: sockaddr.self), length)
        }
        guard bound == 0 else { let e = errno; close(fd); throw Failure.system("bind", e) }
        chmod(socketPath, 0o600)
        guard Darwin.listen(fd, 8) == 0 else { let e = errno; close(fd); throw Failure.system("listen", e) }

        serverFD = fd
        let thread = Thread { [weak self] in self?.serve(fd) }
        thread.name = "clawdbar.hooks"
        thread.start()
    }

    func stop() {
        if serverFD >= 0 { close(serverFD); serverFD = -1 }
        unlink(socketPath)
    }

    deinit { stop() }

    private func serve(_ fd: Int32) {
        while true {
            let client = Darwin.accept(fd, nil, nil)
            if client < 0 {
                if errno == EINTR { continue }
                return // server socket closed
            }
            var limit = timeval(tv_sec: 2, tv_usec: 0)
            setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &limit, socklen_t(MemoryLayout<timeval>.size))
            let payload = drain(client)
            close(client)
            if let payload = payload, !payload.isEmpty { onEvent(payload) }
        }
    }

    /// Reads until EOF or timeout; nil if the client exceeded the size cap.
    private func drain(_ client: Int32) -> Data? {
        var received = Data()
        var chunk = [UInt8](repeating: 0, count: 8192)
        while true {
            let count = chunk.withUnsafeMutableBytes { Darwin.recv(client, $0.baseAddress, $0.count, 0) }
            if count <= 0 { return received }
            received.append(contentsOf: chunk[..<count])
            if received.count > Self.maxPayload { return nil }
        }
    }
}
