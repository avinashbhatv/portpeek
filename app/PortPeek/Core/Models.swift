import Foundation

// MARK: - Models

/// One TCP listener, merged across IPv4/IPv6 sockets of the same process.
struct ListeningPort: Identifiable, Hashable {
    let pid: Int32
    let port: Int
    let command: String
    let user: String
    /// "all interfaces", "localhost" or a specific address.
    let scope: String
    var id: String { "\(pid)-\(port)" }
}

/// A row from `ps` — CPU, memory and full command line for a PID.
struct ProcRow: Hashable {
    let pid: Int32
    let ppid: Int32
    let cpu: Double
    let rssKB: Int
    let elapsed: String
    let command: String

    var memoryText: String { Format.memory(kb: rssKB) }
    /// Executable name without path/args, e.g. "node".
    var name: String {
        let exe = command.split(separator: " ", maxSplits: 1).first.map(String.init) ?? command
        return (exe as NSString).lastPathComponent
    }
}

/// A row from `top -o power` — the biggest battery drainers.
struct PowerRow: Identifiable, Hashable {
    let pid: Int32
    let name: String
    let cpu: Double
    let mem: String
    let power: Double
    var id: Int32 { pid }
}

struct ContainerRow: Identifiable, Hashable {
    let id: String
    let name: String
    let image: String
    let ports: String
    let status: String
}

struct VMRow: Identifiable, Hashable {
    let name: String
    let state: String
    let provider: String
    var id: String { provider + "/" + name }
    var isRunning: Bool { state.lowercased().contains("run") || state.lowercased().contains("start") }
}

struct TunnelRow: Identifiable, Hashable {
    let pid: Int32
    /// e.g. "L 8080 → db:5432", "D 1080"
    let forwards: [String]
    let host: String
    let elapsed: String
    var id: Int32 { pid }
}

enum Format {
    static func memory(kb: Int) -> String {
        if kb >= 1024 * 1024 { return String(format: "%.1f GB", Double(kb) / 1024 / 1024) }
        if kb >= 1024 { return String(format: "%.0f MB", Double(kb) / 1024) }
        return "\(kb) KB"
    }
}
