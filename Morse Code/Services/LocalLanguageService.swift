import Foundation
import FoundationModels
import Observation

enum MorseTextStrategy: String, CaseIterable, Identifiable {
    case english = "轉英文"
    case romanized = "轉拼音"

    var id: Self { self }
}

enum NaturalLanguageTarget: String, CaseIterable, Identifiable {
    case system = "系統語言"
    case traditionalChinese = "繁體中文"
    case english = "英文"
    case japanese = "日文"

    var id: Self { self }

    var promptName: String {
        switch self {
        case .system: Locale.current.identifier
        case .traditionalChinese: "Traditional Chinese"
        case .english: "English"
        case .japanese: "Japanese"
        }
    }
}

enum LocalLanguageError: LocalizedError {
    case unavailable(String)

    var errorDescription: String? {
        switch self {
        case .unavailable(let message): message
        }
    }
}

@MainActor
@Observable
final class LocalLanguageService {
    private let model = SystemLanguageModel.default
    var isProcessing = false

    var availabilityMessage: String {
        switch model.availability {
        case .available:
            "本地語言模型已就緒"
        case .unavailable(.deviceNotEligible):
            "此 iPhone 不支援 Apple Intelligence"
        case .unavailable(.appleIntelligenceNotEnabled):
            "請先在設定中開啟 Apple Intelligence"
        case .unavailable(.modelNotReady):
            "本地語言模型仍在準備中"
        @unknown default:
            "本地語言模型目前無法使用"
        }
    }

    var isAvailable: Bool {
        model.availability == .available
    }

    func prepareForMorse(_ text: String, strategy: MorseTextStrategy) async throws -> String {
        try ensureAvailable()
        isProcessing = true
        defer { isProcessing = false }

        let protectedTerms = ProtectedTerms(text)
        let task = switch strategy {
        case .english:
            "Translate the input into concise natural English."
        case .romanized:
            "Romanize the input using Latin letters appropriate to its language, such as Hanyu Pinyin without tone marks or Japanese Hepburn romanization."
        }
        let session = LanguageModelSession(
            model: model,
            instructions: "You prepare text for International Morse code. Preserve every token beginning with ZXQMORSETERM and ending with QXZ exactly; never translate, expand, or explain it. Return only ASCII letters, digits, spaces, placeholders, and common punctuation. Do not explain your answer."
        )
        let response = try await session.respond(to: "\(task) Preserve the meaning and names. Input: \(protectedTerms.prompt)")
        return try protectedTerms.restoring(cleaned(response.content))
    }

    func naturalLanguage(from decodedSource: String, target: NaturalLanguageTarget) async throws -> String {
        try ensureAvailable()
        isProcessing = true
        defer { isProcessing = false }

        let protectedTerms = ProtectedTerms(decodedSource, policy: .decodedSource)
        let session = LanguageModelSession(
            model: model,
            instructions: "You interpret text decoded from International Morse code. It may be English or romanized Chinese, Japanese, or another language. Preserve every token beginning with ZXQMORSETERM and ending with QXZ exactly; never expand or explain it. Return only a fluent natural-language rendering. Do not explain your answer."
        )
        let response = try await session.respond(
            to: "Render this decoded source as natural language in \(target.promptName): \(protectedTerms.prompt)"
        )
        return try protectedTerms.restoring(cleaned(response.content))
    }

    private func ensureAvailable() throws {
        guard isAvailable else {
            throw LocalLanguageError.unavailable(availabilityMessage)
        }
    }

    private func cleaned(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"“”"))
    }
}
