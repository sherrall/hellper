import SwiftUI

/// 反思输入区（手册页面 E 区域 E5）：
/// 多行输入框（白底、#E5E5E5 1px 边框、圆角 8pt、高 90pt、占位符 13pt 灰）
/// + 麦克风语音按钮（SpeechService 复用；权限拒绝降级为纯键盘输入）。
struct ReflectionInputField: View {
    @Binding var text: String
    @StateObject private var speech = SpeechService()

    @EnvironmentObject private var l10n: L10n
    @State private var inlineNotice: String?

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TextEditor(text: $text)
                .font(AppFont.body(14))
                .foregroundStyle(Color.helperTextPrimary)
                .scrollContentBackground(.hidden)
                .padding(AppSpacing.s)
                .frame(height: 90)
                .background(Color.helperCard)
                .overlay(
                    RoundedRectangle(cornerRadius: AppRadius.s, style: .continuous)
                        .strokeBorder(Color.helperTrack, lineWidth: 1)
                )
                .accessibilityLabel(l10n.t("Any thoughts or reflections?"))

            // 手册页面 E5：占位符（text 为空时显示，13pt 灰）
            if text.isEmpty {
                Text(l10n.t("Notes, feelings, or anything you want to remember..."))
                    .font(AppFont.caption(13))
                    .foregroundStyle(Color.helperTextSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(AppSpacing.s)
                    .padding(.trailing, 44)   // 让开右下角麦克风按钮
                    .allowsHitTesting(false)
            }

            micButton
                .padding(AppSpacing.s)
        }
        .overlay(alignment: .topLeading) {
            if let inlineNotice {
                Text(inlineNotice)
                    .font(AppFont.caption())
                    .foregroundStyle(Color.helperDanger)
                    .padding(.top, 96)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: inlineNotice)
    }

    // MARK: - Mic

    private var micButton: some View {
        Button {
            toggleRecording()
        } label: {
            Image(systemName: speech.isRecording ? "stop.circle.fill" : "mic.circle.fill")
                .font(.system(size: 28))
                .foregroundStyle(speech.isRecording ? Color.helperDanger : Color.helperPrimary)
        }
        .disabled(!speech.isAvailable && !speech.isRecording)
        .accessibilityLabel(speech.isRecording
                            ? l10n.t("Stop recording")
                            : l10n.t("Start dictation"))
    }

    private func toggleRecording() {
        if speech.isRecording {
            speech.stopRecording()
            return
        }
        Task {
            await speech.startRecording { partial in
                text = partial
            }
            if let error = speech.lastErrorMessage {
                // 权限拒绝 / 引擎失败：降级为纯文本输入，行内提示后自动消失
                inlineNotice = error
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                inlineNotice = nil
            }
        }
    }
}
