import Foundation
import Darwin

// MARK: - Scanner

/// Collects live system state by calling standard command-line tools.
enum Scanner {

    static func listeningPorts() async -> [ListeningPort] {
        let r = await Shell.run("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN", "-F", "pcLn"])
        return Parsers.listeningPorts(lsofOutput: r.output)
    }

    static func processes() async -> [ProcRow] {
        let r = await Shell.run("/bin/ps", ["-axo", "pid=,ppid=,%cpu=,rss=,etime=,command="])
        return Parsers.processes(psOutput: r.output)
    }

    /// Energy-impact ranking (2 samples, ~2 s).
    static func powerHogs() async -> [PowerRow] {
        let r = await Shell.run("/usr/bin/top",
                                ["-l", "2", "-n", "12", "-o", "power", "-stats", "pid,command,cpu,mem,power"],
                                timeout: 8)
        return Array(Parsers.powerRows(topOutput: r.output).prefix(12))
    }

    struct DockerState {
        var installed = false
        var running = false
        var containers: [ContainerRow] = []
    }

    static func docker() async -> DockerState {
        guard let docker = Shell.find("docker") else { return DockerState() }
        let r = await Shell.run(docker, ["ps", "--format", "{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Ports}}\t{{.Status}}"], timeout: 4)
        guard r.ok else { return DockerState(installed: true, running: false, containers: []) }
        return DockerState(installed: true, running: true, containers: Parsers.containers(dockerOutput: r.output))
    }

    /// VMs from whichever hypervisors are installed.
    static func vms() async -> [VMRow] {
        var rows: [VMRow] = []
        if let vmrun = Shell.find("vmrun") {
            rows += Parsers.vmwareVMs(vmrunOutput: await Shell.run(vmrun, ["-T", "fusion", "list"], timeout: 4).output)
        }
        if let prlctl = Shell.find("prlctl") {
            rows += Parsers.parallelsVMs(output: await Shell.run(prlctl, ["list", "-a", "-o", "name,status"], timeout: 4).output)
        }
        if let utmctl = Shell.find("utmctl") {
            rows += Parsers.utmVMs(output: await Shell.run(utmctl, ["list"], timeout: 4).output)
        }
        if let multipass = Shell.find("multipass") {
            rows += Parsers.multipassVMs(csv: await Shell.run(multipass, ["list", "--format", "csv"], timeout: 4).output)
        }
        return rows
    }

    /// True if something already holds the port (even a process we can't see, e.g. root's).
    static func isPortBound(_ port: Int) -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = in_port_t(UInt16(port).bigEndian)
        addr.sin_addr = in_addr(s_addr: INADDR_ANY)
        let result = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        return result != 0 && errno == EADDRINUSE
    }
}

// MARK: - Process control

enum ProcessControl {
    enum Outcome: Equatable {
        case sent
        case needsAdmin
        case protected(String)
        case failed(String)
    }

    /// Send SIGTERM (graceful) or SIGKILL (force).
    static func terminate(pid: Int32, force: Bool = false) -> Outcome {
        guard pid > 1 else { return .protected("PID \(pid) is a system process") }
        guard pid != getpid() else { return .protected("That's PortPeek itself") }
        if kill(pid, force ? SIGKILL : SIGTERM) == 0 { return .sent }
        switch errno {
        case EPERM: return .needsAdmin
        case ESRCH: return .sent   // already gone
        default: return .failed(String(cString: strerror(errno)))
        }
    }
}
