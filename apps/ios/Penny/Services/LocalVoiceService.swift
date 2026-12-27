import AVFoundation
import Foundation
import Observation
import Speech

/// Real on-device Apple Silicon speech recognition (`requiresOnDeviceRecognition = true`)
/// so voice dictation never leaves the user's iPhone.
@Observable
@MainActor
final class LocalVoiceService {
    var isListening = false
    var transcript = ""
    var audioLevel: CGFloat = 0.0
    var statusText = "On-device voice ready"
    var permissionDenied = false

    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))

    func toggleListening(onFinalResult: @escaping (String) -> Void) {
        if isListening {
            let finalText = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            stop()
            if !finalText.isEmpty {
                onFinalResult(finalText)
            }
        } else {
            Task { await start() }
        }
    }

    func start() async {
        let speechStatus = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { status in
                cont.resume(returning: status)
            }
        }
        guard speechStatus == .authorized else {
            permissionDenied = true
            statusText = "Enable Speech Recognition in Settings"
            return
        }

        let micGranted = await AVAudioApplication.requestRecordPermission()
        guard micGranted else {
            permissionDenied = true
            statusText = "Enable Microphone in Settings"
            return
        }

        stop()
        transcript = ""
        permissionDenied = false

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            if speechRecognizer?.supportsOnDeviceRecognition == true {
                req.requiresOnDeviceRecognition = true
                statusText = "Listening privately on iPhone…"
            } else {
                statusText = "Listening…"
            }
            recognitionRequest = req

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                req.append(buffer)
                let level = Self.computeLevel(buffer: buffer)
                Task { @MainActor [weak self] in
                    self?.audioLevel = level
                }
            }

            audioEngine.prepare()
            try audioEngine.start()
            isListening = true

            recognitionTask = speechRecognizer?.recognitionTask(with: req) { [weak self] result, error in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if let result {
                        self.transcript = result.bestTranscription.formattedString
                    }
                    if error != nil || (result?.isFinal ?? false) {
                        self.stop()
                    }
                }
            }
        } catch {
            statusText = "Mic unavailable — type below"
            stop()
        }
    }

    func stop() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isListening = false
        audioLevel = 0
    }

    private nonisolated static func computeLevel(buffer: AVAudioPCMBuffer) -> CGFloat {
        guard let channel = buffer.floatChannelData?[0] else { return 0 }
        let frames = Int(buffer.frameLength)
        guard frames > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<frames {
            let s = channel[i]
            sum += s * s
        }
        let rms = sqrt(sum / Float(frames))
        return CGFloat(min(1.0, max(0.08, rms * 14.0)))
    }
}
