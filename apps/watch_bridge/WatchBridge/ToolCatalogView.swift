import SwiftUI

/// 100-tools catalog on the wrist: same data as docs/100-TOOLS.md,
/// honest status (LIVE / CODE / NEW / ROADMAP). Glance only — the
/// watch holds no token, no network, no BLE; asks route via iPhone.
struct ToolCatalogView: View {
    @State private var statusFilter = "ALL"
    private let statuses = ["ALL", "LIVE", "CODE", "NEW", "ROADMAP"]

    private var shown: [ToolEntry] {
        statusFilter == "ALL"
            ? toolCatalog
            : toolCatalog.filter { $0.status == statusFilter }
    }

    var body: some View {
        List {
            Picker("Status", selection: $statusFilter) {
                ForEach(statuses, id: \.self) { Text($0) }
            }
            ForEach(shown) { tool in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(tool.name).font(.headline)
                        Spacer()
                        Text(tool.status)
                            .font(.caption2)
                            .foregroundStyle(color(for: tool.status))
                    }
                    Text(tool.blurb)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("100 Tools")
    }

    private func color(for status: String) -> Color {
        switch status {
        case "LIVE": return .green
        case "NEW": return .cyan
        case "CODE": return .orange
        default: return .gray
        }
    }
}

#Preview {
    ToolCatalogView()
}
