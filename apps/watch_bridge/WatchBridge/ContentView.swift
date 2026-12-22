import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: JarvisWatchModel
    @State private var dictationText = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                StatusView()

                // Tapping opens watch dictation / scribble / keyboard.
                TextField("Ask Jarvis…", text: $dictationText)
                    .onSubmit {
                        let prompt = dictationText
                        dictationText = ""
                        model.ask(prompt: prompt, mode: .voice, source: .dictation)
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
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("Jarvis")
    }
}

#Preview {
    ContentView()
        .environmentObject(JarvisWatchModel())
}
