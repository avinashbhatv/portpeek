import Foundation

// MARK: - Shell

/// Runs command-line tools without blocking the main thread. Output is captured; a timeout
/// kills hung tools (e.g. `docker` when the daemon is down).
enum Shell {

    struct Result {
        let status: Int32
        let output: String
        let timedOut: Bool
        var ok: Bool { status == 0 && !timedOut }
    }

    /// Folders where dev tools commonly live (GUI apps don't inherit the shell PATH).
    static let searchPaths: [String] = [
        "/usr/bin", "/bin", "/usr/sbin", "/sbin",
        "/opt/homebrew/bin", "/usr/local/bin",
        NSHomeDirectory() + "/.rd/bin",            // Rancher Desktop
        NSHomeDirectory() + "/.docker/bin",
        NSHomeDirectory() + "/.orbstack/bin",
        "/Applications/Docker.app/Contents/Resources/bin",
        "/Applications/UTM.app/Contents/MacOS",
        "/Applications/VMware Fusion.app/Contents/Public",
        "/Applications/Parallels Desktop.app/Contents/MacOS",
    ]

    /// Absolute path of a tool if installed in a known location.
    static func find(_ tool: String) -> String? {
        searchPaths
            .map { $0 + "/" + tool }
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    static func run(_ path: String, _ args: [String], timeout: TimeInterval = 5) async -> Result {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: path)
                process.arguments = args
                var env = ProcessInfo.processInfo.environment
                env["PATH"] = searchPaths.joined(separator: ":")
                process.environment = env

                let pipe = Pipe()
                process.standardOutput = pipe
                process.standardError = Pipe()

                var timedOut = false
                do { try process.run() } catch {
                    continuation.resume(returning: Result(status: -1, output: "", timedOut: false))
                    return
                }
                let killer = DispatchWorkItem { timedOut = true; process.terminate() }
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)

                // Read before waiting so a full pipe can't deadlock the child.
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                killer.cancel()
                continuation.resume(returning: Result(
                    status: process.terminationStatus,
                    output: String(decoding: data, as: UTF8.self),
                    timedOut: timedOut))
            }
        }
    }
}
