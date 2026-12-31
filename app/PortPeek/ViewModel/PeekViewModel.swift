import SwiftUI
import AppKit

// MARK: - PeekViewModel

@MainActor
final class PeekViewModel: ObservableObject {

    enum Tab: String, CaseIterable, Identifiable {
        case ports = "Ports", busy = "Busy", dev = "Dev"
        var id: String { rawValue }
    }

    @Published var tab: Tab = .ports
    @Published var query = ""
    @Published var ports: [ListeningPort] = []
    @Published var procs: [Int32: ProcRow] = [:]
    @Published var power: [PowerRow] = []
    @Published var docker = Scanner.DockerState()
    @Published var vms: [VMRow] = []
    @Published var tunnels: [TunnelRow] = []
    @Published var message: String?
    @Published var isRefreshing = false

    private var timer: Timer?
    private var tick = 0

    // MARK: Lifecycle (only poll while the window is visible)

    func start() {
        stop()
        tick = 0
        Task { await refresh() }
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Fetch tab-specific data right away when the user switches tabs.
    func tabChanged() {
        tick = 0
        Task { await refresh() }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        tick += 1

        async let p = Scanner.listeningPorts()
        async let r = Scanner.processes()
        let (newPorts, rows) = await (p, r)
        ports = newPorts
        procs = Dictionary(rows.map { ($0.pid, $0) }, uniquingKeysWith: { a, _ in a })
        tunnels = Parsers.tunnels(from: rows)

        // Heavier sources only when their tab is open (and docker/VMs every other tick).
        if tab == .busy { power = await Scanner.powerHogs() }
        if tab == .dev, tick % 2 == 1 {
            async let d = Scanner.docker()
            async let v = Scanner.vms()
            (docker, vms) = await (d, v)
        }
    }

    // MARK: Port query ("who is using 8080?")

    /// A bare number (optionally ":8080") the user is asking about.
    var queriedPort: Int? {
        Int(query.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: ":")))
    }

    var filteredPorts: [ListeningPort] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return ports }
        if let port = queriedPort { return ports.filter { String($0.port).contains(String(port)) } }
        return ports.filter { $0.command.lowercased().contains(q) || procs[$0.pid]?.command.lowercased().contains(q) == true }
    }

    /// Exact-port verdict shown above the list.
    enum Verdict { case free(Int), usedByOther(Int) }
    var verdict: Verdict? {
        guard let port = queriedPort, (1...65535).contains(port),
              !ports.contains(where: { $0.port == port }) else { return nil }
        return Scanner.isPortBound(port) ? .usedByOther(port) : .free(port)
    }

    // MARK: Actions

    func quit(_ pid: Int32, force: Bool = false, name: String) {
        if force {
            let alert = NSAlert()
            alert.messageText = "Force quit \(name) (PID \(pid))?"
            alert.informativeText = "It will be killed immediately and can lose unsaved work."
            alert.alertStyle = .warning
            alert.addButton(withTitle: "Force Quit")
            alert.addButton(withTitle: "Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        switch ProcessControl.terminate(pid: pid, force: force) {
        case .sent:
            message = force ? "Killed \(name)." : "Asked \(name) to quit…"
        case .needsAdmin:
            message = "\(name) belongs to another user — needs admin: sudo kill \(force ? "-9 " : "")\(pid)"
        case .protected(let why): message = why
        case .failed(let why): message = "Couldn't quit \(name): \(why)"
        }
        // Re-scan soon so the row disappears (or the user sees it survived).
        Task {
            try? await Task.sleep(nanoseconds: 800_000_000)
            await refresh()
            if !force, ports.contains(where: { $0.pid == pid }) {
                message = "\(name) is still running — try Force Quit."
            }
        }
    }

    func stopContainer(_ c: ContainerRow) {
        guard let docker = Shell.find("docker") else { return }
        message = "Stopping \(c.name)…"
        Task {
            _ = await Shell.run(docker, ["stop", c.id], timeout: 20)
            message = "Stopped \(c.name)."
            let d = await Scanner.docker()
            self.docker = d
        }
    }

    func open(port: Int) {
        if let url = URL(string: "http://localhost:\(port)") { NSWorkspace.shared.open(url) }
    }

    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        message = "Copied \(text)"
    }
}
