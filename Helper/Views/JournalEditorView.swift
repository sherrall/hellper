import SwiftUI
import SwiftData

/// 日记编辑器：文本输入 + 类型选择 + MoodPicker + 麦克风语音转文字（不可用时按钮隐藏）。
struct JournalEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var text = ""
    @State private var type: JournalEntryType = .gratitude
    @State private var moods: Set<String> = []
    @State private var speech = SpeechService()
    @State private var liveTranscript = ""
    @State private var recordedFinalText = ""

    private var canSave: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.l) {
                    TextEditor(text: $text)
                        .font(AppFont.body())
                        .frame(minHeight: 180)
                        .padding(AppSpacing.s)
                        .background(Color.helperCard)
                        .clipShape(RoundedRectangle(cornerRadius: AppRadius.m, style: .continuous))
                        .overlay(alignment: .topLeading) {
                            if text.isEmpty {
                                Text("How was your day?")
                                    .font(AppFont.body())
                                    .foregroundStyle(Color.helperTextTertiary)
                                    .padding(AppSpacing.m)
                                    .allowsHitTesting(false)
                            }
                        }

                    Picker("Type", selection: $type) {
                        ForEach(JournalEntryType.allCases) { entryType in
                            Text(entryType.label).tag(entryType)
                        }
                    }
                    .pickerStyle(.segmented)

                    MoodPicker(selection: $moods, allowsMultipleSelection: true)

                    micSection

                    if let message = speech.lastErrorMessage {
                        Text(message)
                            .font(AppFont.caption())
                            .foregroundStyle(Color.helperDanger)
                    }
                }
                .padding(AppSpacing.screenPadding)
            }
            .background(Color.helperBg)
            .navigationTitle("New Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        speech.stopRecording()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .font(AppFont.heading())
                        .disabled(!canSave)
                }
            }
            .onDisappear {
                speech.stopRecording()
            }
            .onChange(of: speech.isRecording) { _, isRecording in
                if !isRecording && !liveTranscript.isEmpty {
                    appendTranscript()
                }
            }
        }
        .presentationDetents([.large])
    }

    // MARK: - Mic Section

    @ViewBuilder
    private var micSection: some View {
        if speech.isAvailable {
            VStack(alignment: .leading, spacing: AppSpacing.s) {
                Button {
                    toggleRecording()
                } label: {
                    HStack(spacing: AppSpacing.s) {
                        Image(systemName: speech.isRecording ? "stop.circle.fill" : "mic.fill")
                            .font(.system(size: 16, weight: .semibold))
                        Text(speech.isRecording ? "Stop recording" : "Dictate")
                            .font(AppFont.heading(15))
                    }
                    .foregroundStyle(speech.isRecording ? Color.white : Color.helperPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(speech.isRecording ? Color.helperDanger : Color.helperPrimary.opacity(0.12))
                    .clipShape(Capsule())
                }
                .accessibilityLabel(speech.isRecording ? "Stop recording" : "Start dictation")

                if !liveTranscript.isEmpty {
                    Text(liveTranscript)
                        .font(AppFont.callout())
                        .italic()
                        .foregroundStyle(Color.helperTextSecondary)
                        .padding(AppSpacing.s)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.helperCardPressed)
                        .clipShape(RoundedRectangle(cornerRadius: AppRadius.m, style: .continuous))
                }
            }
        }
    }

    // MARK: - Actions

    private func toggleRecording() {
        if speech.isRecording {
            speech.stopRecording()
        } else {
            liveTranscript = ""
            Task {
                await speech.startRecording { partial in
                    liveTranscript = partial
                }
            }
        }
    }

    private func appendTranscript() {
        let trimmed = liveTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            text += text.isEmpty ? trimmed : " " + trimmed
        }
        liveTranscript = ""
    }

    private func save() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        context.insert(JournalEntry(
            date: Date(),
            text: trimmed,
            type: type.rawValue,
            moods: Array(moods)
        ))
        try? context.save()
        dismiss()
    }
}
