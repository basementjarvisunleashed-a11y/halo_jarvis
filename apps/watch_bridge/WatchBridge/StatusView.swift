import SwiftUI

/// Complication-ready status header: one glance tells HgX whether the
/// whole chain (Halo + Acer gateway) is alive.
struct StatusView: View {
    @EnvironmentObject private var model: JarvisWatchModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 10, height: 10)
                Text(model.status.headline)
                    .font(.headline)
            }
            HStack(spacing: 8) {
                Label(model.status.haloConnected ? "Halo" : "No Halo",
                      systemImage: "eyeglasses")
                Label(model.status.gatewayReachable ? "Acer" : "No Acer",
                      systemImage: "server.rack")
                if model.status.haloBatteryPct >= 0 {
                    Label("\(model.status.haloBatteryPct)%", systemImage: "battery.75")
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            if !model.isPhoneReachable {
                Text("iPhone unreachable — asks will queue")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }
            if !model.status.model.isEmpty {
                Text(model.status.model)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var statusColor: Color {
        if model.status.haloConnected && model.status.gatewayReachable { return .green }
        if model.status.haloConnected || model.status.gatewayReachable { return .yellow }
        return .red
    }
}
