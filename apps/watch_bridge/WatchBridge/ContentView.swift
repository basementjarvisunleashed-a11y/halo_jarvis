import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: JarvisWatchModel
    @State private var dictationText = ""

    var body: some View {
        NavigationStack {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                StatusView()

                // Tapping opens watch dictation / scribble / keyboard.
                TextField("Ask Jarvis…", text: $dictationText)
                    .onSubmit {
                        // Explicit tap is the wake; "Hey Jarvis ..."
                        // phrase is stripped if spoken (WakeWord.swift).
                        let raw = dictationText
                        dictationText = ""
                        let prompt = WakeWord.askAfterWakePhrase(in: raw) ?? raw
                        if !prompt.isEmpty {
                            model.ask(prompt: prompt, mode: .voice, source: .dictation)
                        }
                    }

                ForEach(QuickPrompt.all) { quickPrompt in
                    Button {
                        model.ask(quickPrompt: quickPrompt)
                    } label: {
                        Label(quickPrompt.title, systemImage: quickPrompt.systemImage)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                AnswerPagerView()

                Button {
                    model.requestStatus()
                } label: {
                    Label("Refresh status", systemImage: "arrow.clockwise")
                        .font(.footnote)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)

                NavigationLink {
                    ToolCatalogView()
                } label: {
                    Label("100 Tools", systemImage: "wrench.and.screwdriver")
                        .font(.footnote)
                }
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("Jarvis")
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(JarvisWatchModel())
}
