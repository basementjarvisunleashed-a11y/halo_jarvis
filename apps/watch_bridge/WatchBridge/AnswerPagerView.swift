import SwiftUI

/// Paged answer display: display_text first (short), full answer second,
/// latency/model readout last. Crown/swipe pages via TabView.
struct AnswerPagerView: View {
    @EnvironmentObject private var model: JarvisWatchModel

    var body: some View {
        switch model.phase {
        case .idle:
            EmptyView()
        case .queued:
            progressView(text: model.isPhoneReachable
                ? "Sending to iPhone…"
                : "Queued — waiting for iPhone")
        case .thinking:
            progressView(text: "Jarvis thinking…")
        case .streaming:
            ScrollView {
                Text(model.partialAnswer.isEmpty ? "…" : model.partialAnswer)
                    .font(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .answered:
            TabView {
                ScrollView {
                    Text(model.displayText.isEmpty ? model.answer : model.displayText)
                        .font(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if model.answer != model.displayText && !model.answer.isEmpty {
                    ScrollView {
                        Text(model.answer)
                            .font(.footnote)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                latencyView
            }
            .tabViewStyle(.page)
            .frame(minHeight: 110)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 4) {
                Label("Jarvis error", systemImage: "exclamationmark.triangle")
                    .font(.headline)
                    .foregroundStyle(.orange)
                Text(message)
                    .font(.footnote)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func progressView(text: String) -> some View {
        VStack(spacing: 6) {
            ProgressView()
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("Cancel", role: .destructive) {
                model.cancelInFlight()
            }
            .font(.footnote)
        }
        .frame(maxWidth: .infinity)
    }

    private var latencyView: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let ttft = model.lastTTFTMs {
                Label("First token \(ttft) ms", systemImage: "bolt")
            }
            if let latency = model.lastLatencyMs {
                Label("Total \(latency) ms", systemImage: "timer")
            }
            if !model.lastModel.isEmpty {
                Label(model.lastModel, systemImage: "cpu")
                    .lineLimit(2)
            }
            if model.queuedCount > 0 {
                Label("\(model.queuedCount) queued", systemImage: "tray.full")
            }
        }
        .font(.footnote)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
