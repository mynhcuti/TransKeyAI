import XCTest
@testable import TransKeyCore

final class VietnameseTelexEngineTests: XCTestCase {
    private let engine = VietnameseTelexEngine()

    private func typeWord(_ keys: String) -> String {
        var word = ""
        for ch in keys {
            word = engine.process(word: word, input: ch)
        }
        return word
    }

    func testCommonVietnameseWords() {
        XCTAssertEqual(typeWord("chaof"), "chào")
        XCTAssertEqual(typeWord("banj"), "bạn")
        XCTAssertEqual(typeWord("cos"), "có")
        XCTAssertEqual(typeWord("muoons"), "muốn")
        XCTAssertEqual(typeWord("laapj"), "lập")
        XCTAssertEqual(typeWord("ddooij"), "đội")
        XCTAssertEqual(typeWord("cungf"), "cùng")
        XCTAssertEqual(typeWord("tooi"), "tôi")
        XCTAssertEqual(typeWord("khoong"), "không")
        XCTAssertEqual(typeWord("khoer"), "khỏe")
    }

    func testComplexVowelClustersAndQuGiGlides() {
        XCTAssertEqual(typeWord("nguowif"), "người")
        XCTAssertEqual(typeWord("dduowcj"), "được")
        XCTAssertEqual(typeWord("nuowcs"), "nước")
        XCTAssertEqual(typeWord("quar"), "quả")
        XCTAssertEqual(typeWord("gias"), "giá")
        XCTAssertEqual(typeWord("gif"), "gì")
        XCTAssertEqual(typeWord("tieengs"), "tiếng")
    }

    func testGamingAndEnglishWordsWithDoubleKeyUndo() {
        XCTAssertEqual(typeWord("boss"), "boss")
        XCTAssertEqual(typeWord("buff"), "buff")
        XCTAssertEqual(typeWord("miss"), "miss")
        XCTAssertEqual(typeWord("gank"), "gank")
        XCTAssertEqual(typeWord("team"), "team")
        XCTAssertEqual(typeWord("gg"), "gg")
    }

    func testToneRemovalWithZ() {
        XCTAssertEqual(typeWord("banjz"), "ban")
        XCTAssertEqual(typeWord("tieengsz"), "tiêng")
    }

    func testUppercasePreservation() {
        XCTAssertEqual(typeWord("Ddi"), "Đi")
        XCTAssertEqual(typeWord("CHAOF"), "CHÀO")
        XCTAssertEqual(typeWord("W"), "Ư")
    }

    func testModifierUndo() {
        XCTAssertEqual(typeWord("aaa"), "aa")
        XCTAssertEqual(typeWord("ddd"), "dd")
    }
}
