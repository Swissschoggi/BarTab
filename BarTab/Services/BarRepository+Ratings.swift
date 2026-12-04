import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Bar Ratings

    func ratings(for bar: Bar) -> [BarRating] {
        barRatings.filter { $0.barID == bar.id }
    }

    /// Most common ambience style for a bar, or nil if nobody has rated it.
    func popularAmbience(for bar: Bar) -> AmbienceStyle? {
        let allStyles = ratings(for: bar).flatMap { $0.ambience }
        guard !allStyles.isEmpty else { return nil }
        var counts: [AmbienceStyle: Int] = [:]
        for style in allStyles {
            counts[style, default: 0] += 1
        }
        return counts.max(by: { $0.value < $1.value })?.key
    }

    func ambienceStyles(for bar: Bar) -> [AmbienceStyle] {
        let allStyles = ratings(for: bar).flatMap { $0.ambience }
        var counts: [AmbienceStyle: Int] = [:]
        for style in allStyles {
            counts[style, default: 0] += 1
        }
        return counts.sorted(by: { $0.value > $1.value }).map(\.key)
    }

    func ambienceCount(for bar: Bar) -> Int {
        ratings(for: bar).reduce(0) { $0 + $1.ambience.count }
    }

    func myRating(for bar: Bar, by user: User) -> BarRating? {
        ratings(for: bar).first { $0.ratedBy == user.id }
    }

    /// Submits (or updates) the current user's ambience/wine rating
    /// for a bar. Passing nil for a dimension leaves it unrated.
    func submitRating(
        for bar: Bar,
        ambience: [AmbienceStyle],
        wineQuality: Int?,
        by user: User
    ) async {

        let existing = myRating(for: bar, by: user)

        let mergedAmbience: [AmbienceStyle] = {
            if ambience.isEmpty { return existing?.ambience ?? [] }
            return ambience
        }()

        let rating = BarRating(
            id: existing?.id ?? UUID(),
            barID: bar.id,
            ratedBy: user.id,
            ambience: mergedAmbience,
            wineQuality: wineQuality ?? existing?.wineQuality,
            createdAt: Date()
        )

        do {
            try await SupabaseClient.shared.upsertBarRating(rating)
            if let index = barRatings.firstIndex(where: { $0.id == rating.id }) {
                barRatings[index] = rating
            } else {
                barRatings.append(rating)
            }
            checkBadgesAfterContribution(for: user)
        } catch {
            toastCenter?.showError(error)
        }
    }

    // MARK: - Drink Ratings (per product)


    func drinkRatings(for bar: Bar) -> [DrinkRating] {
        drinkRatings.filter { $0.barID == bar.id }
    }

    /// Average quality rating for a specific drink product at a bar.
    func averageDrinkQuality(
        for bar: Bar,
        drink: Drink,
        brand: String?,
        size: DrinkSize
    ) -> (average: Double, count: Int)? {
        let values = drinkRatings(for: bar).filter {
            $0.drink == drink && $0.brand == brand && $0.size == size
        }.map(\.quality)
        guard !values.isEmpty else { return nil }
        return (Double(values.reduce(0, +)) / Double(values.count), values.count)
    }

    /// The current user's rating for a specific drink product.
    func myDrinkRating(
        for bar: Bar,
        drink: Drink,
        brand: String?,
        size: DrinkSize,
        by user: User
    ) -> DrinkRating? {
        drinkRatings(for: bar).first {
            $0.drink == drink &&
            $0.brand == brand &&
            $0.size == size &&
            $0.ratedBy == user.id
        }
    }

    /// Submits or updates a drink product quality rating.
    func submitDrinkRating(
        for bar: Bar,
        drink: Drink,
        brand: String?,
        size: DrinkSize,
        quality: Int,
        by user: User
    ) async {
        let existing = myDrinkRating(
            for: bar, drink: drink, brand: brand, size: size, by: user
        )

        let rating = DrinkRating(
            id: existing?.id ?? UUID(),
            barID: bar.id,
            drink: drink,
            brand: brand,
            size: size,
            quality: quality,
            ratedBy: user.id,
            createdAt: Date()
        )

        do {
            try await SupabaseClient.shared.upsertDrinkRating(rating)
            if let index = drinkRatings.firstIndex(where: { $0.id == rating.id }) {
                drinkRatings[index] = rating
            } else {
                drinkRatings.append(rating)
            }
            checkBadgesAfterContribution(for: user)
        } catch {
            toastCenter?.showError(error)
        }
    }

}
