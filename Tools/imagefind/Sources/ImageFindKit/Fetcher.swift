import Foundation

/// Why a request came to nothing. Every one drops what asked: there is no retry and no wait.
public enum FetchFailure: Error, Sendable, Equatable, CustomStringConvertible {
    case status(Int)
    case timeout
    case login
    case tooLarge
    case network(String)

    public var description: String {
        switch self {
        case .status(429): return "rate-limited (HTTP 429)"
        case .status(401), .status(407): return "asks for a login (HTTP 401)"
        case .status(403): return "refused (HTTP 403)"
        case .status(let c): return "HTTP \(c)"
        case .timeout: return "stalled past the timeout"
        case .login: return "sent to a login page"
        case .tooLarge: return "too large"
        case .network(let s): return s
        }
    }
}

public struct Fetched: Sendable {
    public var data: Data
    public var finalURL: URL
    public var mime: String?
}

/// Every request the tool makes. It names itself honestly as a generic tool, `imagefind`, and nothing else: no
/// person, no project, no address. It keeps no cookies and no cache, sends no referrer, and adds nothing to a request
/// but what the source needs. A short timeout bounds every request.
public final class Fetcher: Sendable {
    public static let userAgent = "Mozilla/5.0 (compatible; \(RobotsRules.token)/0.1)"

    let session: URLSession
    let blocklist: Blocklist

    public init(timeout: TimeInterval = 8, blocklist: Blocklist = Blocklist()) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout * 2
        config.httpCookieAcceptPolicy = .never
        config.httpShouldSetCookies = false
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpMaximumConnectionsPerHost = 2
        config.httpAdditionalHeaders = ["User-Agent": Self.userAgent, "Accept-Language": "en"]
        session = URLSession(configuration: config, delegate: RedirectGuard(blocklist: blocklist), delegateQueue: nil)
        self.blocklist = blocklist
    }

    /// `url`'s body, or why not. `robots` marks a `robots.txt` request, whose 4xx is an answer rather than a failure;
    /// a `body` makes the request a POST of it.
    public func get(_ url: URL, accept: String, limit: Int, headers: [String: String] = [:], body: Data? = nil,
                    robots: Bool = false) async -> Result<Fetched, FetchFailure> {
        var request = URLRequest(url: url)
        request.setValue(accept, forHTTPHeaderField: "Accept")
        for (k, v) in headers { request.setValue(v, forHTTPHeaderField: k) }
        if let body {
            request.httpMethod = "POST"
            request.httpBody = body
        }
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return .failure(.network("no HTTP answer")) }
            let final = http.url ?? url
            if blocklist.barring(final) != nil { return .failure(.network("redirected to a barred domain")) }
            guard (200..<300).contains(http.statusCode) else { return .failure(.status(http.statusCode)) }
            if !robots, Self.isLogin(final) { return .failure(.login) }
            if data.count > limit { return .failure(.tooLarge) }
            return .success(Fetched(data: data, finalURL: final, mime: http.mimeType))
        } catch let e as URLError where e.code == .timedOut {
            return .failure(.timeout)
        } catch let e as URLError {
            return .failure(.network(e.localizedDescription.lowercased()))
        } catch {
            return .failure(.network("\(error)"))
        }
    }

    static func isLogin(_ url: URL) -> Bool {
        let p = url.path.lowercased()
        return ["/login", "/signin", "/sign-in", "/sign_in", "/accounts/login", "/auth/", "/sso"].contains { p.contains($0) }
    }
}

/// Refuses a redirect into a barred domain before it is followed.
final class RedirectGuard: NSObject, URLSessionTaskDelegate, Sendable {
    let blocklist: Blocklist
    init(blocklist: Blocklist) { self.blocklist = blocklist }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? {
        blocklist.barring(request.url) == nil ? request : nil
    }
}
