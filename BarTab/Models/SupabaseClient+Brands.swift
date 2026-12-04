import Foundation
import CoreLocation

extension SupabaseClient {

    // MARK: - Drink Brands

    /// Fetch the shared, admin-approved brand catalog.
    func fetchBrands() async throws -> [DrinkBrand] {

        let request = try makeRequest(endpoint: "drink_brands?select=*")
        let data = try await performAuthorized(request)

        let dtos = try decoder.decode(
            [DrinkBrandDTO].self,
            from: data
        )

        return dtos.map { $0.toDomain }
    }

    /// Add a brand to the shared catalog (used when an admin
    /// approves a request).
    func insertBrand(drink: Drink, name: String) async throws {

        var request = try makeRequest(
            endpoint: "drink_brands",
            method: "POST"
        )

        struct NewBrand: Codable {
            let drink: String
            let name: String
        }

        request.httpBody = try encoder.encode(
            NewBrand(drink: drink.rawValue, name: name)
        )

        _ = try await performAuthorized(request)
    }

    // MARK: - Brand Requests

    func fetchBrandRequests() async throws -> [BrandRequest] {

        let request = try makeRequest(endpoint: "brand_requests?select=*")
        let data = try await performAuthorized(request)

        let dtos = try decoder.decode(
            [BrandRequestDTO].self,
            from: data
        )

        return dtos.map { $0.toDomain }
    }

    func submitBrandRequest(_ request: BrandRequest) async throws {

        var httpRequest = try makeRequest(
            endpoint: "brand_requests",
            method: "POST"
        )

        let dto = BrandRequestDTO(from: request)
        httpRequest.httpBody = try encoder.encode(dto)

        _ = try await performAuthorized(httpRequest)
    }

    func updateBrandRequestStatus(
        _ requestID: UUID,
        status: BrandRequestStatus
    ) async throws {

        var httpRequest = try makeRequest(
            endpoint: "brand_requests?id=eq.\(requestID.uuidString)",
            method: "PATCH"
        )

        struct StatusUpdate: Codable {
            let status: String
        }

        httpRequest.httpBody = try encoder.encode(
            StatusUpdate(status: status.rawValue)
        )

        _ = try await performAuthorized(httpRequest)
    }

    func deleteBrandRequest(_ request: BrandRequest) async throws {
        let httpRequest = try makeRequest(
            endpoint: "brand_requests?id=eq.\(request.id.uuidString)",
            method: "DELETE"
        )
        _ = try await performAuthorized(httpRequest)
    }

}
