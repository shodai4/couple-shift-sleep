import Foundation

/// 6桁のペアコード。会員登録の代わりに、この番号だけで2台をつなぐ。
///
/// コードは同期データの鍵にもなる。コードを知っている端末だけが中身を読める。
public enum PairCode {
    public static let length = 6

    /// 先頭が0にならない6桁をつくる。
    public static func random() -> String {
        var digits: [Int] = [Int.random(in: 1...9)]
        while digits.count < length {
            digits.append(Int.random(in: 0...9))
        }
        return make(from: digits)
    }

    /// 数字の並びからつくる（試験用）。6桁に満たない・超える場合は整える。
    public static func make(from digits: [Int]) -> String {
        var values = digits.prefix(length).map { min(max($0, 0), 9) }
        while values.count < length {
            values.append(0)
        }
        return values.map { String($0) }.joined()
    }

    /// 全角数字・空白・ハイフンを落として、数字6桁にそろえる。
    public static func normalize(_ raw: String) -> String {
        var result = ""
        for character in raw {
            if let digit = character.wholeNumberValue, digit >= 0, digit <= 9 {
                result.append(Character(String(digit)))
            }
        }
        return String(result.prefix(length))
    }

    public static func isValid(_ raw: String) -> Bool {
        // 6桁を超える入力（貼り付けの取り違えなど）は、切り詰めて通さない。
        var digits = ""
        for character in raw {
            if let digit = character.wholeNumberValue, digit >= 0, digit <= 9 {
                digits.append(Character(String(digit)))
            }
        }
        guard digits.count == length, let first = digits.first else { return false }
        return first != "0"
    }

    /// 表示用。「123 456」
    public static func formatted(_ raw: String) -> String {
        let code = normalize(raw)
        guard code.count == length else { return code }
        let head = code.prefix(3)
        let tail = code.suffix(3)
        return "\(head) \(tail)"
    }

    /// 画面に出すときの伏せ字。「••• 456」
    public static func masked(_ raw: String) -> String {
        let code = normalize(raw)
        guard code.count == length else { return code }
        return "••• \(code.suffix(3))"
    }

    /// 同期データの鍵。32バイト（AES-256 の鍵長）。
    public static func keyMaterial(for raw: String) -> Data {
        let code = normalize(raw)
        guard !code.isEmpty else { return Data() }
        return Data(PairDigest.sha256("yorubaton.pair.v1:\(code)"))
    }

    /// CloudKit のレコード名。コードそのものは残さない。
    ///
    /// 公開データベースでは、自分が作ったレコードしか書き換えられない。
    /// そのため1台に1件、`side` で場所を分ける（0 が先につないだ端末、1 があとから入れた端末）。
    public static func recordName(for raw: String, side: Int = 0) -> String {
        let code = normalize(raw)
        guard !code.isEmpty else { return "" }
        let digest = PairDigest.hex(PairDigest.sha256("yorubaton.record.v1:\(code)"))
        let base = "pair-" + String(digest.prefix(24))
        return side == 0 ? base : base + "-\(side)"
    }
}
