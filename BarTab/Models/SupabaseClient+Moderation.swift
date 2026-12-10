import Foundation
import CoreLocation

extension SupabaseClient {

    // MARK: - Content Reports

    func fetchContentReports() async throws -> [ContentReport] {

        let request = try makeRequest(endpoint: "content_reports?select=*")
        let data = try await performAuthorized(request)

        let dtos = try decoder.decode(
            [ContentReportDTO].self,
            from: data
        )

        return dtos.compactMap { $0.toDomain }
        
    }

    func insertContentReport(_ report: ContentReport) async throws {

        var request = try makeRequest(
            endpoint: "content_reports",
            method: "POST"
        )

        let dto = ContentReportDTO(from: report)
        request.httpBody = try encoder.encode(dto)

        _ = try await performAuthorized(request)
    }

    func markContentReportReviewed(
        _ reportID: UUID,
        reviewedAt: Date
    ) async throws {

        var request = try makeRequest(
            endpoint: "content_reports?id=eq.\(reportID.uuidString)",
            method: "PATCH"
        )

        struct ReviewUpdate: Codable {
            let is_reviewed: Bool
            let reviewed_at: Date
        }

        request.httpBody = try encoder.encode(
            ReviewUpdate(is_reviewed: true, reviewed_at: reviewedAt)
        )

        _ = try await performAuthorized(request)
    }

    func deleteContentReport(_ reportID: UUID) async throws {

        let request = try makeRequest(
            endpoint: "content_reports?id=eq.\(reportID.uuidString)",
            method: "DELETE"
        )

        _ = try await performAuthorized(request)
    }

}
