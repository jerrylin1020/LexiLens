import Foundation
import AppKit
import Vision

@MainActor
final class OCRLookupService {
    static let shared = OCRLookupService()
    private var isCapturing = false

    func captureAndRecognize(completion: @escaping (String?) -> Void) {
        guard !isCapturing else { return }
        isCapturing = true

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("lexilens_ocr_\(UUID().uuidString).png")

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            // -i: interactive area selection mode
            // -s: mouse selection only
            // -x: mute shutter sound
            process.arguments = ["-i", "-s", "-x", tempURL.path]

            do {
                try process.run()
                process.waitUntilExit()
            } catch {
                DispatchQueue.main.async {
                    self?.isCapturing = false
                    completion(nil)
                }
                return
            }

            guard FileManager.default.fileExists(atPath: tempURL.path),
                  let image = NSImage(contentsOf: tempURL),
                  let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                try? FileManager.default.removeItem(at: tempURL)
                DispatchQueue.main.async {
                    self?.isCapturing = false
                    completion(nil)
                }
                return
            }

            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["en-US", "zh-Hant", "zh-Hans"]

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
                let observations = request.results ?? []
                let recognizedStrings = observations
                    .compactMap { $0.topCandidates(1).first?.string }
                    .joined(separator: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)

                try? FileManager.default.removeItem(at: tempURL)

                DispatchQueue.main.async {
                    self?.isCapturing = false
                    if !recognizedStrings.isEmpty {
                        completion(recognizedStrings)
                    } else {
                        completion(nil)
                    }
                }
            } catch {
                try? FileManager.default.removeItem(at: tempURL)
                DispatchQueue.main.async {
                    self?.isCapturing = false
                    completion(nil)
                }
            }
        }
    }
}
