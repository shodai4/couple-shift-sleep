import Foundation
import StoreKit

/// 買い切りの Pro。夫婦の同期と全ウィジェットを開ける。
@MainActor
final class ProStore: ObservableObject {
    static let productID = "com.shodai4.coupleshiftsleep.pro"

    @Published private(set) var product: Product?
    @Published private(set) var isPurchased = false
    @Published private(set) var isLoading = false
    @Published private(set) var message: String?

    /// 購入状態が変わったことをアプリ本体へ知らせる。
    var onEntitlementChange: (() -> Void)?

    var displayPrice: String? { product?.displayPrice }

    func load() async {
        await refreshEntitlements()
        do {
            let products = try await Product.products(for: [ProStore.productID])
            product = products.first
        } catch {
            product = nil
        }
    }

    func purchase() async {
        guard let product else {
            message = "商品の情報を取得できませんでした。通信の状態を確かめてください。"
            return
        }
        isLoading = true
        defer { isLoading = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    await refreshEntitlements()
                case .unverified:
                    message = "購入の確認ができませんでした。"
                }
            case .userCancelled:
                break
            case .pending:
                message = "購入の承認待ちです。承認されると使えるようになります。"
            @unknown default:
                break
            }
        } catch {
            message = "購入できませんでした。時間をおいて試してください。"
        }
    }

    func restore() async {
        isLoading = true
        defer { isLoading = false }
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            if !isPurchased {
                message = "購入した記録が見つかりませんでした。"
            }
        } catch {
            message = "復元できませんでした。時間をおいて試してください。"
        }
    }

    func clearMessage() {
        message = nil
    }

    private func refreshEntitlements() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == ProStore.productID,
               transaction.revocationDate == nil {
                owned = true
            }
        }
        if owned != isPurchased {
            isPurchased = owned
            onEntitlementChange?()
        }
    }
}

// MARK: - ビルドの種類

/// 試すための切り替えを出してよいビルドか。
///
/// 開発中と TestFlight（sandbox のレシート）だけに出す。App Store から入れた版では
/// 出さないので、審査で「無料でProが使える」と見られることはない。
enum BuildChannel {
    static var isSandbox: Bool {
        Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
    }

    static var allowsProPreview: Bool {
        #if DEBUG
        return true
        #else
        return isSandbox
        #endif
    }
}
