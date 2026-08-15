import Foundation

actor InstantTranslationService {
    static let shared = InstantTranslationService()
    private var cache: [String: String] = [:]

    func translate(passage: String) async -> String? {
        let trimmed = passage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let cached = cache[trimmed] {
            return cached
        }

        guard let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=zh-TW&dt=t&q=\(encoded)") else {
            return nil
        }

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 2.5
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                return nil
            }

            if let root = try? JSONSerialization.jsonObject(with: data) as? [Any],
               let sentences = root.first as? [[Any]] {
                var fullTranslation = ""
                for sentence in sentences {
                    if let text = sentence.first as? String {
                        fullTranslation += text
                    }
                }
                let converted = SimplifiedToTraditionalConverter.convert(fullTranslation)
                if !converted.isEmpty {
                    cache[trimmed] = converted
                    return converted
                }
            }
        } catch {
            return nil
        }
        return nil
    }
}
