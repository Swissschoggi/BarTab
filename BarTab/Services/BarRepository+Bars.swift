import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Bar Actions

    func addBar(
        name: String,
        address: String,
        coordinate: CLLocationCoordinate2D,
        smokingFriendly: Bool = false,
        outdoorSeating: Bool = false,
        createdBy user: User
    ) async -> Bar? {

        let bar = Bar(
            id: UUID(),
            name: name,
            address: address,
            coordinate: coordinate,
            createdAt: Date(),
            createdBy: user.id,
            smokingFriendly: smokingFriendly,
            outdoorSeating: outdoorSeating
        )

        do {
            try await SupabaseClient.shared.addBar(bar)
            self.bars.append(bar)
            checkBadgesAfterContribution(for: user)
            return bar
        } catch {
            toastCenter?.showError(error)
            return nil
        }
    }

    func deleteBar(
        _ bar: Bar,
        createdBy user: User
    ) async {
        guard user.isAdmin || bar.createdBy == user.id else { return }

        do {
            try await SupabaseClient.shared.deleteBar(bar)
            self.bars.removeAll { $0.id == bar.id }
            self.prices.removeAll { $0.barID == bar.id }
            self.favoriteBarIDs.remove(bar.id)
            saveFavoritesToDisk()
            recomputePriceLevels()
        } catch {
            toastCenter?.showError(error)
        }
    }

    func editBar(
        _ bar: Bar,
        name: String,
        address: String,
        smokingFriendly: Bool,
        outdoorSeating: Bool,
        editedBy user: User
    ) async {
        guard user.isAdmin || bar.createdBy == user.id else { return }

        let updated = Bar(
            id: bar.id,
            name: name,
            address: address,
            coordinate: bar.coordinate,
            createdAt: bar.createdAt,
            createdBy: bar.createdBy,
            smokingFriendly: smokingFriendly,
            outdoorSeating: outdoorSeating
        )

        do {
            try await SupabaseClient.shared.updateBar(updated)
            if let index = bars.firstIndex(where: { $0.id == bar.id }) {
                bars[index] = updated
            }
        } catch {
            toastCenter?.showError(error)
        }
    }

    // MARK: - Synchronous Read & Helper Methods
    // (Keep calculations like getPriceSummaries, calculateConfidence, and nearbyBars unchanged)

    func getBars() -> [Bar] {
        bars
    }

    func getBar(id: UUID) -> Bar? {
        bars.first { $0.id == id }
    }

    /// Bars within this distance are considered part of a walkable crawl.
    /// Crawls only pull from bars inside this radius so a night out can't
    /// span from Berlin to Phnom Penh.
    static let walkingCrawlRadius: CLLocationDistance = 3000

    func nearbyBars(
        coordinate: CLLocationCoordinate2D,
        radius: CLLocationDistance
    ) -> [Bar] {
        let location = CLLocation(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )

        return bars.filter { bar in
            let barLocation = CLLocation(
                latitude: bar.coordinate.latitude,
                longitude: bar.coordinate.longitude
            )
            return location.distance(from: barLocation) <= radius
        }
    }

    func getPrices(for bar: Bar) -> [Price] {
        prices.filter { $0.barID == bar.id }
    }

    /// Compare prices for the same drink product across all bars.
    /// Returns bars sorted by price (cheapest first).
    func compareDrink(
        drink: Drink,
        brand: String?,
        size: DrinkSize,
        style: String?,
        serving: ServingMethod?
    ) -> [(bar: Bar, summary: PriceSummary)] {

        let filtered = prices.filter {
            $0.drink == drink &&
            $0.size == size &&
            $0.brand == brand &&
            $0.style == style &&
            $0.serving == serving
        }

        let grouped = Dictionary(grouping: filtered, by: \.barID)
        var results: [(bar: Bar, summary: PriceSummary)] = []

        for (barID, groupPrices) in grouped {
            guard let bar = getBar(id: barID),
                  let summary = makePriceSummary(reports: groupPrices, barID: barID) else {
                continue
            }
            results.append((bar: bar, summary: summary))
        }

        return results.sorted {
            NSDecimalNumber(decimal: $0.summary.convertedAmount).doubleValue <
            NSDecimalNumber(decimal: $1.summary.convertedAmount).doubleValue
        }
    }

    var favoriteBars: [Bar] {
        bars.filter { favoriteBarIDs.contains($0.id) }
    }

    func isFavorite(_ bar: Bar) -> Bool {
        favoriteBarIDs.contains(bar.id)
    }

    func toggleFavorite(_ bar: Bar) {
        if favoriteBarIDs.contains(bar.id) {
            favoriteBarIDs.remove(bar.id)
        } else {
            favoriteBarIDs.insert(bar.id)
        }
        saveFavoritesToDisk()
    }

    func getPrices(reportedBy user: User) -> [Price] {
        prices.filter { $0.reportedBy == user.id }
    }

}
