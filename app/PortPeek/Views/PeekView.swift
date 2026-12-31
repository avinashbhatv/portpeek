import SwiftUI

// MARK: - PeekView (root)

struct PeekView: View {
    @ObservedObject var viewModel: PeekViewModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            Group {
                switch viewModel.tab {
                case .ports: PortsTab(viewModel: viewModel)
                case .busy: BusyTab(viewModel: viewModel)
                case .dev: DevTab(viewModel: viewModel)
                }
            }
            Divider()
            footer
            copyright
        }
        .frame(width: 460, height: 560)
        .onAppear { viewModel.start() }
        .onDisappear { viewModel.stop() }
        .onChange(of: viewModel.tab) { _ in viewModel.tabChanged() }
    }

    private var header: some View {
        HStack {
            Image(systemName: "point.3.connected.trianglepath.dotted")
                .foregroundColor(.accentColor)
            Text("PortPeek").font(.headline)
            Spacer()
            Picker("", selection: $viewModel.tab) {
                ForEach(PeekViewModel.Tab.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 200)
        }
        .padding(12)
    }

    private var copyright: some View {
        Text("© 2026 - Avinash Bhat")
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color(red: 0, green: 0.35, blue: 0.85)))
            .frame(maxWidth: .infinity)
            .padding(.bottom, 8)
    }

    private var footer: some View {
        HStack {
            Text(viewModel.message ?? "Updates every 3 s while open")
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
            Spacer()
            Button("Quit PortPeek") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.link)
                .font(.caption)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
