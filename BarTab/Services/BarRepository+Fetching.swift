import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Supabase Fetching

    func fetchAllData() async {
        // Fetch each table independently so a single failure (e.g. an
        // admin-only table for a non-admin user) never blanks the whole
        // app. Public data still loads even when signed out.
        async let fetchedBars = SupabaseClient.shared.fetchBars()
        async let fetchedPrices = SupabaseClient.shared.fetchAllPrices()
        async let fetchedRatings = SupabaseClient.shared.fetchBarRatings()
        async let fetchedDrinkRatings = SupabaseClient.shared.fetchAllDrinkRatings()
        async let fetchedBrands = SupabaseClient.shared.fetchBrands()
        async let fetchedBrandRequests = SupabaseClient.shared.fetchBrandRequests()
        async let fetchedReports = SupabaseClient.shared.fetchContentReports()
        async let fetchedVerifications = SupabaseClient.shared.fetchPriceVerifications()
        async let fetchedCheckins = SupabaseClient.shared.fetchBarCheckins()
        async let fetchedBarVisits = SupabaseClient.shared.fetchBarVisits()
        async let fetchedAttributeReports = SupabaseClient.shared.fetchAllAttributeReports()

        if let bars = try? await fetchedBars {
            self.bars = bars
        }
        if let prices = try? await fetchedPrices {
            self.prices = prices
        }
        if let ratings = try? await fetchedRatings {
            self.barRatings = ratings
        }
        if let drinkRatings = try? await fetchedDrinkRatings {
            self.drinkRatings = drinkRatings
        }
        if let brandRequests = try? await fetchedBrandRequests {
            self.brandRequests = brandRequests
        }
        if let reports = try? await fetchedReports {
            self.reports = reports
        }
        if let verifications = try? await fetchedVerifications {
            self.priceVerifications = verifications
            recomputeVerificationIndex()
        }
        if let checkins = try? await fetchedCheckins {
            self.barCheckins = checkins
        }
        if let visits = try? await fetchedBarVisits {
            self.barVisits = visits
        }
        if let attributeReports = try? await fetchedAttributeReports {
            self.attributeReports = attributeReports
        }

        // Merge the server-approved catalog with the bundled defaults,
        // so the app still has sensible brands to offer even before the
        // backend is seeded.
        if let serverBrands = try? await fetchedBrands {
            var merged: [String: DrinkBrand] = [:]
            for brand in DrinkBrand.all + serverBrands {
                let key = "\(brand.drink.rawValue)|\(brand.name.lowercased())"
                merged[key] = brand
            }
            self.brands = Array(merged.values)
        }

        recomputePriceLevels()
        self.lastFetchedAt = Date()
    }

    func refreshReports() async {
        do {
            self.reports = try await SupabaseClient.shared.fetchContentReports()
        } catch { }
    }

    func fetchPrices(for bar: Bar) async {
        do {
            let fetchedPrices = try await SupabaseClient.shared.fetchPrices(for: bar.id)

            // Merge or update local prices for this bar
            self.prices.removeAll { $0.barID == bar.id }
            self.prices.append(contentsOf: fetchedPrices)
            recomputePriceLevels()
        } catch { }
    }

}
