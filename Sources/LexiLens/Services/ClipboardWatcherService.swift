import AppKit
import Foundation

@MainActor
final class ClipboardWatcherService {
    static let shared = ClipboardWatcherService()

    private var timer: Timer?
    private var lastChangeCount: Int = 0
    private var onWordCopied: ((String) -> Void)?

    private init() {
        lastChangeCount = NSPasteboard.general.changeCount
    }

    func start(onWordCopied: @escaping (String) -> Void) {
        self.onWordCopied = onWordCopied
        stop()
        lastChangeCount = NSPasteboard.general.changeCount

        timer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkPasteboard()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func checkPasteboard() {
        let currentCount = NSPasteboard.general.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount

        guard let copiedString = NSPasteboard.general.string(forType: .string) else { return }
        let trimmed = copiedString.trimmingCharacters(in: .whitespacesAndNewlines)

        // Only trigger for single words or short phrases (1 to 3 words, length <= 35)
        let words = trimmed.split(separator: " ")
        guard words.count >= 1 && words.count <= 3, trimmed.count <= 35, trimmed.count >= 2 else { return }

        // Must contain alphabet characters
        let hasLetters = trimmed.rangeOfCharacter(from: .letters) != nil
        guard hasLetters else { return }

        onWordCopied?(trimmed)
    }
}
