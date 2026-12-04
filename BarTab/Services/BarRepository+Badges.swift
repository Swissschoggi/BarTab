import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Badges

    func checkBadgesAfterContribution(for user: User) {
        BadgeService.shared.updateStreak()

        let myPriceCount = prices.filter { $0.reportedBy == user.id }.count
        let myBarCount = bars.filter { $0.createdBy == user.id }.count
        let myDrinkRatingCount = drinkRatings.filter { $0.ratedBy == user.id }.count
        let myBarRatingCount = barRatings.filter { $0.ratedBy == user.id }.count

        // Follow count is expensive to fetch; use 0 for now (will be checked on profile view)
        let followCount = 0

        let newBadges = BadgeService.shared.checkBadges(
            priceCount: myPriceCount,
            barCount: myBarCount,
            followCount: followCount,
            drinkRatingCount: myDrinkRatingCount,
            barRatingCount: myBarRatingCount
        )

        for badge in newBadges {
            toastCenter?.show("Badge earned: \(badge.name)", kind: .success)
        }
    }
}
