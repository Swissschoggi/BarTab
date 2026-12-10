import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Price Levels ($ signs)

    /// Average converted price of all drinks reported at this bar.
    func averageBarPrice(for bar: Bar) -> Decimal? {

        let amounts = getPriceSummaries(for: bar).map {
            NSDecimalNumber(decimal: $0.convertedAmount).doubleValue
        }

        guard !amounts.isEmpty else { return nil }

        return Decimal(amounts.reduce(0, +) / Double(amounts.count))
    }

    /// Dollar-sign level 1…4 for the bar, comparing each drink against the
    /// market average for that same drink and size. Nil when there's no data.
    func priceLevel(for bar: Bar) -> String? {
        guard let level = priceLevelByBarID[bar.id] else { return nil }
        return String(repeating: "$", count: level)
    }

    func recomputePriceLevels() {

        // Market average converted price per (drink, size), so a wine
        // glass is only ever compared against other wine glasses   never
        // against a pint of beer or a bottle.
        var sumsPerKey: [String: Double] = [:]
        var countsPerKey: [String: Int] = [:]

        for bar in bars {
            for summary in getPriceSummaries(for: bar) {
                let key = "\(summary.drink.rawValue)|\(summary.size.rawValue)"
                let amount = NSDecimalNumber(decimal: summary.convertedAmount).doubleValue
                sumsPerKey[key, default: 0] += amount
                countsPerKey[key, default: 0] += 1
            }
        }

        var ratiosPerBar: [UUID: Double] = [:]

        for bar in bars {
            let summaries = getPriceSummaries(for: bar)
            guard !summaries.isEmpty else { continue }

            var totalRatio = 0.0
            var count = 0

            for summary in summaries {
                let key = "\(summary.drink.rawValue)|\(summary.size.rawValue)"
                guard let n = countsPerKey[key], n > 0,
                      let sum = sumsPerKey[key], sum > 0 else { continue }

                let marketAverage = sum / Double(n)
                let amount = NSDecimalNumber(decimal: summary.convertedAmount).doubleValue
                totalRatio += amount / marketAverage
                count += 1
            }

            guard count > 0 else { continue }
            ratiosPerBar[bar.id] = totalRatio / Double(count)
        }

        guard !ratiosPerBar.isEmpty else {
            priceLevelByBarID = [:]
            return
        }

        // Ratios are relative to the market (1.0 = average). Use generous
        // bands so a bar only gets $$$ / $$$$ when it's clearly above the
        // going rate for the same drinks.
        var levels: [UUID: Int] = [:]
        for (barID, ratio) in ratiosPerBar {
            switch ratio {
            case ..<0.75:
                levels[barID] = 1
            case ..<1.25:
                levels[barID] = 2
            case ..<1.6:
                levels[barID] = 3
            default:
                levels[barID] = 4
            }
        }

        priceLevelByBarID = levels
    }

}
