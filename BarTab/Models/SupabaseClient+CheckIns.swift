import Foundation
import CoreLocation

extension SupabaseClient {

    // MARK: - Bar Check-ins

    /// Fetch every active "I'm here now" check-in. BarRepository
    /// filters these down to the still-fresh window itself.
    func fetchBarCheckins() async throws -> [BarCheckin] {
        let request = try makeRequest(endpoint: "bar_checkins?select=*")
        let data = try await performAuthorized(request)
        return try decoder.decode([BarCheckin].self, from: data)
    }

    /// Record (or refresh) the current user's check-in at a bar.
    /// Upserts on `bar_id + user_id` and bumps `created_at`, so
    /// checking in again while already checked in just refreshes
    /// the timestamp instead of creating a duplicate row.
    func checkIn(barID: UUID) async throws {
        struct CheckInBody: Codable {
            let bar_id: UUID
            let user_id: UUID
            let created_at: Date
        }

        let body = CheckInBody(
            bar_id: barID,
            user_id: try requireUserID(),
            created_at: Date()
        )

        var request = try makeRequest(
            endpoint: "bar_checkins?on_conflict=bar_id,user_id",
            method: "POST"
        )
        request.setValue(
            "resolution=merge-duplicates,return=representation",
            forHTTPHeaderField: "Prefer"
        )
        request.httpBody = try encoder.encode(body)
        _ = try await performAuthorized(request)
    }

    /// Remove the current user's check-in at a bar.
    func uncheckIn(barID: UUID) async throws {
        let myID = try requireUserID().uuidString
        let request = try makeRequest(
            endpoint: "bar_checkins?bar_id=eq.\(barID.uuidString)&user_id=eq.\(myID)",
            method: "DELETE"
        )
        _ = try await performAuthorized(request)
    }

    // MARK: - Beer passport (bar visits)

    /// Fetches the current user's beer-passport stamps.
    func fetchBarVisits() async throws -> [BarVisit] {
        let request = try makeRequest(
            endpoint: "bar_visits?select=*&order=last_visited_at.desc"
        )
        let data = try await performAuthorized(request)
        return try decoder.decode([BarVisit].self, from: data)
    }

    /// Stamps a bar in the passport (or bumps the counter on a repeat
    /// visit) via the `record_bar_visit` RPC.
    func recordBarVisit(barID: UUID) async throws {
        let body: [String: String] = ["p_bar_id": barID.uuidString]
        var request = try makeRequest(
            endpoint: "rpc/record_bar_visit",
            method: "POST"
        )
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        _ = try await performAuthorized(request)
    }

}
