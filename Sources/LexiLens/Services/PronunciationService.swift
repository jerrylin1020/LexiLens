import AVFoundation
import Foundation

@MainActor
final class PronunciationService {
    static let shared = PronunciationService()

    private let synthesizer = AVSpeechSynthesizer()

    private init() {}

    func speak(_ text: String, accent: SpeechAccent = .us) {
        let word = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: word)
        utterance.voice = AVSpeechSynthesisVoice(language: accent.rawValue) ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.48
        utterance.volume = 0.9
        synthesizer.speak(utterance)
    }
}
