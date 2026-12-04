import Foundation
import Combine
import CoreLocation

extension BarRepository {

    // MARK: - Drink Brands

    func brands(for drink: Drink) -> [DrinkBrand] {
        brands
            .filter { $0.drink == drink }
            .sorted { $0.name < $1.name }
    }

    var pendingBrandRequestCount: Int {
        brandRequests.filter { $0.status == .pending }.count
    }

    func hasPendingRequest(
        name: String,
        for drink: Drink,
        by user: User
    ) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return brandRequests.contains {
            $0.drink == drink
            && $0.requestedBy == user.id
            && $0.status == .pending
            && $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
        }
    }

    /// Submits a request for a new brand. Does nothing if the brand
    /// already exists in the catalog or this user already has a
    /// pending request for it.
    func requestBrand(
        name: String,
        for drink: Drink,
        by user: User
    ) async {

        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let alreadyExists = brands(for: drink).contains {
            $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
        }
        guard !alreadyExists else { return }
        guard !hasPendingRequest(name: trimmed, for: drink, by: user) else { return }

        let request = BrandRequest(
            id: UUID(),
            drink: drink,
            name: trimmed,
            requestedBy: user.id,
            requestedByName: user.username,
            status: .pending,
            createdAt: Date()
        )

        brandRequests.append(request)

        do {
            try await SupabaseClient.shared.submitBrandRequest(request)
        } catch {
            toastCenter?.showError(error)
            brandRequests.removeAll { $0.id == request.id }
        }
    }

    /// Approves a brand request: adds it to the shared catalog and
    /// marks the request as approved. Only call this from
    /// admin-gated UI.
    func approveBrandRequest(_ request: BrandRequest) async {

        guard let index = brandRequests.firstIndex(where: { $0.id == request.id }) else {
            return
        }

        do {
            try await SupabaseClient.shared.insertBrand(
                drink: request.drink,
                name: request.name
            )
            try await SupabaseClient.shared.updateBrandRequestStatus(
                request.id,
                status: .approved
            )
            brandRequests[index].status = .approved
            let newBrand = DrinkBrand(
                id: UUID().uuidString,
                name: request.name,
                drink: request.drink
            )
            brands.append(newBrand)
        } catch {
            toastCenter?.showError(error)
        }
    }

    /// Rejects a brand request. Only call this from admin-gated UI.
    func rejectBrandRequest(_ request: BrandRequest) async {

        guard let index = brandRequests.firstIndex(where: { $0.id == request.id }) else {
            return
        }

        do {
            try await SupabaseClient.shared.updateBrandRequestStatus(
                request.id,
                status: .rejected
            )
            brandRequests[index].status = .rejected
        } catch {
            toastCenter?.showError(error)
        }
    }

    func deleteBrandRequest(_ request: BrandRequest) async {
        do {
            try await SupabaseClient.shared.deleteBrandRequest(request)
            brandRequests.removeAll { $0.id == request.id }
        } catch {
            toastCenter?.showError(error)
        }
    }

    func deleteReport(_ report: ContentReport) async {
        do {
            try await SupabaseClient.shared.deleteContentReport(report.id)
            reports.removeAll { $0.id == report.id }
        } catch {
            toastCenter?.showError(error)
        }
    }

}
