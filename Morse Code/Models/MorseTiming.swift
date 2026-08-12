import Foundation

struct MorseSignal: Equatable {
    let isOn: Bool
    let units: Int
}

struct MorseTiming {
    static func signals(for source: String) -> [MorseSignal] {
        let words = MorseCodec.normalize(source).components(separatedBy: "/")
        var signals: [MorseSignal] = []

        for (wordIndex, word) in words.enumerated() {
            let letters = word.split(whereSeparator: \.isWhitespace)
            for (letterIndex, letter) in letters.enumerated() {
                let symbols = letter.filter { $0 == "." || $0 == "-" }
                for (symbolIndex, symbol) in symbols.enumerated() {
                    signals.append(MorseSignal(isOn: true, units: symbol == "." ? 1 : 3))
                    if symbolIndex < symbols.count - 1 {
                        signals.append(MorseSignal(isOn: false, units: 1))
                    }
                }
                if letterIndex < letters.count - 1 {
                    signals.append(MorseSignal(isOn: false, units: 3))
                }
            }
            if wordIndex < words.count - 1 {
                signals.append(MorseSignal(isOn: false, units: 7))
            }
        }

        return signals
    }

    static func unitDuration(wpm: Double) -> TimeInterval {
        1.2 / max(wpm, 1)
    }
}
