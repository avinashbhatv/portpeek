import SwiftUI

// MARK: - DevTab — containers, VMs, SSH tunnels

struct DevTab: View {
    @ObservedObject var viewModel: PeekViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                title("Containers")
                if !viewModel.docker.installed {
                    note("Docker CLI not found.")
                } else if !viewModel.docker.running {
                    note("Docker isn't running.")
                } else if viewModel.docker.containers.isEmpty {
                    note("No running containers.")
                }
                ForEach(viewModel.docker.containers) { c in
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(c.name).font(.system(size: 12, weight: .semibold))
                            Text("\(c.image) · \(c.status)").font(.system(size: 10)).foregroundColor(.secondary).lineLimit(1)
                            if !c.ports.isEmpty {
                                Text(c.ports).font(.system(size: 9, design: .monospaced)).foregroundColor(.secondary).lineLimit(1)
                            }
                        }
                        Spacer()
                        Button("Stop") { viewModel.stopContainer(c) }.buttonStyle(.borderless)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 3)
                }

                title("Virtual machines")
                if viewModel.vms.isEmpty { note("No VMs found (VMware Fusion, Parallels, UTM, Multipass).") }
                ForEach(viewModel.vms) { vm in
                    HStack {
                        Circle().fill(vm.isRunning ? Color.green : Color.gray).frame(width: 8, height: 8)
                        Text(vm.name).font(.system(size: 12, weight: .medium))
                        Spacer()
                        Text("\(vm.provider) · \(vm.state)").font(.system(size: 10)).foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 2)
                }

                title("SSH tunnels")
                if viewModel.tunnels.isEmpty { note("No ssh -L / -R / -D tunnels running.") }
                ForEach(viewModel.tunnels) { t in
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(t.host.isEmpty ? "ssh" : t.host).font(.system(size: 12, weight: .semibold))
                            ForEach(t.forwards, id: \.self) {
                                Text($0).font(.system(size: 10, design: .monospaced)).foregroundColor(.secondary)
                            }
                        }
                        Spacer()
                        Text("up " + t.elapsed).font(.system(size: 10)).foregroundColor(.secondary)
                        Button("Close") { viewModel.quit(t.pid, name: "ssh tunnel") }.buttonStyle(.borderless)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 3)
                }
            }
            .padding(.vertical, 8)
        }
    }

    private func title(_ t: String) -> some View {
        Text(t.uppercased()).font(.system(size: 10, weight: .bold)).foregroundColor(.secondary)
            .padding(.horizontal, 12).padding(.top, 8)
    }

    private func note(_ t: String) -> some View {
        Text(t).font(.caption).foregroundColor(.secondary).padding(.horizontal, 12)
    }
}
