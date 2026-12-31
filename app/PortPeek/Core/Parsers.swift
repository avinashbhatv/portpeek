import Foundation

// MARK: - Parsers (pure functions, unit-testable)

enum Parsers {

    // MARK: lsof

    /// Parse `lsof -nP -iTCP -sTCP:LISTEN -F pcLn` output.
    static func listeningPorts(lsofOutput: String) -> [ListeningPort] {
        var result: [ListeningPort] = []
        var pid: Int32 = 0
        var command = "", user = ""
        // (pid, port) -> addresses seen
        var merged: [String: (pid: Int32, port: Int, command: String, user: String, addrs: Set<String>)] = [:]
        var order: [String] = []

        for line in lsofOutput.split(separator: "\n") {
            guard let tag = line.first else { continue }
            let value = String(line.dropFirst())
            switch tag {
            case "p": pid = Int32(value) ?? 0
            case "c": command = value
            case "L": user = value
            case "n":
                guard let (addr, port) = splitAddress(value) else { continue }
                let key = "\(pid)-\(port)"
                if merged[key] == nil {
                    merged[key] = (pid, port, command, user, [])
                    order.append(key)
                }
                merged[key]?.addrs.insert(addr)
            default: break
            }
        }
        for key in order {
            guard let m = merged[key] else { continue }
            result.append(ListeningPort(pid: m.pid, port: m.port, command: m.command, user: m.user, scope: scope(of: m.addrs)))
        }
        return result.sorted { $0.port < $1.port }
    }

    /// "*:8080", "127.0.0.1:8080", "[::1]:8080" -> (address, port)
    static func splitAddress(_ s: String) -> (String, Int)? {
        guard let idx = s.lastIndex(of: ":"), let port = Int(s[s.index(after: idx)...]) else { return nil }
        var addr = String(s[..<idx])
        if addr.hasPrefix("[") && addr.hasSuffix("]") { addr = String(addr.dropFirst().dropLast()) }
        return (addr, port)
    }

    static func scope(of addrs: Set<String>) -> String {
        if addrs.contains("*") || addrs.contains("0.0.0.0") || addrs.contains("::") { return "all interfaces" }
        if addrs.allSatisfy({ $0 == "127.0.0.1" || $0 == "::1" || $0 == "localhost" }) { return "localhost only" }
        return addrs.sorted().joined(separator: ", ")
    }

    // MARK: ps

    /// Parse `ps -axo pid=,ppid=,%cpu=,rss=,etime=,command=`.
    static func processes(psOutput: String) -> [ProcRow] {
        psOutput.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: " ", maxSplits: 5, omittingEmptySubsequences: true)
            guard parts.count == 6,
                  let pid = Int32(parts[0]), let ppid = Int32(parts[1]),
                  let cpu = Double(parts[2]), let rss = Int(parts[3]) else { return nil }
            return ProcRow(pid: pid, ppid: ppid, cpu: cpu, rssKB: rss, elapsed: String(parts[4]),
                           command: String(parts[5]).trimmingCharacters(in: .whitespaces))
        }
    }

    // MARK: top

    /// Parse the LAST sample of `top -l 2 -o power -stats pid,command,cpu,mem,power`.
    static func powerRows(topOutput: String) -> [PowerRow] {
        let lines = topOutput.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        guard let headerIdx = lines.lastIndex(where: { $0.hasPrefix("PID") }) else { return [] }
        return lines[(headerIdx + 1)...].compactMap { line in
            let t = line.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            guard t.count >= 5, let pid = Int32(t[0]),
                  let power = Double(t[t.count - 1]), let cpu = Double(t[t.count - 3]) else { return nil }
            let name = t[1..<(t.count - 3)].joined(separator: " ")
            return PowerRow(pid: pid, name: name, cpu: cpu, mem: t[t.count - 2], power: power)
        }
    }

    // MARK: docker

    /// Parse `docker ps --format '{{.ID}}\t{{.Names}}\t{{.Image}}\t{{.Ports}}\t{{.Status}}'`.
    static func containers(dockerOutput: String) -> [ContainerRow] {
        dockerOutput.split(separator: "\n").compactMap { line in
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard f.count >= 5 else { return nil }
            return ContainerRow(id: f[0], name: f[1], image: f[2], ports: f[3], status: f[4])
        }
    }

    // MARK: VMs

    /// `vmrun list` -> "Total running VMs: 1" followed by .vmx paths.
    static func vmwareVMs(vmrunOutput: String) -> [VMRow] {
        vmrunOutput.split(separator: "\n")
            .filter { $0.hasSuffix(".vmx") }
            .map { VMRow(name: (String($0) as NSString).lastPathComponent.replacingOccurrences(of: ".vmx", with: ""),
                         state: "running", provider: "VMware") }
    }

    /// `prlctl list -a -o name,status` -> header then "name   status" rows.
    static func parallelsVMs(output: String) -> [VMRow] {
        output.split(separator: "\n").dropFirst().compactMap { line in
            let t = line.split(separator: " ", omittingEmptySubsequences: true)
            guard t.count >= 2 else { return nil }
            return VMRow(name: t.dropLast().joined(separator: " "), state: String(t.last!), provider: "Parallels")
        }
    }

    /// `utmctl list` -> "UUID Status Name" header then rows.
    static func utmVMs(output: String) -> [VMRow] {
        output.split(separator: "\n").dropFirst().compactMap { line in
            let t = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard t.count == 3 else { return nil }
            return VMRow(name: String(t[2]).trimmingCharacters(in: .whitespaces), state: String(t[1]), provider: "UTM")
        }
    }

    /// `multipass list --format csv` -> Name,State,IPv4,...
    static func multipassVMs(csv: String) -> [VMRow] {
        csv.split(separator: "\n").dropFirst().compactMap { line in
            let f = line.split(separator: ",", omittingEmptySubsequences: false)
            guard f.count >= 2 else { return nil }
            return VMRow(name: String(f[0]), state: String(f[1]), provider: "Multipass")
        }
    }

    // MARK: SSH tunnels

    /// Find `ssh` processes that forward ports (-L / -R / -D).
    static func tunnels(from procs: [ProcRow]) -> [TunnelRow] {
        procs.compactMap { p in
            guard p.name == "ssh" else { return nil }
            let args = p.command.split(separator: " ").map(String.init).dropFirst()
            var forwards: [String] = []
            var host = ""
            // Options that take a value (so their value isn't mistaken for the host).
            let withValue: Set<String> = ["-b", "-c", "-D", "-E", "-e", "-F", "-I", "-i", "-J", "-L", "-l", "-m", "-O", "-o", "-p", "-Q", "-R", "-S", "-W", "-w"]
            var it = Array(args).makeIterator()
            while let a = it.next() {
                if a.hasPrefix("-") {
                    let flag = String(a.prefix(2))
                    var value = String(a.dropFirst(2))
                    if withValue.contains(flag) && value.isEmpty { value = it.next() ?? "" }
                    switch flag {
                    case "-L": forwards.append("L " + describeLocal(value))
                    case "-R": forwards.append("R " + value.replacingOccurrences(of: ":", with: " → ", options: [], range: value.range(of: ":")))
                    case "-D": forwards.append("D (SOCKS) " + value)
                    default: break
                    }
                } else if host.isEmpty {
                    host = a
                }
            }
            guard !forwards.isEmpty else { return nil }
            return TunnelRow(pid: p.pid, forwards: forwards, host: host, elapsed: p.elapsed)
        }
    }

    /// "8080:db:5432" -> "8080 → db:5432"
    static func describeLocal(_ spec: String) -> String {
        guard let r = spec.range(of: ":") else { return spec }
        return spec[..<r.lowerBound] + " → " + spec[r.upperBound...]
    }
}
