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

    func fetchAliases() async throws -> [Alias] {
        let account = try await validate()
        let url = account.serviceURL.appending(path: "v2/hme/list")
        let data = try await send(makeRequest(url, dsid: account.dsid))

        let response = try JSONDecoder().decode(ListResponse.self, from: data)
        guard response.success, let result = response.result else {
            throw AppError.apiError(response.error?.errorMessage ?? "iCloud returned an error.")
        }
        return result.hmeEmails
    }

    // MARK: - Steps

    private struct Account {
        let serviceURL: URL
        let dsid: String
    }

    private func validate() async throws -> Account {
        var request = makeRequest(URL(string: "https://setup.icloud.com/setup/ws/1/validate")!, dsid: nil)
        request.httpMethod = "POST"
        let data = try await send(request)

        let response = try JSONDecoder().decode(ValidateResponse.self, from: data)
        guard let urlString = response.webservices["premiummailsettings"]?.url,
              let url = URL(string: urlString)
        else { throw AppError.serviceUnavailable }
        return Account(serviceURL: url, dsid: response.dsInfo.dsid)
    }

    // MARK: - HTTP

    private func makeRequest(_ url: URL, dsid: String?) -> URLRequest {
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

    private func send(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await Self.session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        // Log the path and status only: never cookies or response bodies.
        logger.info("\(request.httpMethod ?? "GET", privacy: .public) \(request.url?.path ?? "?", privacy: .public) → \(status)")

        switch status {
        case 200..<300: return data
        case 401, 403, 421, 450: throw AppError.sessionExpired
        default: throw AppError.badResponse(status: status)
        }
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
