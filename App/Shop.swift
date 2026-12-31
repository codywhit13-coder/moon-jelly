import MoonJellyRules
import Observation
import StoreKit
import UIKit

/// Sells the shop skins through Apple. They only change how the jelly looks.
@MainActor
@Observable
final class Shop {
    enum Note {
        case bought, waiting, failed, unreachable, restored, restoreFailed, nothingToRestore
    }

    /// False hides the shop. Set in `Support/Skins.xcconfig`.
    let isOpen: Bool
    /// In the player's own currency. Empty until Apple has answered.
    private(set) var prices: [JellyColor: String] = [:]
    private(set) var isLoadingPrices = false
    private(set) var owned: Set<JellyColor>
    /// True while a purchase or a restore is under way.
    private(set) var isBusy = false
    /// What came of the last purchase or restore.
    var note: Note?
    /// Called when a refund takes a skin back.
    @ObservationIgnored var tookBack: () -> Void = {}

    private let settings: PlayerSettings
    @ObservationIgnored private var products: [JellyColor: Product] = [:]

    init(isOpen: Bool, settings: PlayerSettings) {
        self.isOpen = isOpen
        self.settings = settings
        owned = settings.ownedSkins
        #if DEBUG
            prices = SampleShop.prices
            if SampleShop.startsEmpty {
                settings.ownedSkins = []
                owned = []
            }
        #endif
    }

    /// Screen Time can turn purchases off.
    var canBuy: Bool {
        #if DEBUG
            if SampleShop.isOn { return true }
        #endif
        return AppStore.canMakePayments
    }

    /// Purchases that finish later, such as one that needed approval, one made on another device, or a refund.
    func watchPurchases() async {
        guard isOpen, !isSample else { return }
        for await result in Transaction.updates { await settle(result) }
    }

    /// Looks for purchases made on other devices, and asks Apple for the prices.
    func refresh() async {
        guard isOpen, !isSample else { return }
        await findPurchases()
        await loadPrices()
    }

    func loadPrices() async {
        guard isOpen, !isSample, prices.isEmpty, !isLoadingPrices else { return }
        isLoadingPrices = true
        defer { isLoadingPrices = false }
        let found = (try? await Product.products(for: JellyColor.allCases.compactMap(\.productID))) ?? []
        for product in found {
            guard let skin = JellyColor(productID: product.id) else { continue }
            products[skin] = product
            prices[skin] = product.displayPrice
        }
    }

    /// Apple shows the price again and asks for a confirmation. True if the skin was bought.
    func buy(_ skin: JellyColor) async -> Bool {
        guard !isBusy else { return false }
        isBusy = true
        note = nil
        defer { isBusy = false }
        #if DEBUG
            if SampleShop.isOn {
                note = SampleShop.buy()
                if note == .bought { own(skin) }
                return note == .bought
            }
        #endif
        guard let product = products[skin], let window = Self.window else {
            note = .unreachable
            return false
        }
        do {
            switch try await product.purchase(confirmIn: window) {
            case .success(let result):
                await settle(result)
                note = owned.contains(skin) ? .bought : .failed
            case .pending: note = .waiting
            case .userCancelled: break
            @unknown default: note = .failed
            }
        } catch {
            note = .failed
        }
        return note == .bought
    }

    /// Purchases come back by themselves on a new device. This is for when they do not.
    func restore() async {
        guard !isBusy else { return }
        isBusy = true
        note = nil
        defer { isBusy = false }
        if !isSample {
            do { try await AppStore.sync() } catch {
                if case StoreKitError.userCancelled = error { return }
                note = .restoreFailed
                return
            }
            await findPurchases()
        }
        note = owned.isEmpty ? .nothingToRestore : .restored
    }

    private func findPurchases() async {
        for await result in Transaction.currentEntitlements { await settle(result) }
        // A missing answer never takes a skin away, because the player may be offline. Only a refund does.
        for skin in owned {
            guard let id = skin.productID, let result = await Transaction.latest(for: id) else { continue }
            await settle(result)
        }
    }

    private func settle(_ result: VerificationResult<Transaction>) async {
        // Anything that Apple did not sign is ignored.
        guard case .verified(let purchase) = result, let skin = JellyColor(productID: purchase.productID) else { return }
        if purchase.revocationDate == nil {
            own(skin)
        } else if owned.contains(skin), await !isPaidFor(purchase.productID) {
            owned.remove(skin)
            settings.ownedSkins = owned
            tookBack()
        }
        // The skin is saved, so Apple can stop sending this purchase.
        await purchase.finish()
    }

    /// A skin can be refunded and then bought again, and news of the refund may come last.
    private func isPaidFor(_ productID: String) async -> Bool {
        for await result in Transaction.currentEntitlements {
            if case .verified(let purchase) = result, purchase.productID == productID, purchase.revocationDate == nil {
                return true
            }
        }
        return false
    }

    private func own(_ skin: JellyColor) {
        guard owned.insert(skin).inserted else { return }
        settings.ownedSkins = owned
        if note == .waiting { note = .bought }
    }

    private var isSample: Bool {
        #if DEBUG
            return SampleShop.isOn
        #else
            return false
        #endif
    }

    private static var window: UIWindowScene? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
    }
}

#if DEBUG
    /// Stands in for Apple in the device tests, where nothing can be bought. Turned on with `-sampleShop`.
    @MainActor
    enum SampleShop {
        private static let kind = UserDefaults.standard.string(forKey: "sampleShop")
        static let isOn = kind != nil
        /// Forgets what an earlier test bought.
        static let startsEmpty = kind == "open"

        /// "offline" has no prices.
        static var prices: [JellyColor: String] {
            guard isOn, kind != "offline" else { return [:] }
            return Dictionary(uniqueKeysWithValues: JellyColor.allCases.filter(\.isForSale).map { ($0, "$2.99") })
        }

        /// "waiting" needs approval first, as with Apple's Ask to Buy.
        static func buy() -> Shop.Note { kind == "waiting" ? .waiting : .bought }
    }
#endif
