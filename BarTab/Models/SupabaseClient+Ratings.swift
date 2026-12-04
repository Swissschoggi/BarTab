import Foundation
import CoreLocation

extension SupabaseClient {

    // MARK: - Bar Ratings

    /// Fetch every ambience/wine rating, mapped to domain BarRating models
    func fetchBarRatings() async throws -> [BarRating] {

        let request = try makeRequest(endpoint: "bar_ratings?select=*")
        let data = try await performAuthorized(request)

        let dtos = try decoder.decode(
            [BarRatingDTO].self,
            from: data
        )

        return dtos.map { $0.toDomain }
    }

    /// Insert or update a user's rating for a bar (one row per
    /// bar/user pair, matched on the `bar_ratings_bar_id_rated_by_key`
    /// unique constraint).
    func upsertBarRating(_ rating: BarRating) async throws {

        var request = try makeRequest(
            endpoint: "bar_ratings?on_conflict=bar_id,rated_by",
            method: "POST"
        )

        request.setValue(
            "resolution=merge-duplicates,return=representation",
            forHTTPHeaderField: "Prefer"
        )

        let dto = BarRatingDTO(from: rating)
        request.httpBody = try encoder.encode(dto)

        _ = try await performAuthorized(request)
    }

    // MARK: - Drink Ratings

    /// Fetch drink ratings for a specific bar.
    func fetchDrinkRatings(for barID: UUID) async throws -> [DrinkRating] {

        let request = try makeRequest(
            endpoint: "drink_ratings?bar_id=eq.\(barID.uuidString)&select=*"
        )

        let data = try await performAuthorized(request)

        let dtos = try decoder.decode(
            [DrinkRatingDTO].self,
            from: data
        )

        return dtos.compactMap { $0.toDomain }
    }

    /// Fetch all drink ratings.
    func fetchAllDrinkRatings() async throws -> [DrinkRating] {

        let request = try makeRequest(endpoint: "drink_ratings?select=*")
        let data = try await performAuthorized(request)

        let dtos = try decoder.decode(
            [DrinkRatingDTO].self,
            from: data
        )

        return dtos.compactMap { $0.toDomain }
    }

    /// Insert or update a user's drink rating (upsert on
    /// bar_id + drink + brand + size + rated_by).
    func upsertDrinkRating(_ rating: DrinkRating) async throws {

        var request = try makeRequest(
            endpoint: "drink_ratings?on_conflict=bar_id,drink,brand,size,rated_by",
            method: "POST"
        )

        request.setValue(
            "resolution=merge-duplicates,return=representation",
            forHTTPHeaderField: "Prefer"
        )

        let dto = DrinkRatingDTO(from: rating)
        request.httpBody = try encoder.encode(dto)

        _ = try await performAuthorized(request)
    }

}
