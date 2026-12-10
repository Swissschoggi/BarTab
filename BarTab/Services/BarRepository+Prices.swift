import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Price Actions

    func addPrice(
        to bar: Bar,
        drink: Drink,
        brand: String?,
        size: DrinkSize,
        amount: Decimal,
        currency: String? = nil,
        style: String? = nil,
        serving: ServingMethod? = nil,
        reportedBy user: User
    ) async -> Bool {

        let price = Price(
            id: UUID(),
            barID: bar.id,
            drink: drink,
            brand: brand,
            size: size,
            amount: amount,
            currency: currency ?? Currency.defaultCurrency.rawValue,
            reportedAt: Date(),
            reportedBy: user.id,
            style: style,
            serving: serving
        )

        do {
            try await SupabaseClient.shared.addPrice(price)
            self.prices.append(price)
            recomputePriceLevels()
            checkBadgesAfterContribution(for: user)

            let myPriceCount = prices.filter { $0.reportedBy == user.id }.count
            if myPriceCount == 1 {
                toastCenter?.show(
                    String(localized: "First price added! 🎉 You're helping the community."),
                    kind: .success
                )
            }
            return true
        } catch {
            toastCenter?.showError(error)
            return false
        }
    }

    func deletePrice(
        _ price: Price,
        reportedBy user: User
    ) async {
        guard user.isAdmin || price.reportedBy == user.id else { return }

        do {
            try await SupabaseClient.shared.deletePrice(price)
            self.prices.removeAll { $0.id == price.id }
            recomputePriceLevels()
        } catch {
            toastCenter?.showError(error)
        }
    }

    func deletePriceGroup(
        for bar: Bar,
        drink: Drink,
        size: DrinkSize,
        brand: String?,
        deletedBy user: User
    ) async {
        let groupPrices = prices.filter {
            $0.barID == bar.id &&
                $0.drink == drink &&
                $0.size == size &&
                $0.brand == brand
        }

        guard !groupPrices.isEmpty else { return }

        guard user.isAdmin || groupPrices.allSatisfy({ price in
            price.reportedBy == user.id
        }) else {
            return
        }

        do {
            for price in groupPrices {
                try await SupabaseClient.shared.deletePrice(price)
            }
            self.prices.removeAll { price in
                groupPrices.contains { $0.id == price.id }
            }
            recomputePriceLevels()
        } catch {
            toastCenter?.showError(error)
        }
    }

    func updatePrice(
        _ price: Price,
        drink: Drink,
        brand: String?,
        size: DrinkSize,
        amount: Decimal,
        currency: String? = nil,
        style: String? = nil,
        serving: ServingMethod? = nil,
        reportedBy user: User
    ) async -> Bool {
        guard price.reportedBy == user.id else { return false }
        guard let index = prices.firstIndex(where: { $0.id == price.id }) else { return false }

        let updatedPrice = Price(
            id: price.id,
            barID: price.barID,
            drink: drink,
            brand: brand,
            size: size,
            amount: amount,
            currency: currency ?? price.currency,
            reportedAt: price.reportedAt,
            reportedBy: price.reportedBy,
            style: style,
            serving: serving
        )

        do {
            try await SupabaseClient.shared.updatePrice(updatedPrice)
            self.prices[index] = updatedPrice
            recomputePriceLevels()
            return true
        } catch {
            toastCenter?.showError(error)
            return false
        }
    }

}
