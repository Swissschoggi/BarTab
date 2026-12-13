import Foundation
import CoreLocation

/// Shared Supabase project credentials.
/// Replace with your project details from
/// Supabase Dashboard -> Settings -> API.
enum SupabaseConfig {

    static let projectURL = URL(
        string: "https://xdyewakhzjnmpzhzhehl.supabase.co"
    )!

    static let anonKey =
        "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InhkeWV3YWtoempubXB6aHpoZWhsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODcwODc2MjksImV4cCI6MjEwMjY2MzYyOX0.nAZASYlhS3OBFc-mBSUVenGUTuzfMZgcbt9eBhc4Dm4"

    /// Deep-link scheme used as the OAuth redirect target
    /// (Google sign-in). Must match CFBundleURLTypes in Info.plist.
    static let oauthCallbackScheme = "Bartap"

}

/// Builds shareable deep links that open Bartap to a specific screen.
enum DeepLink {

    static let scheme = SupabaseConfig.oauthCallbackScheme

    /// Universal Link host. Only used once the app has the paid Developer
    /// Program (the Associated Domains entitlement is unavailable on free
    /// personal teams). Until then, share links use `Bartap://…`.
    static let host = "bartap.info"

    static func bar(_ id: UUID) -> URL {
        URL(string: "\(scheme)://bar/\(id.uuidString)")!
    }

    static func group(_ id: UUID) -> URL {
        URL(string: "\(scheme)://group/\(id.uuidString)")!
    }
}

/// Holds the signed-in user's access token so every REST call runs
/// with the caller's identity (required once Row Level Security is
/// enabled   the anon key alone fails every `auth.uid()` check).
final class AuthTokenStore {

    static let shared = AuthTokenStore()

    private let lock = NSLock()

    private(set) var accessToken: String?
    private(set) var refreshToken: String?
    private(set) var expiresAt: Date?
    private(set) var userID: UUID?

    private init() {}

    var hasToken: Bool {
        lock.lock()
        defer { lock.unlock() }
        return accessToken != nil
    }

    func update(
        accessToken: String,
        refreshToken: String,
        expiresAt: Date?,
        userID: UUID? = nil
    ) {
        lock.lock()
        defer { lock.unlock() }
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
        if let userID { self.userID = userID }
    }

    func clear() {
        lock.lock()
        defer { lock.unlock() }
        accessToken = nil
        refreshToken = nil
        expiresAt = nil
        userID = nil
    }
}

extension CharacterSet {
    /// Deliberately much stricter than `.urlQueryAllowed`, which still
    /// permits `&`, `=`, `+`, `,`, `(`, `)`, `*` — all of which are
    /// meaningful delimiters in a URL query string and/or in PostgREST's
    /// filter syntax (`&` separates params, `,` separates values inside
    /// `in.()` and multi-column `select`/`order`, `(`/`)` group `or=`/
    /// `and=` filters, `*` is the select wildcard). Only alphanumerics
    /// plus a small set of punctuation that carries no such meaning are
    /// allowed through; everything else is percent-encoded.
    static let urlQueryValueAllowed: CharacterSet = {
        var set = CharacterSet.alphanumerics
        set.insert(charactersIn: "-_.")
        return set
    }()
}

/// Thin Supabase REST (PostgREST + Auth + Storage) client.
///
/// The URL and anon key come from Supabase Dashboard -> Settings -> API.
/// The anon key is safe to ship in the app by design   it only unlocks
/// whatever your Row Level Security policies allow.
final class SupabaseClient {

    static let shared = SupabaseClient()

    /// Serializes token-refresh attempts so concurrent 401s don't
    /// race and invalidate the refresh token.
    /// Actor-isolated flag replacing the old NSLock — safe to touch
    /// from async contexts under Swift 6 strict concurrency, and
    /// still guarantees only one refresh runs at a time.
    private actor RefreshGate {
        private(set) var isRefreshing = false

        /// Attempts to claim the gate. Returns false if a refresh is
        /// already in progress.
        func tryAcquire() -> Bool {
            guard !isRefreshing else { return false }
            isRefreshing = true
            return true
        }

        func release() {
            isRefreshing = false
        }
    }

    private static let refreshGate = RefreshGate()

    /// Decoded user ID from the current JWT. Nil when not signed in.
    var currentUserID: UUID? {
        if let id = AuthTokenStore.shared.userID { return id }
        guard let token = AuthTokenStore.shared.accessToken else { return nil }
        // JWT format: header.payload.signature
        let parts = token.split(separator: ".")
        guard parts.count >= 2 else { return nil }

        var payload = String(parts[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while payload.count % 4 != 0 {
            payload.append("=")
        }

        guard let payloadData = Data(base64Encoded: payload),
              let json = try? JSONSerialization.jsonObject(with: payloadData) as? [String: Any],
              let sub = json["sub"] as? String
        else { return nil }
        return UUID(uuidString: sub)
    }

    struct SupabaseError: LocalizedError {

        let statusCode: Int
        let message: String

        var errorDescription: String? {
            "Supabase error \(statusCode): \(message)"
        }

        var serverMessage: String? {
            guard let data = message.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data)
                    as? [String: Any],
                  let text = object["message"] as? String
                    ?? object["msg"] as? String
                    ?? object["error_description"] as? String
                    ?? object["error"] as? String else {
                return nil
            }
            return text
        }
    }

    // Replace with your project details from Supabase Dashboard -> Settings -> API
    let baseURL = "https://xdyewakhzjnmpzhzhehl.supabase.co"
    let apiKey = SupabaseConfig.anonKey

    private init() {}

    // MARK: - Headers & Requests

    func makeRequest(
        endpoint: String,
        method: String = "GET"
    ) throws -> URLRequest {

        let urlString = "\(baseURL)/rest/v1/\(endpoint)"
        guard let url = URL(string: urlString) else {
            throw SupabaseError(
                statusCode: 0,
                message: "Invalid URL: \(urlString)"
            )
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(
            apiKey,
            forHTTPHeaderField: "apikey"
        )
        request.setValue(
            "application/json",
            forHTTPHeaderField: "Content-Type"
        )

        if let token = AuthTokenStore.shared.accessToken {
            request.setValue(
                "Bearer \(token)",
                forHTTPHeaderField: "Authorization"
            )
        } else {
            request.setValue(
                "Bearer \(apiKey)",
                forHTTPHeaderField: "Authorization"
            )
        }

        if method == "POST" || method == "PATCH" {
            request.setValue(
                "return=representation",
                forHTTPHeaderField: "Prefer"
            )
        }

        return request
    }

    /// Percent-encodes a value of unknown/user-controlled origin so it
    /// can be safely embedded inside a PostgREST query string.
    ///
    /// Endpoint strings elsewhere in this file are built by string
    /// interpolation, e.g. `"profiles?id=eq.\(userID.uuidString)"`.
    /// That's safe for UUIDs, enum raw values, etc. — anything drawn
    /// from a closed, known-safe set of characters. It is NOT safe
    /// for arbitrary text a person typed (search boxes, free-text
    /// fields): characters like `&`, `=`, `#`, `%`, and space are
    /// significant in a URL query string, so unescaped user text can
    /// inject extra query parameters or override existing ones
    /// (e.g. widening a filter, or dropping the `id=neq.<me>`
    /// exclusion in a search query) — a PostgREST filter-injection
    /// bug. Always pass free-text values through this before
    /// interpolating them into an `endpoint` string.
    func percentEncoded(_ value: String) -> String {
        value.addingPercentEncoding(
            withAllowedCharacters: .urlQueryValueAllowed
        ) ?? ""
    }

    func perform(
        _ request: URLRequest
    ) async throws -> Data {

        let (data, response) = try await
            URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }

        guard (200...299).contains(http.statusCode) else {

            let message = String(
                data: data,
                encoding: .utf8
            ) ?? "No response body"

            throw SupabaseError(
                statusCode: http.statusCode,
                message: message
            )
        }

        return data
    }

    /// Performs the request; on an expired-session 401 it refreshes
    /// the tokens once and retries transparently.
    func performAuthorized(
        _ request: URLRequest
    ) async throws -> Data {

        do {
            return try await perform(request)
        } catch let error as SupabaseError {
            guard error.statusCode == 401,
                  AuthTokenStore.shared.hasToken else {
                throw error
            }

            guard await Self.refreshGate.tryAcquire() else {
                throw error
            }

            guard (try? await SupabaseAuthService().refreshSession()) != nil,
                  let baseRequest = retriedRequest(request) else {
                await Self.refreshGate.release()
                throw error
            }

            var retried = baseRequest
            retried.setValue(
                "Bearer \(AuthTokenStore.shared.accessToken ?? "")",
                forHTTPHeaderField: "Authorization"
            )

            do {
                let result = try await perform(retried)
                await Self.refreshGate.release()
                return result
            } catch {
                await Self.refreshGate.release()
                throw error
            }
        }
    }

    private func retriedRequest(
        _ request: URLRequest
    ) -> URLRequest? {
        var copy = request
        copy.httpBody = request.httpBody
        return copy
    }

    // MARK: - Date Handling

    var decoder: JSONDecoder {
        let decoder = JSONDecoder()

        let formatterWithFractional = ISO8601DateFormatter()
        formatterWithFractional.formatOptions = [
            .withInternetDateTime,
            .withFractionalSeconds
        ]

        let formatterStandard = ISO8601DateFormatter()

        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)

            if let date =
                formatterWithFractional.date(from: dateString)
                ?? formatterStandard.date(from: dateString) {
                return date
            }

            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription:
                    "Invalid ISO8601 date string: \(dateString)"
            )
        }

        return decoder
    }

    var encoder: JSONEncoder {
        let encoder = JSONEncoder()

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [
            .withInternetDateTime,
            .withFractionalSeconds
        ]

        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(formatter.string(from: date))
        }

        return encoder
    }

}
