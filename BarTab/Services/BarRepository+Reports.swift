import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Reporting & Summaries

    func reportBar(
        _ bar: Bar,
        reason: ReportReason,
        reportedBy user: User
    ) {
        addReport(
            targetID: bar.id.uuidString,
            targetType: .bar,
            targetLabel: bar.name,
            reason: reason,
            user: user
        )
    }

    func reportPriceGroup(
        drink: Drink,
        size: DrinkSize,
        brand: String?,
        style: String? = nil,
        serving: ServingMethod? = nil,
        reason: ReportReason,
        reportedBy user: User
    ) {
        var label = "\(drink.displayName) · \(size.displayName)"
        if let brand = brand {
            label += " (\(brand))"
        }
        if let style {
            label += " · \(style)"
        }

        addReport(
            targetID: priceGroupKey(drink: drink, size: size, brand: brand, style: style, serving: serving),
            targetType: .price,
            targetLabel: label,
            reason: reason,
            user: user
        )
    }

    func markReportReviewed(_ report: ContentReport) async {
        guard let index = reports.firstIndex(where: { $0.id == report.id }) else { return }

        let now = Date()
        do {
            try await SupabaseClient.shared.markContentReportReviewed(
                report.id,
                reviewedAt: now
            )
            reports[index].isReviewed = true
            reports[index].reviewedAt = now
        } catch {
            toastCenter?.showError(error)
        }
    }

    var unreviewedReportCount: Int {
        reports.filter { !$0.isReviewed }.count
    }

    func hasReported(_ targetID: String, by user: User) -> Bool {
        reports.contains { $0.targetID == targetID && $0.reportedBy == user.id }
    }

    func isBarFlagged(_ bar: Bar) -> Bool {
        reportCount(for: bar.id.uuidString) > 0
    }

    func isPriceGroupFlagged(drink: Drink, size: DrinkSize, brand: String?, style: String? = nil, serving: ServingMethod? = nil) -> Bool {
        reportCount(for: priceGroupKey(drink: drink, size: size, brand: brand, style: style, serving: serving)) > 0
    }

    func reportCount(for targetID: String) -> Int {
        reports.filter { $0.targetID == targetID }.count
    }

    /// Number of *unreviewed* reports needed before content is auto-hidden
    /// pending admin review.
    static let autoHideReportThreshold = 3

    /// True when a target has enough unreviewed reports that it should be
    /// hidden from the public UI pending admin review.
    func isAutoHidden(targetID: String) -> Bool {
        let unreviewed = reports.filter { $0.targetID == targetID && !$0.isReviewed }.count
        return unreviewed >= Self.autoHideReportThreshold
    }

    func isBarAutoHidden(_ bar: Bar) -> Bool {
        isAutoHidden(targetID: bar.id.uuidString)
    }

    func priceGroupKey(drink: Drink, size: DrinkSize, brand: String?, style: String? = nil, serving: ServingMethod? = nil) -> String {
        "\(drink)-\(size)-\(brand ?? "")-\(style ?? "")-\(serving?.rawValue ?? "")"
    }

    private func addReport(
        targetID: String,
        targetType: ReportTargetType,
        targetLabel: String,
        reason: ReportReason,
        user: User
    ) {
        guard !reports.contains(where: { $0.targetID == targetID && $0.targetType == targetType && $0.reportedBy == user.id }) else { return }

        let report = ContentReport(
            id: UUID(),
            targetID: targetID,
            targetType: targetType,
            targetLabel: targetLabel,
            reason: reason,
            reportedBy: user.id,
            reportedByName: user.username,
            reportedAt: Date(),
            isReviewed: false,
            reviewedAt: nil
        )

        reports.append(report)
        ReportNotificationService.schedule(for: report)

        Task { [weak self] in
            do {
                try await SupabaseClient.shared.insertContentReport(report)
                // Re-fetch to get server-assigned fields (id, timestamp)
                await self?.refreshReports()
            } catch {
                self?.toastCenter?.showError(error)
                self?.reports.removeAll { $0.id == report.id }
            }
        }
    }

    func getPriceSummaries(for bar: Bar) -> [PriceSummary] {
        let barPrices = getPrices(for: bar)
        var groups: [String: [Price]] = [:]

        for price in barPrices {
            let key = priceGroupKey(price)
            groups[key, default: []].append(price)
        }

        return groups.values.compactMap { reports in
            makePriceSummary(reports: reports, barID: bar.id)
        }
        .sorted {
            NSDecimalNumber(decimal: $0.convertedAmount).doubleValue
                < NSDecimalNumber(decimal: $1.convertedAmount).doubleValue
        }
    }

    private func priceGroupKey(_ price: Price) -> String {
        let brand = price.brand ?? ""
        let style = price.style ?? ""
        let serving = price.serving?.rawValue ?? ""
        return "\(price.drink)-\(price.size)-\(brand)-\(style)-\(serving)"
    }

    /// Find a bar that has a price matching this group key.
    func barForPriceGroupKey(_ key: String) -> Bar? {
        prices.first { priceGroupKey($0) == key }
            .flatMap { getBar(id: $0.barID) }
    }

    func makePriceSummary(reports: [Price], barID: UUID) -> PriceSummary? {
        guard let first = reports.first else { return nil }

        let target = Currency.defaultCurrency.rawValue
        let confidence = calculateConfidence(reports: reports)

        // Normalise every report into the user's default currency before
        // taking the median, otherwise a group with mixed currencies would
        // compare raw numbers (e.g. 8 CHF vs 8 EUR) as if they were equal.
        let sortedAmounts = reports.map {
            ExchangeRateService.shared.convert(
                $0.amount,
                from: $0.currency,
                to: target
            )
        }.sorted()

        let median: Decimal
        if sortedAmounts.count % 2 == 0 {
            let middle = sortedAmounts.count / 2
            median = (sortedAmounts[middle - 1] + sortedAmounts[middle]) / 2
        } else {
            median = sortedAmounts[sortedAmounts.count / 2]
        }

        return PriceSummary(
            id: first.id,
            barID: barID,
            drink: first.drink,
            brand: first.brand,
            size: first.size,
            amount: median,
            currency: target,
            reports: reports.sorted { $0.reportedAt > $1.reportedAt },
            confidence: confidence,
            style: first.style,
            serving: first.serving
        )
    }

    private func calculateConfidence(reports: [Price]) -> Int {
        guard !reports.isEmpty else { return 0 }
        let now = Date()
        let recentReports = reports.filter { now.timeIntervalSince(effectiveFreshnessDate(for: $0)) <= 365 * 24 * 60 * 60 }
        guard !recentReports.isEmpty else { return 15 }

        let reportScore = min(Double(recentReports.count) / 8.0, 1.0)
        let recencyScore = recentReports.reduce(0.0) { total, report in
            let age = max(0, now.timeIntervalSince(effectiveFreshnessDate(for: report)))
            let days = age / (24 * 60 * 60)
            let freshness = max(0.0, 1.0 - days / 365.0)
            return total + freshness
        } / Double(recentReports.count)

        let target = Currency.defaultCurrency.rawValue
        let amounts = recentReports.map {
            NSDecimalNumber(decimal: ExchangeRateService.shared.convert(
                $0.amount,
                from: $0.currency,
                to: target
            )).doubleValue
        }
        let average = amounts.reduce(0, +) / Double(amounts.count)
        guard average > 0 else { return 0 }

        let deviations = amounts.map { abs($0 - average) }
        let averageDeviation = deviations.reduce(0, +) / Double(deviations.count)
        let agreementScore = max(0.0, 1.0 - averageDeviation / average)

        let score = reportScore * 0.45 + recencyScore * 0.30 + agreementScore * 0.25
        return Int((score * 100).rounded())
    }

}
