import XCTest
@testable import YoruBatonCore

final class PairCodeTests: XCTestCase {
    func testRandomCodeIsSixDigitsAndNotLeadingZero() {
        for _ in 0..<200 {
            let code = PairCode.random()
            XCTAssertEqual(code.count, 6)
            XCTAssertTrue(PairCode.isValid(code), code)
            XCTAssertNotEqual(code.first, "0")
        }
    }

    func testNormalizeAcceptsSpacesAndFullWidthDigits() {
        XCTAssertEqual(PairCode.normalize("123 456"), "123456")
        XCTAssertEqual(PairCode.normalize("123-456"), "123456")
        XCTAssertEqual(PairCode.normalize("１２３ ４５６"), "123456")
        XCTAssertEqual(PairCode.normalize(" code: 789012 "), "789012")
    }

    func testValidity() {
        XCTAssertTrue(PairCode.isValid("123456"))
        XCTAssertFalse(PairCode.isValid("023456"))
        XCTAssertFalse(PairCode.isValid("12345"))
        XCTAssertFalse(PairCode.isValid("1234567"))
        XCTAssertFalse(PairCode.isValid(""))
        XCTAssertFalse(PairCode.isValid("abcdef"))
    }

    func testFormattedAndMasked() {
        XCTAssertEqual(PairCode.formatted("123456"), "123 456")
        XCTAssertEqual(PairCode.formatted("123 456"), "123 456")
        XCTAssertEqual(PairCode.masked("123456"), "••• 456")
    }

    func testMakeFillsShortInput() {
        XCTAssertEqual(PairCode.make(from: [1, 2]), "120000")
        XCTAssertEqual(PairCode.make(from: []), "000000")
        XCTAssertEqual(PairCode.make(from: [9, 8, 7, 6, 5, 4, 3]), "987654")
    }

    func testKeyMaterialIs32BytesAndDeterministic() {
        let first = PairCode.keyMaterial(for: "123 456")
        let second = PairCode.keyMaterial(for: "123456")
        XCTAssertEqual(first.count, 32)
        XCTAssertEqual(first, second)
        XCTAssertNotEqual(first, PairCode.keyMaterial(for: "123457"))
    }

    func testRecordNameHidesTheCode() {
        let name = PairCode.recordName(for: "123456")
        XCTAssertTrue(name.hasPrefix("pair-"))
        XCTAssertEqual(name.count, 5 + 24)
        XCTAssertFalse(name.contains("123456"))
        XCTAssertEqual(name, PairCode.recordName(for: "123 456"))
        XCTAssertNotEqual(name, PairCode.recordName(for: "654321"))
    }

    func testRecordNamesDifferPerDevice() {
        // 公開データベースでは自分の記録しか書き換えられないので、1台に1件ずつ置く。
        let host = PairCode.recordName(for: "123456", side: 0)
        let guest = PairCode.recordName(for: "123456", side: 1)
        XCTAssertNotEqual(host, guest)
        XCTAssertEqual(guest, host + "-1")
        XCTAssertFalse(guest.contains("123456"))
        XCTAssertEqual(host, PairCode.recordName(for: "123 456", side: 0))
    }

    func testEmptyCodeHasNoKey() {
        XCTAssertTrue(PairCode.keyMaterial(for: "  ").isEmpty)
        XCTAssertEqual(PairCode.recordName(for: ""), "")
    }

    func testSHA256KnownVectors() {
        XCTAssertEqual(
            PairDigest.hex(PairDigest.sha256("")),
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        )
        XCTAssertEqual(
            PairDigest.hex(PairDigest.sha256("abc")),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        )
        XCTAssertEqual(
            PairDigest.hex(PairDigest.sha256("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq")),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
        )
    }

    func testSHA256LongInputCrossesBlockBoundary() {
        let text = String(repeating: "a", count: 1000)
        XCTAssertEqual(
            PairDigest.hex(PairDigest.sha256(text)),
            "41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3"
        )
    }
}
