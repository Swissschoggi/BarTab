import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Price Verification

    /// The date used to measure a price's freshness: the most recent of its
    /// original report and any "still accurate" confirmations.
    func effectiveFreshnessDate(for price: Price) -> Date {
        let verifiedAt = latestVerificationByPriceID[price.id] ?? .distantPast
        return max(price.reportedAt, verifiedAt)
    }

    /// How long a "still accurate" confirmation stays valid. After this
    /// window it no longer counts toward freshness or the verified badge.
    private static let verificationLifetime: TimeInterval = 90 * 24 * 60 * 60

    /// Verifications still within the lifetime window.
    private var activeVerifications: [PriceVerification] {
        let cutoff = Date().addingTimeInterval(-Self.verificationLifetime)
        return priceVerifications.filter { $0.createdAt >= cutoff }
    }

    func recomputeVerificationIndex() {
        var latest: [UUID: Date] = [:]
        var counts: [UUID: Int] = [:]
        for verification in activeVerifications {
            if let existing = latest[verification.priceID] {
                if verification.createdAt > existing {
                    latest[verification.priceID] = verification.createdAt
                }
            } else {
                latest[verification.priceID] = verification.createdAt
            }
            counts[verification.priceID, default: 0] += 1
        }
        latestVerificationByPriceID = latest
        verificationCountByPriceID = counts
    }

    func verificationCount(for priceID: UUID) -> Int {
        verificationCountByPriceID[priceID] ?? 0
    }

    func hasUserVerified(priceID: UUID, userID: UUID) -> Bool {
        activeVerifications.contains { $0.priceID == priceID && $0.userID == userID }
    }

    /// Records the user's "still accurate" confirmation and refreshes the
    /// local verification state. Returns true on success.
    func verifyPrice(_ price: Price, user: User) async -> Bool {
        do {
            try await SupabaseClient.shared.verifyPrice(priceID: price.id)
        } catch {
            return false
        }

        let verification = PriceVerification(
            id: UUID(),
            priceID: price.id,
            userID: user.id,
            createdAt: Date()
        )
        if let index = priceVerifications.firstIndex(where: {
            $0.priceID == price.id && $0.userID == user.id
        }) {
            priceVerifications[index] = verification
        } else {
            priceVerifications.append(verification)
        }
        recomputeVerificationIndex()
        return true
    }

    /// Removes the user's "still accurate" confirmation. Returns true on
    /// success.
    func unverifyPrice(_ price: Price, user: User) async -> Bool {
        do {
            try await SupabaseClient.shared.unverifyPrice(priceID: price.id)
        } catch {
            return false
        }

        priceVerifications.removeAll { $0.priceID == price.id && $0.userID == user.id }
        recomputeVerificationIndex()
        return true
    }

}
