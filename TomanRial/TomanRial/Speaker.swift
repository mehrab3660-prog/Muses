import AVFoundation
import SwiftUI

/// Reads Persian text aloud with AVSpeechSynthesizer (fa-IR voice when installed).
final class Speaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var speakingID: String?
    @Published var showVoiceNotice = false

    private let synth = AVSpeechSynthesizer()
    private var noticeShown = false

    override init() {
        super.init()
        synth.delegate = self
    }

    static var persianVoice: AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices()
        return voices.first { $0.language.lowercased().hasPrefix("fa") }
            ?? AVSpeechSynthesisVoice(language: "fa-IR")
    }

    func toggle(_ text: String, id: String) {
        if speakingID == id {
            synth.stopSpeaking(at: .immediate)
            speakingID = nil
            return
        }
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }

        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)

        let utterance = AVSpeechUtterance(string: text)
        if let fa = Self.persianVoice {
            utterance.voice = fa
        } else {
            // No Persian voice installed: fall back to an Arabic voice (same script) and tell the user once.
            utterance.voice = AVSpeechSynthesisVoice(language: "ar-SA") ?? AVSpeechSynthesisVoice(language: "ar-001")
            if !noticeShown {
                noticeShown = true
                showVoiceNotice = true
            }
        }
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
        speakingID = id
        synth.speak(utterance)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { self.speakingID = nil }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        DispatchQueue.main.async {
            if !self.synth.isSpeaking { self.speakingID = nil }
        }
    }
}
