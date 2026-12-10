import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Bar Check-ins

    /// A check-in counts as "here now" for this long.
    private static let checkinLifetime: TimeInterval = 2 * 60 * 60

    private var activeCheckins: [BarCheckin] {
        let cutoff = Date().addingTimeInterval(-Self.checkinLifetime)
        return barCheckins.filter { $0.createdAt >= cutoff }
    }

    func busyCount(for barID: UUID) -> Int {
        activeCheckins.filter { $0.barID == barID }.count
    }

    func hasUserCheckedIn(barID: UUID, userID: UUID) -> Bool {
        activeCheckins.contains { $0.barID == barID && $0.userID == userID }
    }

    /// Fresh ("here now") check-ins across all users, newest first.
    /// The "Who's here now" view filters these down to friends.
    func freshCheckins() -> [BarCheckin] {
        activeCheckins.sorted { $0.createdAt > $1.createdAt }
    }

    /// Bars that share an ambience style with the given bar, ordered by
    /// how many styles they have in common (most similar first).
    func similarBars(to bar: Bar, limit: Int = 6) -> [Bar] {
        let styles = Set(ambienceStyles(for: bar))
        guard !styles.isEmpty else { return [] }

        return bars
            .filter { $0.id != bar.id && !isBarAutoHidden($0) }
            .map { candidate in
                let shared = Set(ambienceStyles(for: candidate)).intersection(styles).count
                return (candidate, shared)
            }
            .filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
            .prefix(limit)
            .map { $0.0 }
    }

    func checkIn(bar: Bar, user: User) async -> Bool {
        // Only allow a check-in when the user is physically near the bar.
        guard let location = LocationService.shared.location else { return false }
        let barLocation = CLLocation(latitude: bar.coordinate.latitude, longitude: bar.coordinate.longitude)
        guard location.distance(from: barLocation) <= 150 else { return false }

        do {
            try await SupabaseClient.shared.checkIn(barID: bar.id)
        } catch {
            return false
        }

        let checkin = BarCheckin(
            id: UUID(),
            barID: bar.id,
            userID: user.id,
            createdAt: Date()
        )
        if let index = barCheckins.firstIndex(where: {
            $0.barID == bar.id && $0.userID == user.id
        }) {
            barCheckins[index] = checkin
        } else {
            barCheckins.append(checkin)
        }

        // Stamp the passport (best-effort; a failed stamp shouldn't
        // undo the check-in itself).
        if let _ = try? await SupabaseClient.shared.recordBarVisit(barID: bar.id) {
            if let index = barVisits.firstIndex(where: { $0.barID == bar.id && $0.userID == user.id }) {
                let existing = barVisits[index]
                barVisits[index] = BarVisit(
                    userID: existing.userID,
                    barID: existing.barID,
                    firstVisitedAt: existing.firstVisitedAt,
                    lastVisitedAt: Date(),
                    visitCount: existing.visitCount + 1
                )
            } else {
                barVisits.append(BarVisit(
                    userID: user.id,
                    barID: bar.id,
                    firstVisitedAt: Date(),
                    lastVisitedAt: Date(),
                    visitCount: 1
                ))
            }
        }

        checkPassportBadges(for: user)
        return true
    }

    func uncheckIn(bar: Bar, user: User) async -> Bool {
        do {
            try await SupabaseClient.shared.uncheckIn(barID: bar.id)
        } catch {
            return false
        }

        barCheckins.removeAll { $0.barID == bar.id && $0.userID == user.id }
        return true
    }

}
