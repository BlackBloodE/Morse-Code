import Foundation

enum ProtectedTermPolicy {
    case allASCIITerms
    case decodedSource
}

enum ProtectedTermsError: LocalizedError {
    case missing(String)

    var errorDescription: String? {
        switch self {
        case .missing(let term): "本地模型未保留特殊術語：\(term)"
        }
    }
}

struct ProtectedTerms {
    private static let morseTerms: Set<String> = [
        "SOS", "CQ", "QRA", "QRL", "QRM", "QRN", "QRO", "QRP", "QRT",
        "QRZ", "QSL", "QSO", "QSY", "QTH"
    ]

    let prompt: String
    private let replacements: [(placeholder: String, original: String)]

    init(_ source: String, policy: ProtectedTermPolicy = .allASCIITerms) {
        var prompt = ""
        var replacements: [(String, String)] = []
        var term = ""

        func appendTerm() {
            guard !term.isEmpty else { return }
            if Self.shouldProtect(term, policy: policy) {
                let placeholder = "ZXQMORSETERM\(replacements.count)QXZ"
                prompt += placeholder
                replacements.append((placeholder, term))
            } else {
                prompt += term
            }
            term = ""
        }

        for character in source {
            if character.isASCIITermCharacter {
                term.append(character)
            } else {
                appendTerm()
                prompt.append(character)
            }
        }
        appendTerm()

        self.prompt = prompt
        self.replacements = replacements
    }

    private static func shouldProtect(_ term: String, policy: ProtectedTermPolicy) -> Bool {
        switch policy {
        case .allASCIITerms:
            return true
        case .decodedSource:
            let hasLetter = term.contains(where: \.isLetter)
            let hasNumber = term.contains(where: \.isNumber)
            return morseTerms.contains(term.uppercased()) || hasNumber || (hasLetter && hasNumber)
        }
    }

    func restoring(_ output: String) throws -> String {
        var restored = output
        for replacement in replacements {
            guard let range = restored.range(of: replacement.placeholder, options: .caseInsensitive) else {
                throw ProtectedTermsError.missing(replacement.original)
            }
            restored.replaceSubrange(range, with: replacement.original)
        }
        return restored
    }
}

private extension Character {
    var isASCIITermCharacter: Bool {
        guard unicodeScalars.count == 1, let scalar = unicodeScalars.first else { return false }
        return scalar.value < 128 && (isLetter || isNumber)
    }
}
