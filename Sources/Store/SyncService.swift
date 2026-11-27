import CloudKit
import CryptoKit
import Foundation
import YoruBatonCore

/// 夫婦の2台をつなぐ同期。
///
/// 会員登録はしない。6桁のペアコードから作った鍵で中身を暗号化し、
/// CloudKit の公開データベースに置く。コードを知っている端末だけが読める。
///
/// 公開データベースでは、自分が作ったレコードしか書き換えられない。
/// そこで1台に1件ずつ（`side` 0 と 1）置き、押し出すのは自分の1件だけ、読み出しは両方。
/// 突き合わせは `SyncMerger` が行う。
///
/// iCloud にサインインしていない・通信できない・公開データベースが使えない、
/// のどれでも落ちない。そのときは端末の中だけで動き、状態だけを返す。
final class SyncService {
    enum SyncError: Error {
        case unavailable
        case emptyCode
        case encoding
    }

    private let containerIdentifier = "iCloud.com.shodai4.coupleshiftsleep"
    private let recordType = "PairState"
    private let payloadKey = "payload"
    private let updatedKey = "updatedAt"
    private let deviceKey = "deviceID"

    /// iCloud にサインインしているか。署名のないビルドでも落ちない。
    var isAvailable: Bool {
        FileManager.default.ubiquityIdentityToken != nil
    }

    private func database() -> CKDatabase? {
        guard isAvailable else { return nil }
        return CKContainer(identifier: containerIdentifier).publicCloudDatabase
    }

    // MARK: 押し出す

    func push(_ envelope: SyncEnvelope, code: String, side: Int) async throws {
        let normalized = PairCode.normalize(code)
        guard !normalized.isEmpty else { throw SyncError.emptyCode }
        guard let database = database() else { throw SyncError.unavailable }

        let payload = try seal(envelope, code: normalized)
        let recordID = CKRecord.ID(recordName: PairCode.recordName(for: normalized, side: side))
        let record: CKRecord
        if let existing = try? await database.record(for: recordID) {
            record = existing
        } else {
            record = CKRecord(recordType: recordType, recordID: recordID)
        }
        record[payloadKey] = payload
        record[updatedKey] = envelope.updatedAt
        record[deviceKey] = envelope.deviceID
        _ = try await database.save(record)
    }

    // MARK: 取り寄せる

    /// 両方の場所から読む。まだ無い・読めない場所は飛ばす。
    func pullAll(code: String) async throws -> [SyncEnvelope] {
        var result: [SyncEnvelope] = []
        var lastError: Error?
        for side in [0, 1] {
            do {
                if let envelope = try await pull(code: code, side: side) {
                    result.append(envelope)
                }
            } catch let error as CKError where error.code == .unknownItem {
                continue
            } catch {
                lastError = error
            }
        }
        if result.isEmpty, let lastError {
            throw lastError
        }
        return result
    }

    func pull(code: String, side: Int) async throws -> SyncEnvelope? {
        let normalized = PairCode.normalize(code)
        guard !normalized.isEmpty else { throw SyncError.emptyCode }
        guard let database = database() else { throw SyncError.unavailable }

        let recordID = CKRecord.ID(recordName: PairCode.recordName(for: normalized, side: side))
        do {
            let record = try await database.record(for: recordID)
            guard let payload = record[payloadKey] as? String else { return nil }
            return try open(payload, code: normalized)
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        }
    }

    /// 自分の分の共有データを消す（つながりをやめるとき）。
    /// 相手の分は相手が消す（公開データベースでは書き換えられない）。
    func deleteSharedData(code: String, side: Int) async {
        let normalized = PairCode.normalize(code)
        guard !normalized.isEmpty, let database = database() else { return }
        let recordID = CKRecord.ID(recordName: PairCode.recordName(for: normalized, side: side))
        _ = try? await database.deleteRecord(withID: recordID)
    }

    // MARK: 暗号化

    private func seal(_ envelope: SyncEnvelope, code: String) throws -> String {
        let data = try SyncCoder.encode(envelope)
        let key = SymmetricKey(data: PairCode.keyMaterial(for: code))
        let sealed = try AES.GCM.seal(data, using: key)
        guard let combined = sealed.combined else { throw SyncError.encoding }
        return combined.base64EncodedString()
    }

    private func open(_ payload: String, code: String) throws -> SyncEnvelope {
        guard let data = Data(base64Encoded: payload) else { throw SyncError.encoding }
        let key = SymmetricKey(data: PairCode.keyMaterial(for: code))
        let box = try AES.GCM.SealedBox(combined: data)
        let opened = try AES.GCM.open(box, using: key)
        return try SyncCoder.decode(opened)
    }
}
