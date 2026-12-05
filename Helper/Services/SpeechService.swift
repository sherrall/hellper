import Foundation
import AVFoundation
import Speech

/// 语音转文字服务：SFSpeechRecognizer + AVAudioEngine，实时回传部分识别结果。
/// 权限拒绝 / 引擎失败时通过 lastErrorMessage 通知调用方降级为纯文本输入。
/// v1.1.0 起由 @Observable 迁移为 ObservableObject（iOS 16 兼容）。
@MainActor
final class SpeechService: ObservableObject {
    /// 语音识别在当前设备上是否可用（决定 UI 是否隐藏麦克风按钮）。
    let isAvailable: Bool

    @Published var isRecording = false
    @Published var lastErrorMessage: String?

    private let audioEngine = AVAudioEngine()
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var onText: ((String) -> Void)?

    init() {
        let locale = Self.recognitionLocale()
        let recognizer = SFSpeechRecognizer(locale: locale)
            ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
        speechRecognizer = recognizer
        isAvailable = recognizer != nil
    }

    /// 语音识别 locale 与 App 语言联动（手册拍板）：
    /// zh → zh-CN、pt → pt-BR、en/system → 跟随 Locale.current，识别器缺失时回退 en-US。
    private static func recognitionLocale() -> Locale {
        switch AppLanguage.stored {
        case .zhHans: return Locale(identifier: "zh-CN")
        case .ptBR: return Locale(identifier: "pt-BR")
        case .en: return Locale.current
        case .system: return Locale.current
        }
    }

    // MARK: - Permissions

    private func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            // AVAudioApplication.requestRecordPermission 需 iOS 17；iOS 16 用
            // AVAudioSession 旧 API（已 deprecated 但正常工作）。
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    private func requestSpeechPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    // MARK: - Recording

    /// 开始录音识别；partial 结果通过 onText 回传（主线程）。
    func startRecording(onText: @escaping (String) -> Void) async {
        guard !isRecording else { return }
        guard let speechRecognizer, speechRecognizer.isAvailable else {
            lastErrorMessage = L10n.shared.t("Speech recognition is unavailable right now.")
            return
        }
        self.onText = onText
        lastErrorMessage = nil

        let microphoneGranted = await requestMicrophonePermission()
        guard microphoneGranted else {
            lastErrorMessage = L10n.shared.t("Microphone access was denied. Type your entry instead.")
            return
        }
        let speechGranted = await requestSpeechPermission()
        guard speechGranted else {
            lastErrorMessage = L10n.shared.t("Speech recognition permission was denied. Type your entry instead.")
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            // 设备支持本地识别时强制本地执行，语音不出设备
            if speechRecognizer.supportsOnDeviceRecognition {
                request.requiresOnDeviceRecognition = true
            }
            recognitionRequest = request

            recognitionTask = speechRecognizer.recognitionTask(with: request) { [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let isFinal = result?.isFinal ?? false
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if let text {
                        self.onText?(text)
                    }
                    if isFinal || error != nil {
                        if let error {
                            self.lastErrorMessage = error.localizedDescription
                        }
                        self.stopRecording()
                    }
                }
            }

            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true
        } catch {
            lastErrorMessage = error.localizedDescription
            stopRecording()
        }
    }

    /// 停止录音并释放资源。
    func stopRecording() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(
            false,
            options: .notifyOthersOnDeactivation
        )
    }
}
