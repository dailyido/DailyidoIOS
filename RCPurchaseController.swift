import SuperwallKit
import RevenueCat
import StoreKit

/// Hands Superwall paywall purchases and restores to RevenueCat.
/// Based on Superwall's v4 RevenueCat template: both SDKs use StoreKit 2
/// (their default), and Superwall passes the StoreKit 2 product through.
final class RCPurchaseController: PurchaseController {

    enum PurchasingError: LocalizedError {
        case sk2ProductNotFound

        var errorDescription: String? {
            "Superwall didn't pass a StoreKit 2 product to purchase."
        }
    }

    // MARK: - PurchaseController

    func purchase(product: SuperwallKit.StoreProduct) async -> PurchaseResult {
        do {
            guard let sk2Product = product.sk2Product else {
                throw PurchasingError.sk2ProductNotFound
            }
            let storeProduct = RevenueCat.StoreProduct(sk2Product: sk2Product)
            let result = try await Purchases.shared.purchase(product: storeProduct)

            if result.userCancelled {
                return .cancelled
            } else {
                return .purchased
            }
        } catch let error as ErrorCode {
            switch error {
            case .purchaseCancelledError:
                return .cancelled
            case .paymentPendingError:
                return .pending
            default:
                return .failed(error)
            }
        } catch {
            return .failed(error)
        }
    }

    func restorePurchases() async -> RestorationResult {
        do {
            _ = try await Purchases.shared.restorePurchases()
            return .restored
        } catch {
            return .failed(error)
        }
    }
}
