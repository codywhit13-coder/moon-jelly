import Foundation
import MoonJellyRules

/// Why something in the contest did not work, in words for the player.
enum ContestProblem: Error, Equatable {
    case offline
    /// The scores are here, but the player's best run did not get through.
    case unsent
    /// The server's short name for the reason. `server/src/contest.js` has them all.
    case refused(String)

    var text: String {
        guard case .refused(let reason) = self else {
            return self == .unsent
                ? "Your best run hasn't been sent yet. The game keeps trying."
                : "Can't reach the contest. Check your internet connection and try again."
        }
        return switch reason {
        case "nickname_not_allowed": "That name can't be used. Pick another one."
        case "nickname_taken": "Someone already has that name, so here's a new one."
        case "must_accept_rules": "The rules have changed. Update the game to enter."
        case "email_not_valid": "That doesn't look like an email address."
        case "adult_must_claim": "Only an adult can claim the prize."
        case "no_prize": "This prize can't be claimed any more."
        case "email_unavailable": "We can't send emails right now. Try again later."
        case "too_many_codes": "Too many codes were sent. Try again later."
        case "code_is_wrong": "That code isn't right. Check the email and try again."
        case "code_expired": "That code no longer works. Ask for a new one."
        case "too_busy": "The contest is busy. Try again in a minute."
        case "full_today": "No more players can join today. Try again tomorrow."
        case "renamed_recently": "You can change your name again in 10 minutes."
        case "banned": "This player can't take part in the contest."
        default: "That didn't work. Try again later."
        }
    }
}

/// Talks to the contest server and turns its answers into plain values.
struct ContestServer: Sendable {
    let address: URL

    private struct Refusal: Decodable { let error: String }
    private struct Ignored: Decodable {}
    private struct Entry: Encodable {
        let nickname: String
        let isEligible = true
        let acceptsRules: String
    }
    private struct Claim: Encodable {
        let email: String
        let isAdult = true
    }
    private struct Ticket: Decodable { let token: String }

    func page(token: String?) async throws -> ContestPage {
        try await send("GET", "contest", token: token)
    }

    /// Returns the key that proves later requests come from this player.
    func enter(nickname: String, rulesVersion: String) async throws -> String {
        let ticket: Ticket = try await send(
            "POST", "join", token: nil, body: Entry(nickname: nickname, acceptsRules: rulesVersion))
        return ticket.token
    }

    func rename(_ nickname: String, token: String) async throws {
        let _: Ignored = try await send("PATCH", "me", token: token, body: ["nickname": nickname])
    }

    /// Sends a code to the adult who claims the prize.
    func startClaim(email: String, token: String) async throws {
        let _: Ignored = try await send("POST", "me/claim", token: token, body: Claim(email: email))
    }

    func finishClaim(code: String, token: String) async throws {
        let _: Ignored = try await send("POST", "me/claim/code", token: token, body: ["code": code])
    }

    /// Asks for a reef that nobody has seen before.
    func startRun(token: String) async throws -> OpenRun {
        try await send("POST", "runs/start", token: token)
    }

    func submit(_ run: ContestRun, token: String) async throws {
        let _: Ignored = try await send("POST", "runs", token: token, body: run)
    }

    func leave(token: String) async throws {
        let _: Ignored = try await send("DELETE", "me", token: token)
    }

    private func send<Answer: Decodable>(
        _ method: String, _ path: String, token: String?, body: (any Encodable & Sendable)? = nil
    ) async throws -> Answer {
        var request = URLRequest(url: address.appending(path: "v1/\(path)"), timeoutInterval: 15)
        request.httpMethod = method
        request.cachePolicy = .reloadIgnoringLocalCacheData
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        guard let (data, response) = try? await URLSession.shared.data(for: request),
            let status = (response as? HTTPURLResponse)?.statusCode, status < 500 || status == 503
        else { throw ContestProblem.offline }
        if (200..<300).contains(status), let answer = try? JSONDecoder().decode(Answer.self, from: data) {
            return answer
        }
        guard let refusal = try? JSONDecoder().decode(Refusal.self, from: data) else { throw ContestProblem.offline }
        throw ContestProblem.refused(refusal.error)
    }
}
