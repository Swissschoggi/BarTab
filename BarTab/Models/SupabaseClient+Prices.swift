import Foundation
import CoreLocation

extension SupabaseClient {

    // MARK: - Prices

    /// Fetch every price entry, mapped to domain Price models
    func fetchAllPrices() async throws -> [Price] {

        let request = try makeRequest(endpoint: "prices?select=*")
        let data = try await performAuthorized(request)

        let dtos = try decoder.decode(
            [PriceDTO].self,
            from: data
        )

        return dtos.compactMap { $0.toDomain }
    }

    /// Fetch prices for a specific bar mapped to domain Price models
    func fetchPrices(for barID: UUID) async throws -> [Price] {

        let request = try makeRequest(
            endpoint:
                "prices?bar_id=eq.\(barID.uuidString)&select=*"
        )

        let data = try await performAuthorized(request)

        let dtos = try decoder.decode(
            [PriceDTO].self,
            from: data
        )

        return dtos.compactMap { $0.toDomain }
    }

    /// Add a new price entry using Price domain model
    func addPrice(_ price: Price) async throws {

        var request = try makeRequest(
            endpoint: "prices",
            method: "POST"
        )

        let dto = PriceDTO(from: price)
        request.httpBody = try encoder.encode(dto)

        _ = try await performAuthorized(request)
    }

    /// Update an existing price entry
    func updatePrice(_ price: Price) async throws {

        var request = try makeRequest(
            endpoint: "prices?id=eq.\(price.id.uuidString)",
            method: "PATCH"
        )

        let dto = PriceDTO(from: price)
        request.httpBody = try encoder.encode(dto)

        _ = try await performAuthorized(request)
    }

    /// Delete a price entry
    func deletePrice(_ price: Price) async throws {

        let request = try makeRequest(
            endpoint: "prices?id=eq.\(price.id.uuidString)",
            method: "DELETE"
        )

        _ = try await performAuthorized(request)
    }

    // MARK: - Price Verification

    /// Fetch every "still accurate" confirmation.
    func fetchPriceVerifications() async throws -> [PriceVerification] {
        let request = try makeRequest(endpoint: "price_verifications?select=*")
        let data = try await performAuthorized(request)
        return try decoder.decode([PriceVerification].self, from: data)
    }

    /// Record (or re-record) the current user's verification for a price.
    /// Upserts on `price_id + user_id` and bumps `created_at`, so the
    /// freshness date refreshes on each tap.
    func verifyPrice(priceID: UUID) async throws {
        struct VerifyBody: Codable {
            let price_id: UUID
            let user_id: UUID
            let created_at: Date
        }

        let body = VerifyBody(
            price_id: priceID,
            user_id: try requireUserID(),
            created_at: Date()
        )

        var request = try makeRequest(
            endpoint: "price_verifications?on_conflict=price_id,user_id",
            method: "POST"
        )
        request.setValue(
            "resolution=merge-duplicates,return=representation",
            forHTTPHeaderField: "Prefer"
        )
        request.httpBody = try encoder.encode(body)
        _ = try await performAuthorized(request)
    }

    /// Remove the current user's verification for a price.
    func unverifyPrice(priceID: UUID) async throws {
        let myID = try requireUserID().uuidString
        var request = try makeRequest(
            endpoint: "price_verifications?price_id=eq.\(priceID.uuidString)&user_id=eq.\(myID)",
            method: "DELETE"
        )
        _ = try await performAuthorized(request)
    }

}
