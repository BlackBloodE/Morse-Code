import XCTest
@testable import Morse_Code

final class MorseCodecTests: XCTestCase {
    func testKnownEncodingAndDecoding() {
        XCTAssertEqual(MorseCodec.encode("SOS 2026"), "... --- ... / ..--- ----- ..--- -....")
        XCTAssertEqual(MorseCodec.decode("... --- ... / ..--- ----- ..--- -...."), "SOS 2026")
    }

    func testInputNormalization() {
        XCTAssertEqual(MorseCodec.decode("••• ——— •••"), "SOS")
    }

    func testProtectedTermsSurviveLanguageConversion() throws {
        let terms = ProtectedTerms("SOS 東京 A7IV")
        XCTAssertEqual(
            try terms.restoring("ZXQMORSETERM0QXZ Tokyo ZXQMORSETERM1QXZ"),
            "SOS Tokyo A7IV"
        )
    }

    func testDecodedSourceProtectsTermsButLeavesLanguageAvailable() throws {
        let terms = ProtectedTerms("SOS MEET A7IV AT 2026", policy: .decodedSource)
        XCTAssertTrue(terms.prompt.contains("MEET"))
        XCTAssertTrue(terms.prompt.contains("AT"))
        XCTAssertFalse(terms.prompt.contains("SOS"))
        XCTAssertFalse(terms.prompt.contains("A7IV"))
        XCTAssertFalse(terms.prompt.contains("2026"))
        XCTAssertEqual(
            try terms.restoring("ZXQMORSETERM0QXZ rendezvous ZXQMORSETERM1QXZ at ZXQMORSETERM2QXZ"),
            "SOS rendezvous A7IV at 2026"
        )
    }

    func testTimingUsesInternationalSpacing() {
        XCTAssertEqual(
            MorseTiming.signals(for: ".- -... / ."),
            [
                MorseSignal(isOn: true, units: 1),
                MorseSignal(isOn: false, units: 1),
                MorseSignal(isOn: true, units: 3),
                MorseSignal(isOn: false, units: 3),
                MorseSignal(isOn: true, units: 3),
                MorseSignal(isOn: false, units: 1),
                MorseSignal(isOn: true, units: 1),
                MorseSignal(isOn: false, units: 1),
                MorseSignal(isOn: true, units: 1),
                MorseSignal(isOn: false, units: 1),
                MorseSignal(isOn: true, units: 1),
                MorseSignal(isOn: false, units: 7),
                MorseSignal(isOn: true, units: 1)
            ]
        )
    }
}
