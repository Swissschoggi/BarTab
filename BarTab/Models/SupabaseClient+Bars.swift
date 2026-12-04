import Foundation
import CoreLocation

extension SupabaseClient {

    // MARK: - Bars

    /// Fetch all bars mapped to domain Bar models
    func fetchBars() async throws -> [Bar] {

        let request = try makeRequest(endpoint: "bars?select=*")
        let data = try await performAuthorized(request)

        let dtos = try decoder.decode(
            [BarDTO].self,
            from: data
        )

        let bars = dtos.map { $0.toDomain }
        return bars
    }

    /// Add a new bar using Bar domain model
    func addBar(_ bar: Bar) async throws {

        var request = try makeRequest(
            endpoint: "bars",
            method: "POST"
        )

        let dto = BarDTO(from: bar)
        request.httpBody = try encoder.encode(dto)

        _ = try await performAuthorized(request)
    }

    /// Delete a bar and its prices (prices cascade)
    func deleteBar(_ bar: Bar) async throws {

        let request = try makeRequest(
            endpoint: "bars?id=eq.\(bar.id.uuidString)",
            method: "DELETE"
        )

        _ = try await performAuthorized(request)
    }

    /// Update an existing bar
    func updateBar(_ bar: Bar) async throws {

        var request = try makeRequest(
            endpoint: "bars?id=eq.\(bar.id.uuidString)",
            method: "PATCH"
        )
        request.setValue(
            "return=representation",
            forHTTPHeaderField: "Prefer"
        )

        let dto = BarPatchDTO(from: bar)
        request.httpBody = try encoder.encode(dto)

        let data = try await performAuthorized(request)

        // PostgREST returns 200 even when RLS blocks the update
        // (0 rows affected). Decode the response to verify the
        // update actually landed.
        let updated = try decoder.decode([BarDTO].self, from: data)
        guard !updated.isEmpty else {
            throw SupabaseError(
                statusCode: 403,
                message: "Update blocked   you may not have permission to change this bar."
            )
        }
    }

}
