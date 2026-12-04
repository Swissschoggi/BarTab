import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Bar Attribute Reports

    func attributeReports(for bar: Bar) -> [BarAttributeReport] {
        attributeReports.filter { $0.barID == bar.id }
    }

    func myAttributeReport(for bar: Bar, attributeKey: String, by user: User) -> BarAttributeReport? {
        attributeReports.first {
            $0.barID == bar.id &&
            $0.attributeKey == attributeKey &&
            $0.userID == user.id
        }
    }

    func attributeConsensus(for bar: Bar, attributeKey: String) -> [AttributeConsensus] {
        let cacheKey = "\(bar.id.uuidString)|\(attributeKey)"
        if let cached = attributeConsensusCache[cacheKey] {
            return cached
        }
        // Fallback to local computation if not cached
        let reports = attributeReports(for: bar).filter { $0.attributeKey == attributeKey }
        let consensus = computeConsensus(from: reports)
        attributeConsensusCache[cacheKey] = consensus
        return consensus
    }

    func allAttributeConsensus(for bar: Bar, currentUser: User?) -> [BarAttribute] {
        let alwaysShow: [BarAttributeKey] = [.outdoorSeating, .smoking]
        let keys = BarAttributeKey.allCases
        return keys.compactMap { key in
            let reports = attributeReports(for: bar).filter { $0.attributeKey == key.rawValue }
            let consensus = computeConsensus(from: reports)
            let myReport = reports.first { $0.userID == currentUser?.id }
            let shouldShow = alwaysShow.contains(key) || !consensus.isEmpty || myReport != nil
            guard shouldShow else { return nil }
            return BarAttribute(key: key, consensus: consensus, myReport: myReport)
        }
    }

    private func computeConsensus(from reports: [BarAttributeReport]) -> [AttributeConsensus] {
        let recentReports = reports.filter {
            Date().timeIntervalSince($0.createdAt) <= 365 * 24 * 60 * 60
        }
        let grouped = Dictionary(grouping: recentReports, by: { $0.attributeValue })
        let now = Date()
        let totalDays = 365.0 * 24.0 * 60.0 * 60.0
        let totalCount = Double(recentReports.count)
        let groupCount = Double(grouped.count)

        var results: [AttributeConsensus] = []
        for (value, reportsInGroup) in grouped {
            let count = reportsInGroup.count
            let lastConfirmed = reportsInGroup.map({ $0.createdAt }).max() ?? .distantPast
            var ageSum = 0.0
            for r in reportsInGroup {
                ageSum += now.timeIntervalSince(r.createdAt)
            }
            let avgAge = ageSum / Double(count)
            let recencyScore = max(0.0, 1.0 - avgAge / totalDays)

            // Volume: more reports = more confidence (caps at 10)
            let volumeScore = min(Double(count) / 10.0, 1.0)

            // Agreement: fraction of ALL reports that chose this value
            let agreementScore = totalCount > 0 ? Double(count) / totalCount : 0.0

            // Unanimity bonus: if there's only one group, everyone agrees
            let unanimityBonus = groupCount <= 1.0 ? 0.15 : 0.0

            let raw = (volumeScore * 0.30 + recencyScore * 0.35 + agreementScore * 0.35 + unanimityBonus) * 100.0
            let confidence = Int(round(raw))

            results.append(AttributeConsensus(
                value: value,
                reportCount: count,
                confidencePct: min(confidence, 100),
                lastConfirmedAt: lastConfirmed
            ))
        }
        return results.sorted { $0.reportCount > $1.reportCount }
    }

    func submitAttributeReport(
        for bar: Bar,
        attributeKey: String,
        value: String,
        evidenceText: String? = nil,
        evidencePhotoURL: URL? = nil,
        by user: User
    ) async {
        let existing = myAttributeReport(for: bar, attributeKey: attributeKey, by: user)

        let report = BarAttributeReport(
            id: existing?.id ?? UUID(),
            barID: bar.id,
            userID: user.id,
            attributeKey: attributeKey,
            attributeValue: value,
            evidenceText: evidenceText,
            evidencePhotoURL: evidencePhotoURL,
            createdAt: existing?.createdAt ?? Date(),
            updatedAt: Date()
        )

        do {
            try await SupabaseClient.shared.upsertAttributeReport(report)

            // Update local cache
            if let existing, let index = attributeReports.firstIndex(where: { $0.id == existing.id }) {
                attributeReports[index] = report
            } else {
                attributeReports.append(report)
            }

            // Invalidate consensus cache
            attributeConsensusCache["\(bar.id.uuidString)|\(attributeKey)"] = nil

            checkBadgesAfterContribution(for: user)
        } catch {
            toastCenter?.showError(error)
        }
    }

    func deleteAttributeReport(_ report: BarAttributeReport, by user: User) async {
        guard report.userID == user.id else { return }

        do {
            try await SupabaseClient.shared.deleteAttributeReport(report.id)
            attributeReports.removeAll { $0.id == report.id }
        } catch {
            toastCenter?.showError(error)
        }
    }

}
