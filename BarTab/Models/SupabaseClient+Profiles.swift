import Foundation
import CoreLocation

extension SupabaseClient {

    // MARK: - Profile

    func fetchProfile(
        userID: UUID
    ) async throws -> ProfileDTO {

        let request = try makeRequest(
            endpoint: "profiles?select=*&id=eq.\(userID.uuidString)"
        )

        let data = try await performAuthorized(request)

        let dtos = try decoder.decode(
            [ProfileDTO].self,
            from: data
        )

        guard let profile = dtos.first else {
            throw SupabaseError(
                statusCode: 404,
                message: "Profile not found"
            )
        }

        return profile
    }

    func updateProfileDisplayName(
        userID: UUID,
        displayName: String
    ) async throws {
        var httpRequest = try makeRequest(
            endpoint: "profiles?id=eq.\(userID.uuidString)",
            method: "PATCH"
        )
        httpRequest.httpBody = try JSONEncoder().encode(
            ["display_name": displayName]
        )
        _ = try await performAuthorized(httpRequest)
    }

    func updateProfileAvatarURL(
        userID: UUID,
        avatarURL: String
    ) async throws {
        var httpRequest = try makeRequest(
            endpoint: "profiles?id=eq.\(userID.uuidString)",
            method: "PATCH"
        )
        httpRequest.httpBody = try JSONEncoder().encode(
            ["avatar_url": avatarURL]
        )
        _ = try await performAuthorized(httpRequest)
    }

    func updateDeviceToken(
        userID: UUID,
        token: String
    ) async throws {
        var httpRequest = try makeRequest(
            endpoint: "profiles?id=eq.\(userID.uuidString)",
            method: "PATCH"
        )
        httpRequest.httpBody = try JSONEncoder().encode(
            ["apns_device_token": token]
        )
        _ = try await performAuthorized(httpRequest)
    }

    func updateProfileInterests(
        userID: UUID,
        interests: [Drink]
    ) async throws {
        let interestStrings = interests.map { $0.rawValue }
        var httpRequest = try makeRequest(
            endpoint: "profiles?id=eq.\(userID.uuidString)",
            method: "PATCH"
        )
        httpRequest.httpBody = try JSONEncoder().encode(
            ["drink_interests": interestStrings]
        )
        _ = try await performAuthorized(httpRequest)
    }

    /// Reads the drink interests saved during onboarding so the feed
    /// and Discover can be personalized around them.
    func fetchDrinkInterests(
        userID: UUID
    ) async throws -> [Drink] {

        struct InterestsRow: Codable {
            let drink_interests: [String]?
        }

        let request = try makeRequest(
            endpoint: "profiles?select=drink_interests&id=eq.\(userID.uuidString)"
        )

        let data = try await performAuthorized(request)
        let rows = try decoder.decode([InterestsRow].self, from: data)

        return (rows.first?.drink_interests ?? [])
            .compactMap(Drink.init(rawValue:))
    }

    // MARK: - Storage (avatars)

    /// Uploads JPEG data to the public `avatars` bucket under the
    /// user's own folder and returns the public URL.
    func uploadAvatar(
        userID: UUID,
        jpegData: Data
    ) async throws -> URL {

        let path = "avatars/\(userID.uuidString.lowercased())/avatar.jpg"
        guard let url = URL(
            string: "\(baseURL)/storage/v1/object/\(path)"
        ) else {
            throw SupabaseError(statusCode: 0, message: "Invalid avatar URL")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "apikey")

        if let token = AuthTokenStore.shared.accessToken {
            request.setValue(
                "Bearer \(token)",
                forHTTPHeaderField: "Authorization"
            )
        }

        request.setValue(
            "image/jpeg",
            forHTTPHeaderField: "Content-Type"
        )
        request.setValue(
            "true",
            forHTTPHeaderField: "x-upsert"
        )
        request.httpBody = jpegData

        _ = try await performAuthorized(request)

        // Cache-bust: the object path never changes between uploads
        // (same user, same filename), so without a unique query item
        // both AsyncImage's cache and Supabase's CDN edge cache would
        // keep serving the old image for a while after a re-upload.
        let cacheBuster = Int(Date().timeIntervalSince1970)
        guard let publicURL = URL(
            string: "\(baseURL)/storage/v1/object/public/\(path)?v=\(cacheBuster)"
        ) else {
            throw SupabaseError(statusCode: 0, message: "Invalid avatar public URL")
        }
        return publicURL
    }

    /// Throws if no user is signed in.
    func requireUserID() throws -> UUID {
        guard let id = currentUserID else {
            throw SupabaseError(statusCode: 401, message: "Not signed in")
        }
        return id
    }

}
