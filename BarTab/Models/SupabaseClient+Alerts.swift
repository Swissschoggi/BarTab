import Foundation
import CoreLocation

extension SupabaseClient {

    // MARK: - Price Alerts

    func createPriceAlert(
        barID: UUID,
        drink: String,
        size: String,
        brand: String?,
        targetPrice: Double?
    ) async throws -> PriceAlert {
        var body: [String: Any] = [
            "user_id": try requireUserID().uuidString,
            "bar_id": barID.uuidString,
            "drink": drink,
            "size": size
        ]
        if let brand {
            body["brand"] = brand
        }
        if let targetPrice {
            body["target_price"] = targetPrice
        }
        var request = try makeRequest(endpoint: "price_alerts", method: "POST")
        request.setValue("return=representation", forHTTPHeaderField: "Prefer")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let data = try await performAuthorized(request)
        let rows = try decoder.decode([PriceAlert].self, from: data)
        guard let alert = rows.first else {
            throw SupabaseError(statusCode: 200, message: "Failed to create alert")
        }
        return alert
    }

    func fetchPriceAlerts() async throws -> [PriceAlert] {
        let myID = try requireUserID().uuidString
        let request = try makeRequest(
            endpoint: "price_alerts?user_id=eq.\(myID)&is_active=eq.true&select=*&order=created_at.desc"
        )
        let data = try await performAuthorized(request)
        return try decoder.decode([PriceAlert].self, from: data)
    }

    func deletePriceAlert(_ alertID: UUID) async throws {
        var request = try makeRequest(
            endpoint: "price_alerts?id=eq.\(alertID.uuidString)",
            method: "DELETE"
        )
        _ = try await performAuthorized(request)
    }

}
