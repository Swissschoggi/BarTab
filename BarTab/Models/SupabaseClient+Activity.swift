import Foundation
import CoreLocation

extension SupabaseClient {

    // MARK: - Activity Feed

    func fetchActivityFeed(followingIDs: [UUID]) async throws -> [ActivityItem] {
        guard !followingIDs.isEmpty else { return [] }

        let ids = followingIDs.map(\.uuidString).joined(separator: ",")
        var items: [ActivityItem] = []

        // Recent prices from followed users
        let priceReq = try makeRequest(
            endpoint: "prices?reported_by=in.(\(ids))&select=*,bars(name)&order=reported_at.desc&limit=30"
        )
        let priceData = try await performAuthorized(priceReq)
        let priceRows = try decoder.decode([PriceDTO].self, from: priceData)
        for row in priceRows {
            items.append(ActivityItem(
                id: row.id,
                userID: row.reported_by,
                kind: .priceReport(
                    barName: row.bars?.name ?? "Unknown",
                    drink: row.drink,
                    amount: row.amount,
                    currency: row.currency
                ),
                timestamp: row.reported_at,
                barID: row.bar_id
            ))
        }

        // Recent bar ratings from followed users
        let ratingReq = try makeRequest(
            endpoint: "bar_ratings?rated_by=in.(\(ids))&select=*,bars(name)&order=created_at.desc&limit=20"
        )
        let ratingData = try await performAuthorized(ratingReq)
        let ratingRows = try decoder.decode([BarRatingDTO].self, from: ratingData)
        for row in ratingRows {
            items.append(ActivityItem(
                id: row.id,
                userID: row.rated_by,
                kind: .barRating(
                    barName: row.bars?.name ?? "Unknown",
                    ambience: row.ambience
                ),
                timestamp: row.created_at,
                barID: row.bar_id
            ))
        }

        // Recent drink ratings from followed users
        let drinkRatingReq = try makeRequest(
            endpoint: "drink_ratings?rated_by=in.(\(ids))&select=*,bars(name)&order=created_at.desc&limit=20"
        )
        let drinkRatingData = try await performAuthorized(drinkRatingReq)
        let drinkRatingRows = try decoder.decode([DrinkRatingDTO].self, from: drinkRatingData)
        for row in drinkRatingRows {
            items.append(ActivityItem(
                id: row.id,
                userID: row.rated_by,
                kind: .drinkRating(
                    barName: row.bars?.name ?? "Unknown",
                    drink: row.drink,
                    quality: row.quality
                ),
                timestamp: row.created_at,
                barID: row.bar_id
            ))
        }

        // Bars created by followed users
        let barReq = try makeRequest(
            endpoint: "bars?created_by=in.(\(ids))&select=*&order=created_at.desc&limit=10"
        )
        let barData = try await performAuthorized(barReq)
        let barRows = try decoder.decode([BarDTO].self, from: barData)
        for row in barRows {
            let bar = row.toDomain
            items.append(ActivityItem(
                id: UUID(),
                userID: row.created_by,
                kind: .barCreated(barName: bar.name),
                timestamp: row.created_at,
                barID: bar.id
            ))
        }

        return items.sorted { $0.timestamp > $1.timestamp }
    }

}
