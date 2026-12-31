import SwiftUI

// MARK: - PortsTab

struct PortsTab: View {
    @ObservedObject var viewModel: PeekViewModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                TextField("Who is using port…?  (8080, node, postgres)", text: $viewModel.query)
                    .textFieldStyle(.plain)
                if !viewModel.query.isEmpty {
                    Button { viewModel.query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).foregroundColor(.secondary)
                }
            }
            .padding(10)

            verdictBanner

            Divider()

            if viewModel.filteredPorts.isEmpty {
                Spacer()
                Text(viewModel.ports.isEmpty ? "No listening TCP ports found" : "No matches")
                    .foregroundColor(.secondary)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(viewModel.filteredPorts) { port in
                            PortRow(viewModel: viewModel, port: port)
                            Divider()
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private var verdictBanner: some View {
        switch viewModel.verdict {
        case .free(let port):
            banner("Port \(port) is free ✓", color: .green)
        case .usedByOther(let port):
            banner("Port \(port) is in use by a process you can't see (another user). Try: sudo lsof -nP -iTCP:\(port)", color: .orange)
        case nil:
            EmptyView()
        }
    }

    private func banner(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color.opacity(0.85))
    }
}

// MARK: - PortRow

struct PortRow: View {
    @ObservedObject var viewModel: PeekViewModel
    let port: ListeningPort

    private var proc: ProcRow? { viewModel.procs[port.pid] }
    private var isExactMatch: Bool { viewModel.queriedPort == port.port }

    var body: some View {
        HStack(spacing: 10) {
            Text(":\(port.port)")
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .frame(width: 70, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(port.command).font(.system(size: 12, weight: .semibold))
                Text(detail)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                if let cmd = proc?.command {
                    Text(cmd).font(.system(size: 9, design: .monospaced))
                        .foregroundColor(.secondary.opacity(0.8)).lineLimit(1).truncationMode(.middle)
                }
            }
            Spacer(minLength: 4)

            Button { viewModel.open(port: port.port) } label: { Image(systemName: "safari") }
                .help("Open http://localhost:\(port.port)")
            Button { viewModel.copy("localhost:\(port.port)") } label: { Image(systemName: "doc.on.doc") }
                .help("Copy localhost:\(port.port)")
            Button(isExactMatch ? "Free port" : "Quit") {
                viewModel.quit(port.pid, name: port.command)
            }
            .help("Send SIGTERM to \(port.command) (PID \(port.pid))")
            Button { viewModel.quit(port.pid, force: true, name: port.command) } label: { Image(systemName: "bolt.fill") }
                .help("Force quit (SIGKILL)")
                .foregroundColor(.red)
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(isExactMatch ? Color.accentColor.opacity(0.15) : Color.clear)
    }

    private var detail: String {
        var parts = ["PID \(port.pid)", port.user, port.scope]
        if let p = proc { parts += [String(format: "%.1f%% CPU", p.cpu), p.memoryText, "up " + p.elapsed] }
        return parts.joined(separator: " · ")
    }
}
