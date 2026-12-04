import Foundation
import CoreLocation

extension SupabaseClient {

    // MARK: - Groups

    func createGroup(name: String) async throws -> BarGroup {
        let userID = try requireUserID()
        let body: [String: Any] = [
            "name": name,
            "created_by": userID.uuidString
        ]
        var request = try makeRequest(endpoint: "groups", method: "POST")
        request.setValue("return=representation", forHTTPHeaderField: "Prefer")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let data = try await performAuthorized(request)
        let rows = try decoder.decode([BarGroup].self, from: data)
        guard let group = rows.first else {
            throw SupabaseError(statusCode: 200, message: "Failed to create group")
        }

        // Add creator as admin member
        let memberBody: [String: Any] = [
            "group_id": group.id.uuidString,
            "user_id": userID.uuidString,
            "role": "admin"
        ]
        var memberReq = try makeRequest(endpoint: "group_members", method: "POST")
        memberReq.httpBody = try JSONSerialization.data(withJSONObject: memberBody)
        _ = try await performAuthorized(memberReq)

        return group
    }

    func fetchGroups() async throws -> [BarGroup] {
        let myID = try requireUserID().uuidString

        // Fetch groups where user is a member
        let memberRequest = try makeRequest(
            endpoint: "group_members?user_id=eq.\(myID)&select=group_id"
        )
        let memberData = try await performAuthorized(memberRequest)
        let memberRows = try decoder.decode([GroupMemberID].self, from: memberData)
        var groupIDs = Set(memberRows.map { $0.groupID.uuidString })

        // Also fetch groups the user created (fallback for RLS edge cases)
        let createdRequest = try makeRequest(
            endpoint: "groups?created_by=eq.\(myID)&select=id"
        )
        let createdData = try await performAuthorized(createdRequest)
        let createdRows = try decoder.decode([GroupIDOnly].self, from: createdData)
        for row in createdRows {
            groupIDs.insert(row.id.uuidString)
        }

        guard !groupIDs.isEmpty else { return [] }
        let idList = groupIDs.joined(separator: ",")
        let groupsRequest = try makeRequest(
            endpoint: "groups?id=in.(\(idList))&select=*"
        )
        let groupsData = try await performAuthorized(groupsRequest)
        return try decoder.decode([BarGroup].self, from: groupsData)
    }

    func fetchGroup(id: UUID) async throws -> BarGroup? {
        let request = try makeRequest(
            endpoint: "groups?id=eq.\(id.uuidString)&select=*"
        )
        let data = try await performAuthorized(request)
        return try decoder.decode([BarGroup].self, from: data).first
    }

    func fetchGroupMembers(groupID: UUID) async throws -> [GroupMember] {
        let request = try makeRequest(
            endpoint: "group_members?group_id=eq.\(groupID.uuidString)&select=*"
        )
        let data = try await performAuthorized(request)
        return try decoder.decode([GroupMember].self, from: data)
    }

    func inviteToGroup(groupID: UUID, userID: UUID) async throws {
        let body: [String: Any] = [
            "group_id": groupID.uuidString,
            "user_id": userID.uuidString,
            "role": "member"
        ]
        var request = try makeRequest(endpoint: "group_members", method: "POST")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        _ = try await performAuthorized(request)
    }

    func leaveGroup(groupID: UUID) async throws {
        let myID = try requireUserID().uuidString
        var request = try makeRequest(
            endpoint: "group_members?group_id=eq.\(groupID.uuidString)&user_id=eq.\(myID)",
            method: "DELETE"
        )
        _ = try await performAuthorized(request)
    }

    // MARK: - Polls

    func createPoll(groupID: UUID, title: String, options: [(barID: UUID?, label: String)]) async throws -> Poll {
        let pollBody: [String: Any] = [
            "group_id": groupID.uuidString,
            "title": title,
            "created_by": try requireUserID().uuidString
        ]
        var pollReq = try makeRequest(endpoint: "group_polls", method: "POST")
        pollReq.setValue("return=representation", forHTTPHeaderField: "Prefer")
        pollReq.httpBody = try JSONSerialization.data(withJSONObject: pollBody)

        let pollData = try await performAuthorized(pollReq)
        let pollRows = try decoder.decode([Poll].self, from: pollData)
        guard let poll = pollRows.first else {
            throw SupabaseError(statusCode: 200, message: "Failed to create poll")
        }

        for option in options {
            var optBody: [String: Any] = [
                "poll_id": poll.id.uuidString,
                "label": option.label,
                "created_by": try requireUserID().uuidString
            ]
            if let barID = option.barID {
                optBody["bar_id"] = barID.uuidString
            }
            var optReq = try makeRequest(endpoint: "poll_options", method: "POST")
            optReq.httpBody = try JSONSerialization.data(withJSONObject: optBody)
            _ = try await performAuthorized(optReq)
        }

        return poll
    }

    func fetchPolls(groupID: UUID) async throws -> [Poll] {
        let request = try makeRequest(
            endpoint: "group_polls?group_id=eq.\(groupID.uuidString)&select=*&order=created_at.desc"
        )
        let data = try await performAuthorized(request)
        return try decoder.decode([Poll].self, from: data)
    }

    func fetchPollOptions(pollID: UUID) async throws -> [PollOption] {
        let request = try makeRequest(
            endpoint: "poll_options?poll_id=eq.\(pollID.uuidString)&select=*"
        )
        let data = try await performAuthorized(request)
        return try decoder.decode([PollOption].self, from: data)
    }

    func fetchPollVotes(pollID: UUID) async throws -> [PollVote] {
        let request = try makeRequest(
            endpoint: "poll_votes?poll_id=eq.\(pollID.uuidString)&select=*"
        )
        let data = try await performAuthorized(request)
        return try decoder.decode([PollVote].self, from: data)
    }

    func votePoll(pollID: UUID, optionID: UUID) async throws {
        let myID = try requireUserID().uuidString

        // Remove existing vote for this poll
        var deleteReq = try makeRequest(
            endpoint: "poll_votes?poll_id=eq.\(pollID.uuidString)&user_id=eq.\(myID)",
            method: "DELETE"
        )
        _ = try await performAuthorized(deleteReq)

        // Insert new vote
        let body: [String: Any] = [
            "poll_id": pollID.uuidString,
            "option_id": optionID.uuidString,
            "user_id": myID
        ]
        var voteReq = try makeRequest(endpoint: "poll_votes", method: "POST")
        voteReq.httpBody = try JSONSerialization.data(withJSONObject: body)
        _ = try await performAuthorized(voteReq)
    }

    func closePoll(pollID: UUID) async throws {
        let body: [String: Any] = ["is_closed": true]
        var request = try makeRequest(
            endpoint: "group_polls?id=eq.\(pollID.uuidString)",
            method: "PATCH"
        )
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        _ = try await performAuthorized(request)
    }

    func deleteGroup(groupID: UUID) async throws {
        let myID = try requireUserID().uuidString
        // Verify the user is admin of this group
        let memberReq = try makeRequest(
            endpoint: "group_members?group_id=eq.\(groupID.uuidString)&user_id=eq.\(myID)&role=eq.admin&select=*"
        )
        let memberData = try await performAuthorized(memberReq)
        let members = try decoder.decode([GroupMember].self, from: memberData)
        guard !members.isEmpty else {
            throw SupabaseError(statusCode: 403, message: "Only group admins can delete a group")
        }
        var request = try makeRequest(
            endpoint: "groups?id=eq.\(groupID.uuidString)",
            method: "DELETE"
        )
        _ = try await performAuthorized(request)
    }

    func removeMember(groupID: UUID, userID: UUID) async throws {
        var request = try makeRequest(
            endpoint: "group_members?group_id=eq.\(groupID.uuidString)&user_id=eq.\(userID.uuidString)",
            method: "DELETE"
        )
        _ = try await performAuthorized(request)
    }

    // MARK: - Nights out

    /// Creates a "night out" event in a group and returns it.
    func createEvent(
        groupID: UUID,
        title: String,
        startsAt: Date?
    ) async throws -> GroupEvent {
        struct EventBody: Codable {
            let group_id: UUID
            let title: String
            let starts_at: Date?
            let created_by: UUID
        }

        let body = EventBody(
            group_id: groupID,
            title: title,
            starts_at: startsAt,
            created_by: try requireUserID()
        )

        var request = try makeRequest(endpoint: "group_events", method: "POST")
        request.setValue("return=representation", forHTTPHeaderField: "Prefer")
        request.httpBody = try encoder.encode(body)

        let data = try await performAuthorized(request)
        let rows = try decoder.decode([GroupEvent].self, from: data)
        guard let event = rows.first else {
            throw SupabaseError(statusCode: 200, message: "Failed to create night out")
        }
        return event
    }

    /// Fetches a group's nights out, newest first.
    func fetchEvents(groupID: UUID) async throws -> [GroupEvent] {
        let request = try makeRequest(
            endpoint: "group_events?group_id=eq.\(groupID.uuidString)&select=*&order=created_at.desc"
        )
        let data = try await performAuthorized(request)
        return try decoder.decode([GroupEvent].self, from: data)
    }

    /// Deletes a night out (cascade removes its crawl + RSVPs).
    func deleteEvent(_ eventID: UUID) async throws {
        let request = try makeRequest(
            endpoint: "group_events?id=eq.\(eventID.uuidString)",
            method: "DELETE"
        )
        _ = try await performAuthorized(request)
    }

    /// Replaces an event's crawl with a new ordered list of bars.
    func replaceCrawlStops(eventID: UUID, barIDs: [UUID]) async throws {
        var deleteRequest = try makeRequest(
            endpoint: "event_crawl_stops?event_id=eq.\(eventID.uuidString)",
            method: "DELETE"
        )
        _ = try await performAuthorized(deleteRequest)

        for (index, barID) in barIDs.enumerated() {
            struct StopBody: Codable {
                let event_id: UUID
                let bar_id: UUID
                let position: Int
            }

            var request = try makeRequest(endpoint: "event_crawl_stops", method: "POST")
            request.httpBody = try encoder.encode(
                StopBody(event_id: eventID, bar_id: barID, position: index)
            )
            _ = try await performAuthorized(request)
        }
    }

    /// Fetches an event's crawl stops in order.
    func fetchCrawlStops(eventID: UUID) async throws -> [CrawlStop] {
        let request = try makeRequest(
            endpoint: "event_crawl_stops?event_id=eq.\(eventID.uuidString)&select=*&order=position.asc"
        )
        let data = try await performAuthorized(request)
        return try decoder.decode([CrawlStop].self, from: data)
    }

    /// Records the current user's "I'm going" for an event.
    func rsvp(eventID: UUID) async throws {
        struct RSVPBody: Codable {
            let event_id: UUID
            let user_id: UUID
        }

        var request = try makeRequest(endpoint: "event_rsvps", method: "POST")
        request.httpBody = try encoder.encode(
            RSVPBody(event_id: eventID, user_id: try requireUserID())
        )
        _ = try await performAuthorized(request)
    }

    /// Removes the current user's "I'm going" for an event.
    func unrsvp(eventID: UUID) async throws {
        let myID = try requireUserID().uuidString
        let request = try makeRequest(
            endpoint: "event_rsvps?event_id=eq.\(eventID.uuidString)&user_id=eq.\(myID)",
            method: "DELETE"
        )
        _ = try await performAuthorized(request)
    }

    /// Fetches an event's RSVPs.
    func fetchRSVPs(eventID: UUID) async throws -> [EventRSVP] {
        let request = try makeRequest(
            endpoint: "event_rsvps?event_id=eq.\(eventID.uuidString)&select=*"
        )
        let data = try await performAuthorized(request)
        return try decoder.decode([EventRSVP].self, from: data)
    }

    func fetchProfileNamesByIDs(_ ids: [UUID]) async throws -> [UUID: String] {
        guard !ids.isEmpty else { return [:] }
        let idList = ids.map(\.uuidString).joined(separator: ",")
        let request = try makeRequest(
            endpoint: "profiles?id=in.(\(idList))&select=id,display_name"
        )
        let data = try await performAuthorized(request)
        let names = try decoder.decode([ProfileNameRow].self, from: data)
        var result: [UUID: String] = [:]
        for row in names {
            result[row.id] = row.displayName ?? "User"
        }
        return result
    }

    /// Batch-fetch display name + avatar URL for a set of user IDs,
    /// keyed by user ID — used to populate activity feed rows without
    /// one request per row.
    func fetchProfileAvatarsByIDs(_ ids: [UUID]) async throws -> [UUID: ProfileAvatarRow] {
        guard !ids.isEmpty else { return [:] }
        let idList = ids.map(\.uuidString).joined(separator: ",")
        let request = try makeRequest(
            endpoint: "profiles?id=in.(\(idList))&select=id,display_name,avatar_url"
        )
        let data = try await performAuthorized(request)
        let rows = try decoder.decode([ProfileAvatarRow].self, from: data)
        var result: [UUID: ProfileAvatarRow] = [:]
        for row in rows {
            result[row.id] = row
        }
        return result
    }

}
