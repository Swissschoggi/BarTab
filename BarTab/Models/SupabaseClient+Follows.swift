import Foundation
import CoreLocation

extension SupabaseClient {

    // MARK: - Follow Requests

    func sendFollowRequest(_ userID: UUID) async throws {
        let body: [String: Any] = [
            "follower_id": try requireUserID().uuidString,
            "following_id": userID.uuidString,
            "status": "pending"
        ]
        var request = try makeRequest(endpoint: "follows", method: "POST")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        _ = try await performAuthorized(request)
    }

    func cancelFollowRequest(_ userID: UUID) async throws {
        let myID = try requireUserID().uuidString
        let theirID = userID.uuidString
        var request = try makeRequest(
            endpoint: "follows?follower_id=eq.\(myID)&following_id=eq.\(theirID)&status=eq.pending",
            method: "DELETE"
        )
        _ = try await performAuthorized(request)
    }

    func approveFollowRequest(_ userID: UUID) async throws {
        let myID = try requireUserID().uuidString
        let theirID = userID.uuidString
        let body: [String: Any] = ["status": "accepted"]
        var request = try makeRequest(
            endpoint: "follows?follower_id=eq.\(theirID)&following_id=eq.\(myID)&status=eq.pending",
            method: "PATCH"
        )
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        _ = try await performAuthorized(request)
    }

    func rejectFollowRequest(_ userID: UUID) async throws {
        let myID = try requireUserID().uuidString
        let theirID = userID.uuidString
        let body: [String: Any] = ["status": "rejected"]
        var request = try makeRequest(
            endpoint: "follows?follower_id=eq.\(theirID)&following_id=eq.\(myID)&status=eq.pending",
            method: "PATCH"
        )
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        _ = try await performAuthorized(request)
    }

    func removeFollow(_ userID: UUID) async throws {
        let myID = try requireUserID().uuidString
        let theirID = userID.uuidString
        var request = try makeRequest(
            endpoint: "follows?follower_id=eq.\(myID)&following_id=eq.\(theirID)",
            method: "DELETE"
        )
        _ = try await performAuthorized(request)
    }

    enum FollowStatus {
        case none
        case pendingOutgoing
        case pendingIncoming
        case accepted
    }

    func fetchFollowStatus(for userID: UUID) async throws -> FollowStatus {
        let myID = try requireUserID().uuidString
        let theirID = userID.uuidString

        // Check outgoing: I → them
        let outReq = try makeRequest(
            endpoint: "follows?follower_id=eq.\(myID)&following_id=eq.\(theirID)&select=status"
        )
        let outData = try await performAuthorized(outReq)
        let outRows = try decoder.decode([Follow].self, from: outData)
        if let first = outRows.first {
            return first.status == "accepted" ? .accepted : .pendingOutgoing
        }

        // Check incoming: them → I
        let inReq = try makeRequest(
            endpoint: "follows?follower_id=eq.\(theirID)&following_id=eq.\(myID)&select=status"
        )
        let inData = try await performAuthorized(inReq)
        let inRows = try decoder.decode([Follow].self, from: inData)
        if let first = inRows.first {
            return first.status == "accepted" ? .accepted : .pendingIncoming
        }

        return .none
    }

    func fetchIncomingFollowRequests() async throws -> [Follow] {
        let myID = try requireUserID().uuidString
        let request = try makeRequest(
            endpoint: "follows?following_id=eq.\(myID)&status=eq.pending&select=*,follower_id"
        )
        let data = try await performAuthorized(request)
        return try decoder.decode([Follow].self, from: data)
    }

    func fetchProfilesByIDs(_ ids: [UUID]) async throws -> [UUID: ProfileDTO] {
        guard !ids.isEmpty else { return [:] }
        let idList = ids.map(\.uuidString).joined(separator: ",")
        let request = try makeRequest(
            endpoint: "profiles?id=in.(\(idList))&select=*"
        )
        let data = try await performAuthorized(request)
        let profiles = try decoder.decode([ProfileDTO].self, from: data)
        return Dictionary(uniqueKeysWithValues: profiles.map { ($0.id, $0) })
    }

    func fetchFollowing() async throws -> [UUID] {
        let myID = try requireUserID().uuidString
        let request = try makeRequest(
            endpoint: "follows?follower_id=eq.\(myID)&status=eq.accepted&select=following_id"
        )
        let data = try await performAuthorized(request)
        let rows = try decoder.decode([Follow].self, from: data)
        return rows.map(\.followingID)
    }

    func fetchFollowerCount(for userID: UUID) async throws -> Int {
        let request = try makeRequest(
            endpoint: "follows?following_id=eq.\(userID.uuidString)&status=eq.accepted&select=follower_id"
        )
        let data = try await performAuthorized(request)
        let rows = try decoder.decode([Follow].self, from: data)
        return rows.count
    }

    func fetchFollowingCount(for userID: UUID) async throws -> Int {
        let request = try makeRequest(
            endpoint: "follows?follower_id=eq.\(userID.uuidString)&status=eq.accepted&select=following_id"
        )
        let data = try await performAuthorized(request)
        let rows = try decoder.decode([Follow].self, from: data)
        return rows.count
    }

    func searchUsers(query: String) async throws -> [ProfileDTO] {
        let myID = try requireUserID().uuidString

        // Escape the ilike wildcard characters *within* the search text
        // itself, so typing "%" or "_" searches for a literal percent
        // sign / underscore instead of matching everything.
        let escaped = query
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")

        // Percent-encode the (now ilike-escaped) text before it goes
        // anywhere near the URL — see percentEncoded(_:) for why this
        // step is required for any free-text value.
        let safeQuery = percentEncoded(escaped)
        let wildcard = "%25\(safeQuery)%25"

        let endpoint = "profiles?id=neq.\(myID)&display_name=ilike.\(wildcard)&select=*&limit=20"
        let request = try makeRequest(endpoint: endpoint)
        let data = try await performAuthorized(request)
        return try decoder.decode([ProfileDTO].self, from: data)
    }

}
