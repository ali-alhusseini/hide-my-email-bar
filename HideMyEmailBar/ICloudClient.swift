//
//  ICloudClient.swift
//  HideMyEmailBar
//
//  Created by Ali Alhusseini on 2026-12-18.
//

import Foundation
import OSLog

struct ICloudClient {
    /// Copied from iCloud.com's own requests. If calls start failing, open the
    /// Web Inspector's Network tab on iCloud.com and copy the current value.
    static let clientBuildNumber = "2206Hotfix12"
    static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"

    private static let clientId = UUID().uuidString.lowercased()
    private static let session = URLSession(configuration: .ephemeral)
    private let logger = Logger(subsystem: "local.hidemyemailbar", category: "network")

    let cookies: [HTTPCookie]

    struct FetchResult {
        let aliases: [Alias]
        /// Every session cookie, including any iCloud renewed. `nil` if none changed.
        let updatedCookies: [HTTPCookie]?
    }

    func fetchAliases() async throws -> FetchResult {
        // iCloud can renew session cookies in any response, so carry the newest set forward.
        var jar = cookies

        let (account, validateCookies) = try await validate(cookies: jar)
        jar = Self.merge(jar, with: validateCookies)

        let url = account.serviceURL.appending(path: "v2/hme/list")
        let (data, listCookies) = try await send(makeRequest(url, dsid: account.dsid, cookies: jar))
        jar = Self.merge(jar, with: listCookies)

        let response = try JSONDecoder().decode(ListResponse.self, from: data)
        guard response.success, let result = response.result else {
            throw AppError.apiError(response.error?.errorMessage ?? "iCloud returned an error.")
        }

        let renewed = validateCookies.count + listCookies.count
        if renewed > 0 {
            logger.info("iCloud renewed \(renewed) session cookies")
        }
        return FetchResult(aliases: result.hmeEmails, updatedCookies: renewed > 0 ? jar : nil)
    }

    // MARK: - Steps

    private struct Account {
        let serviceURL: URL
        let dsid: String
    }

    private func validate(cookies: [HTTPCookie]) async throws -> (Account, [HTTPCookie]) {
        var request = makeRequest(URL(string: "https://setup.icloud.com/setup/ws/1/validate")!,
                                  dsid: nil, cookies: cookies)
        request.httpMethod = "POST"
        let (data, newCookies) = try await send(request)

        let response = try JSONDecoder().decode(ValidateResponse.self, from: data)
        guard let urlString = response.webservices["premiummailsettings"]?.url,
              let url = URL(string: urlString)
        else { throw AppError.serviceUnavailable }
        return (Account(serviceURL: url, dsid: response.dsInfo.dsid), newCookies)
    }

    // MARK: - HTTP

    private func makeRequest(_ url: URL, dsid: String?, cookies: [HTTPCookie]) -> URLRequest {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "clientBuildNumber", value: Self.clientBuildNumber),
            URLQueryItem(name: "clientMasteringNumber", value: Self.clientBuildNumber),
            URLQueryItem(name: "clientId", value: Self.clientId),
        ]
        if let dsid {
            components.queryItems?.append(URLQueryItem(name: "dsid", value: dsid))
        }

        var request = URLRequest(url: components.url!)
        request.httpShouldHandleCookies = false   // we set the Cookie header ourselves
        request.setValue("https://www.icloud.com", forHTTPHeaderField: "Origin")
        request.setValue("https://www.icloud.com/", forHTTPHeaderField: "Referer")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("text/plain", forHTTPHeaderField: "Content-Type")
        for (field, value) in HTTPCookie.requestHeaderFields(with: cookies) {
            request.setValue(value, forHTTPHeaderField: field)
        }
        return request
    }

    /// Sends a request and returns the body plus any cookies the response set.
    private func send(_ request: URLRequest) async throws -> (Data, [HTTPCookie]) {
        let (data, response) = try await Self.session.data(for: request)
        let http = response as? HTTPURLResponse
        let status = http?.statusCode ?? 0
        // Log the path and status only: never cookies or response bodies.
        logger.info("\(request.httpMethod ?? "GET", privacy: .public) \(request.url?.path ?? "?", privacy: .public) → \(status)")

        switch status {
        case 200..<300: return (data, Self.setCookies(in: http, for: request.url))
        case 401, 403, 421, 450: throw AppError.sessionExpired
        default: throw AppError.badResponse(status: status)
        }
    }

    // MARK: - Cookies

    /// The cookies a response sets with its Set-Cookie headers.
    private static func setCookies(in response: HTTPURLResponse?, for url: URL?) -> [HTTPCookie] {
        guard let response, let url,
              let header = response.value(forHTTPHeaderField: "Set-Cookie")
        else { return [] }
        return HTTPCookie.cookies(withResponseHeaderFields: ["Set-Cookie": header], for: url)
    }

    /// Replaces old cookies with new ones of the same name, and drops new ones that have
    /// already expired (that's how a server deletes a cookie). Matching by name alone is
    /// enough because every request sends every cookie, whatever its domain.
    static func merge(_ old: [HTTPCookie], with new: [HTTPCookie]) -> [HTTPCookie] {
        guard !new.isEmpty else { return old }
        let newNames = Set(new.map(\.name))
        let now = Date.now
        return old.filter { !newNames.contains($0.name) }
            + new.filter { ($0.expiresDate ?? .distantFuture) > now }
    }

    // MARK: - Response shapes

    private struct ValidateResponse: Decodable {
        struct DSInfo: Decodable { let dsid: String }
        struct Service: Decodable { let url: String? }
        let dsInfo: DSInfo
        let webservices: [String: Service]
    }

    private struct ListResponse: Decodable {
        struct Result: Decodable { let hmeEmails: [Alias] }
        struct APIError: Decodable { let errorMessage: String? }
        let success: Bool
        let result: Result?
        let error: APIError?
    }
}
