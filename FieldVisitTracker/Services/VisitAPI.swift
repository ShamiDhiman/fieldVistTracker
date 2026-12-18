import Foundation

protocol VisitUploading: Sendable {
    func upload(_ visit: VisitPayload) async throws -> String
}

enum VisitAPIError: LocalizedError, Sendable {
    case transient(String)
    case permanent(String)

    var errorDescription: String? {
        switch self {
        case .transient(let message), .permanent(let message): return message
        }
    }

    var isRetryable: Bool {
        if case .transient = self { return true }
        return false
    }
}

/// A production-ready transport kept behind a small protocol so the assignment
/// can run deterministically using `MockVisitAPI`.
struct URLSessionVisitAPI: VisitUploading {
    let endpoint: URL
    let session: URLSession

    init(endpoint: URL, session: URLSession = .shared) {
        self.endpoint = endpoint
        self.session = session
    }

    func upload(_ visit: VisitPayload) async throws -> String {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(visit.idempotencyKey.uuidString, forHTTPHeaderField: "Idempotency-Key")
        request.httpBody = try JSONEncoder().encode(visit)

        do {
            let (_, response) = try await session.data(for: request)
            guard let response = response as? HTTPURLResponse else {
                throw VisitAPIError.transient("Invalid server response.")
            }
            switch response.statusCode {
            case 200 ... 299: return visit.idempotencyKey.uuidString
            case 400 ... 499: throw VisitAPIError.permanent("The server rejected this visit.")
            default: throw VisitAPIError.transient("The server is temporarily unavailable.")
            }
        } catch let error as VisitAPIError {
            throw error
        } catch {
            throw VisitAPIError.transient("Unable to upload right now.")
        }
    }
}

/// Local deterministic transport for the take-home app and unit tests.
actor MockVisitAPI: VisitUploading {
    enum Behavior: Sendable {
        case succeed
        case failOnce
        case alwaysFail
    }

    private let behavior: Behavior
    private var attempts: [UUID: Int] = [:]

    init(behavior: Behavior = .succeed) {
        self.behavior = behavior
    }

    func upload(_ visit: VisitPayload) async throws -> String {
        let count = (attempts[visit.idempotencyKey] ?? 0) + 1
        attempts[visit.idempotencyKey] = count

        switch behavior {
        case .succeed: return visit.idempotencyKey.uuidString
        case .failOnce where count == 1:
            throw VisitAPIError.transient("Simulated temporary network error.")
        case .alwaysFail:
            throw VisitAPIError.transient("Simulated temporary network error.")
        case .failOnce:
            return visit.idempotencyKey.uuidString
        }
    }

    func attemptCount(for id: UUID) -> Int {
        attempts[id, default: 0]
    }
}
