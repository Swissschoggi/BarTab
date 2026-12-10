import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Beer passport

    /// The user's passport stamps, newest visit first.
    func barVisits(for user: User) -> [BarVisit] {
        barVisits.filter { $0.userID == user.id }
            .sorted { $0.lastVisitedAt > $1.lastVisitedAt }
    }

    /// Distinct bars the user has visited.
    func distinctBarVisitCount(for user: User) -> Int {
        barVisits.filter { $0.userID == user.id }.count
    }

    func checkPassportBadges(for user: User) {
        let count = distinctBarVisitCount(for: user)
        let newBadges = BadgeService.shared.checkVisitBadges(visitCount: count)
        for badge in newBadges {
            toastCenter?.show("Badge earned: \(badge.name)", kind: .success)
        }
    }

}
