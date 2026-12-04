import Foundation
import Combine
import CoreLocation

@MainActor
final class BarRepository: ObservableObject {

    @Published internal(set) var bars: [Bar] = []
    @Published internal(set) var prices: [Price] = []
    @Published internal(set) var favoriteBarIDs: Set<UUID> = []
    @Published internal(set) var reports: [ContentReport] = []
    @Published internal(set) var barRatings: [BarRating] = []
    @Published internal(set) var brands: [DrinkBrand] = DrinkBrand.all
    @Published internal(set) var brandRequests: [BrandRequest] = []
    @Published internal(set) var priceVerifications: [PriceVerification] = []
    @Published internal(set) var barCheckins: [BarCheckin] = []
    @Published internal(set) var barVisits: [BarVisit] = []
    @Published internal(set) var drinkRatings: [DrinkRating] = []
    @Published internal(set) var defaultCurrency: Currency = Currency.defaultCurrency

    // MARK: - Attribute Reports
    @Published internal(set) var attributeReports: [BarAttributeReport] = []
    var attributeConsensusCache: [String: [AttributeConsensus]] = [:]

    var latestVerificationByPriceID: [UUID: Date] = [:]
    var verificationCountByPriceID: [UUID: Int] = [:]

    /// 1…4 dollar-sign level per bar, relative to the overall
    /// average drink price across all bars. Empty when unknown.
    @Published internal(set) var priceLevelByBarID: [UUID: Int] = [:]

    /// When the last full fetch from Supabase completed.
    @Published internal(set) var lastFetchedAt: Date?

    /// Optional toast sink so background failures surface as
    /// friendly banners instead of silent prints.
    private(set) var toastCenter: ToastCenter?

    static let favoritesKey = "com.Bartap.favoriteBarIDs"

    func attachToastCenter(_ center: ToastCenter) {
        toastCenter = center
    }

    /// Updates the user's default currency, refreshes exchange rates and
    /// republishes so every screen recomputes prices in the new currency.
    func setDefaultCurrency(_ currency: Currency) {
        Currency.defaultCurrency = currency
        defaultCurrency = currency
        recomputePriceLevels()

        Task {
            await ExchangeRateService.shared.fetchRates()
            recomputePriceLevels()
        }
    }

    init() {
        loadFavoritesFromDisk()
    }

}
