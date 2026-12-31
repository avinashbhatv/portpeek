import SwiftUI

// MARK: - BusyTab — what drains the battery / hogs CPU & memory

struct BusyTab: View {
    @ObservedObject var viewModel: PeekViewModel

    private var topMemory: [ProcRow] {
        Array(viewModel.procs.values.sorted { $0.rssKB > $1.rssKB }.prefix(6))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                sectionTitle("Battery drain (energy impact)")
                if viewModel.power.isEmpty {
                    Text("Measuring… (takes ~2 s)").font(.caption).foregroundColor(.secondary).padding(.horizontal, 12)
                }
                ForEach(viewModel.power) { row in
                    HStack {
                        Text(row.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                        Spacer()
                        meter(value: row.power, max: max(viewModel.power.first?.power ?? 1, 1), color: .orange)
                        Text(String(format: "%.0f", row.power))
                            .font(.system(size: 11, design: .monospaced)).frame(width: 36, alignment: .trailing)
                        Text(String(format: "%.0f%%", row.cpu))
                            .font(.system(size: 10)).foregroundColor(.secondary).frame(width: 36, alignment: .trailing)
                        Button { viewModel.quit(row.pid, name: row.name) } label: { Image(systemName: "xmark.circle") }
                            .buttonStyle(.borderless).help("Quit \(row.name)")
                    }
                    .padding(.horizontal, 12).padding(.vertical, 2)
                }

                sectionTitle("Memory hogs")
                ForEach(topMemory, id: \.pid) { p in
                    HStack {
                        Text(p.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                        Spacer()
                        meter(value: Double(p.rssKB), max: Double(topMemory.first?.rssKB ?? 1), color: .purple)
                        Text(p.memoryText).font(.system(size: 11, design: .monospaced)).frame(width: 64, alignment: .trailing)
                        Button { viewModel.quit(p.pid, name: p.name) } label: { Image(systemName: "xmark.circle") }
                            .buttonStyle(.borderless).help("Quit \(p.name)")
                    }
                    .padding(.horizontal, 12).padding(.vertical, 2)
                }
            }
            .padding(.vertical, 8)
        }
    }

    private func sectionTitle(_ t: String) -> some View {
        Text(t.uppercased()).font(.system(size: 10, weight: .bold)).foregroundColor(.secondary)
            .padding(.horizontal, 12).padding(.top, 8)
    }

    private func meter(value: Double, max: Double, color: Color) -> some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.15))
                Capsule().fill(color.opacity(0.8)).frame(width: g.size.width * CGFloat(min(value / max, 1)))
            }
        }
        .frame(width: 90, height: 6)
    }
}
