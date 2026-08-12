import Foundation

struct MorseCodec {
    static let codes: [Character: String] = [
        "A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".",
        "F": "..-.", "G": "--.", "H": "....", "I": "..", "J": ".---",
        "K": "-.-", "L": ".-..", "M": "--", "N": "-.", "O": "---",
        "P": ".--.", "Q": "--.-", "R": ".-.", "S": "...", "T": "-",
        "U": "..-", "V": "...-", "W": ".--", "X": "-..-", "Y": "-.--",
        "Z": "--..",
        "0": "-----", "1": ".----", "2": "..---", "3": "...--", "4": "....-",
        "5": ".....", "6": "-....", "7": "--...", "8": "---..", "9": "----.",
        ".": ".-.-.-", ",": "--..--", "?": "..--..", "'": ".----.",
        "!": "-.-.--", "(": "-.--.", ")": "-.--.-", "&": ".-...",
        ":": "---...", ";": "-.-.-.", "=": "-...-", "+": ".-.-.",
        "-": "-....-", "_": "..--.-", "\"": ".-..-.", "$": "...-..-", "@": ".--.-."
    ]

    private static let characters = Dictionary(uniqueKeysWithValues: codes.map { ($0.value, $0.key) })

    static func encode(_ text: String) -> String {
        text.uppercased()
            .split(whereSeparator: \.isWhitespace)
            .map { word in
                word.compactMap { codes[$0] }.joined(separator: " ")
            }
            .filter { !$0.isEmpty }
            .joined(separator: " / ")
    }

    static func decode(_ source: String) -> String {
        normalize(source)
            .components(separatedBy: "/")
            .map { word in
                word.split(whereSeparator: \.isWhitespace)
                    .map { characters[String($0)].map(String.init) ?? "�" }
                    .joined()
            }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    static func unsupportedCharacters(in text: String) -> [Character] {
        Array(Set(text.uppercased().filter { !$0.isWhitespace && codes[$0] == nil })).sorted()
    }

    static func normalize(_ source: String) -> String {
        source
            .replacingOccurrences(of: "•", with: ".")
            .replacingOccurrences(of: "·", with: ".")
            .replacingOccurrences(of: "_", with: "-")
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: "—", with: "-")
    }
}
